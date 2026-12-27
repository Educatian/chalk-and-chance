# Per-learner login + ECD upload — all-Cloudflare setup (Worker + D1)

One stack does everything the Supabase plan would: named-account login (class code +
name + password), JWT, and per-learner telemetry + competency upload. ~5 minutes.

## One-time provisioning (you run these — wrangler is gated, use `!`)

```bash
cd cloudflare

# 1. create the D1 database, then paste the printed database_id into wrangler.toml
wrangler d1 create chalk_db

# 2. create the tables (remote)
wrangler d1 execute chalk_db --remote --file schema.sql

# 3. create a class + (optional) seed
wrangler d1 execute chalk_db --remote --file seed.sql

# 4. set the JWT signing secret (any long random string)
wrangler secret put WORKER_SECRET

# 5. deploy the API
wrangler deploy
# -> prints  https://chalk-and-chance-api.<you>.workers.dev   (this is API_BASE)
```

Then put that URL in the game: edit `data/auth_config.json` → `"api_base"`.

## What the learner sees (easy, guided — no email/signup)

1. Game opens on a **Login** screen.
2. Enter the **class code** (e.g. `UA-CAT531-SUMMER26`), **your name**, and a **password**.
3. First time in an open class = auto-enrolled (your password is set). Next time = sign in.
4. Play. **Every lesson's telemetry + competency uploads automatically under your name** —
   no upload button, works across devices/browsers.

## Instructor (cohort view)

After logging in once, promote yourself (see `seed.sql` comment), then your JWT can read the
whole class's `telemetry_events` + `competency`. Query with `wrangler d1 execute ... --command`
or build a small dashboard later.

## Notes

- The game web build is on GitHub Pages (36 MB wasm > Cloudflare Pages 25 MB limit); that is
  fine — the game just calls this Worker API cross-origin (CORS is open in worker.js).
- Passwords are PBKDF2-SHA256 hashed in the Worker; the JWT is HMAC-signed with WORKER_SECRET.
- Offline / not-signed-in still works: telemetry falls back to local `user://telemetry`.

## Korean students (locale) — owner deploys

The game sends `"locale": "ko"` (or `"en"`) in every `/turn`, `/group_turn` and `/lecture_turn`
body. In this repo the Worker already reads it (`cloudflare/locale.js`):
- Korean persona overlays (`data/i18n/ko/persona_library`) are merged over the English persona;
- Korean rules are appended to the student, coach and group prompts (`tools/student_prompt_ko.txt`,
  `tools/coach_prompt_ko.txt`): child voice, 존댓말 해요체 to the teacher, no translationese;
- Korean replies with English words or a leaked answer are rejected and retried; the fallback
  lines and coach tips are Korean.
A missing `locale` (older clients) keeps today's English behaviour.

**Until this is deployed, the hosted students keep answering in English.** To ship it:
```bash
python cloudflare/build_gamedata.py   # already run in the PR; re-run after editing personas/prompts
node --test cloudflare/test/locale.test.mjs cloudflare/test/replay.test.mjs cloudflare/test/diag.test.mjs   # stubs + replay, no network
cd cloudflare && wrangler deploy
```
No secrets, D1 schema or bindings change. The web game must also be rebuilt from this branch so
it sends `locale` (the Worker change is harmless without it; the client change is harmless
without the Worker change).

## Durable server logs

Every API request also writes one `server_log` row (diag, status, latency, version; no secrets or typed text). Apply `migrations/0001_server_log.sql` once. The R2 archive and the off-Cloudflare export are described in `docs/ops/server-logging.md`.

## Azure Foundry instead of OpenRouter (optional, off by default)

`/turn`, `/group_turn` and `/lecture_turn` use OpenRouter unless `LLM_PROVIDER` is `foundry` (`cloudflare/llm.js`). Deploying this code alone changes nothing: the OpenRouter request stays the same. Scores still come from `judge_rubric.json`; the model only labels typed teacher lines and writes the student and coach text. A different model can label some typed lines differently, so check that before switching a class.

**Switch (owner).** Set `LLM_PROVIDER` last; nothing uses the other values before that.
```bash
cd cloudflare
wrangler deploy                          # code only; still OpenRouter
wrangler secret put FOUNDRY_ENDPOINT     # https://<resource>.openai.azure.com/openai/v1/
wrangler secret put FOUNDRY_DEPLOYMENT   # gpt-4.1-mini
wrangler secret put FOUNDRY_API_KEY      # paste the key at the prompt, never on the command line
wrangler secret put LLM_PROVIDER         # foundry
```
Then play one typed turn and check that `diag.student.source` in the response is `model`. `no_key` means a Foundry value is missing or invalid; the game then shows scripted lines and does not send anything to OpenRouter.

**Go back.** `wrangler secret delete LLM_PROVIDER`. Keep `OPENROUTER_API_KEY` set so this works at once.

`FOUNDRY_REASONING_EFFORT` is only for reasoning deployments (`none` for gpt-6-luna). Leave it unset for gpt-4.1-mini. Azure retires gpt-4.1-mini on 2027-04-14 ([schedule](https://learn.microsoft.com/en-us/azure/foundry/openai/concepts/model-retirement-schedule)) and can upgrade the deployment to gpt-6-luna by itself if auto-update is on. When that happens, set the value to `none`: at its default effort the 20-token typed-line label can be cut off.

**On this PC.** `node tools/llm_backend/worker_local.mjs` runs the same three routes on `127.0.0.1:8008`, the desktop game's default address, with Foundry settings from `.local/foundry.json` (or `FOUNDRY_CONFIG_FILE`). It has no database. While it runs, any desktop game or test on this PC that uses port 8008 makes paid calls.
