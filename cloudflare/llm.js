// Which chat provider answers /turn, /group_turn and /lecture_turn.
//
// Default: OpenRouter (secret OPENROUTER_API_KEY). Foundry is used only when LLM_PROVIDER is
// "foundry"; then FOUNDRY_ENDPOINT, FOUNDRY_DEPLOYMENT and the secret FOUNDRY_API_KEY must be
// set. A missing or invalid Foundry setting gives the scripted lines (diag rule "no_key"); it
// never sends the conversation to the other provider instead.
// FOUNDRY_REASONING_EFFORT is only for reasoning deployments; gpt-4.1-mini rejects it.

const OPENROUTER_URL = "https://openrouter.ai/api/v1/chat/completions";
const val = (v) => String(v || "").trim();

// The configured provider, or null when nothing is configured.
export function llmTarget(env) {
  if (val(env.LLM_PROVIDER).toLowerCase() !== "foundry") {
    const key = val(env.OPENROUTER_API_KEY);
    return key ? { provider: "openrouter", url: OPENROUTER_URL, key } : null;
  }
  const key = val(env.FOUNDRY_API_KEY);
  const deployment = val(env.FOUNDRY_DEPLOYMENT);
  let url;
  try { url = new URL(val(env.FOUNDRY_ENDPOINT).replace(/\/*$/, "/") + "chat/completions"); } catch { return null; }
  // The key only ever goes to an Azure host over https.
  if (!key || !deployment || url.protocol !== "https:" || !/\.(openai|services\.ai)\.azure\.com$/.test(url.hostname)) return null;
  return { provider: "foundry", url: url.href, key, deployment, effort: val(env.FOUNDRY_REASONING_EFFORT) };
}

// fetch() for one chat completion. `body` is the OpenRouter request; Foundry gets the same
// messages, temperature and token limit under its own model name and field names.
export function llmFetch(llm, body, openRouterHeaders = {}) {
  let headers = { Authorization: `Bearer ${llm.key}`, "Content-Type": "application/json", ...openRouterHeaders };
  if (llm.provider === "foundry") {
    const { max_tokens, ...rest } = body;
    body = { ...rest, model: llm.deployment, max_completion_tokens: max_tokens };
    if (llm.effort) body.reasoning_effort = llm.effort;
    headers = { "api-key": llm.key, "Content-Type": "application/json" };
  }
  return fetch(llm.url, { method: "POST", headers, body: JSON.stringify(body) });
}
