// Runs the Worker's own /turn, /group_turn and /lecture_turn on this PC for the desktop game
// (LLMClient's default endpoint is 127.0.0.1:8008), with Foundry as the provider. There is no
// database binding: nothing is stored and no hosted service except the model is called.
//
//   FOUNDRY_CONFIG_FILE=<path to foundry.json> node tools/llm_backend/worker_local.mjs
//
// foundry.json: { "endpoint", "deployment", "api_key_file" }, default .local/foundry.json.
// The console shows, per model call, the host, status, Azure region, served model and request
// id from the response. It never shows the key or any dialogue.
import http from "node:http";
import fs from "node:fs";
import { fileURLToPath } from "node:url";
import { handleTurn } from "../../cloudflare/turn.js";
import { handleGroupTurn } from "../../cloudflare/group.js";
import { handleLectureTurn } from "../../cloudflare/lecture.js";
import { llmTarget } from "../../cloudflare/llm.js";

const ROUTES = { "/turn": handleTurn, "/group_turn": handleGroupTurn, "/lecture_turn": handleLectureTurn };
const port = Number(process.env.PORT || 8008);
const file = process.env.FOUNDRY_CONFIG_FILE || fileURLToPath(new URL("../../.local/foundry.json", import.meta.url));
const cfg = JSON.parse(fs.readFileSync(file, "utf8").replace(/^\uFEFF/, ""));
const env = {
  LLM_PROVIDER: "foundry",
  FOUNDRY_ENDPOINT: cfg.endpoint,
  FOUNDRY_DEPLOYMENT: process.env.FOUNDRY_DEPLOYMENT || cfg.deployment,
  FOUNDRY_REASONING_EFFORT: process.env.FOUNDRY_REASONING_EFFORT || "",
  FOUNDRY_API_KEY: fs.readFileSync(cfg.api_key_file, "utf8").trim(),
};
if (!llmTarget(env)) throw new Error("Foundry settings are incomplete: " + file);

const realFetch = globalThis.fetch;
globalThis.fetch = async (url, init) => {
  const t0 = Date.now();
  const r = await realFetch(url, init);
  const h = (k) => r.headers.get(k) || "-";
  console.log(JSON.stringify({ utc: new Date().toISOString(), host: new URL(url).host, status: r.status, ms: Date.now() - t0,
    region: h("x-ms-region"), model: h("x-ms-served-model"), request_id: h("apim-request-id") }));
  return r;
};

http.createServer(async (req, res) => {
  const send = (status, body) => { res.writeHead(status, { "Content-Type": "application/json" }); res.end(JSON.stringify(body)); };
  // The desktop game sends no Origin; refuse web pages.
  if (req.headers.origin || !["127.0.0.1:" + port, "localhost:" + port].includes(req.headers.host)) return send(403, { error: "forbidden" });
  const handler = req.method === "POST" && ROUTES[req.url];
  if (!handler) return send(404, { error: "not found" });
  try {
    const chunks = [];
    for await (const c of req) chunks.push(c);
    const text = Buffer.concat(chunks).toString("utf8");
    send(200, await handler({ json: async () => JSON.parse(text), headers: new Headers() }, env));
  } catch (e) {
    console.log("request failed: " + e.name);
    send(500, { error: "server_error" });
  }
}).listen(port, "127.0.0.1", () => console.log(`Local Worker routes on http://127.0.0.1:${port} -> ${new URL(cfg.endpoint).host} (${env.FOUNDRY_DEPLOYMENT})`));
