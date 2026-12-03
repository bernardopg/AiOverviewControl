# Provider verification

This document records the upstream surface used by each adapter. It was reviewed on 2026-08-26. Provider APIs change; re-check these links before changing an adapter. See `docs/providers.md` for the full per-provider reference (plans, billing, flagship models, changelog).

## Verified quota, balance, or billing surfaces

| Provider | Upstream source | Plugin use |
| --- | --- | --- |
| Codex | [Codex app-server](https://developers.openai.com/codex/app-server/) and generated protocol schema | `account/read` and `account/rateLimits/read`. Windows are **model-agnostic** — the GPT-5.6 tier rename (Sol / Terra / Luna, 2026-07-09) does not change the schema; the adapter labels windows by `windowDurationMins` (300 → Session, 10080 → Weekly), so no per-model handling is required. Since the 2026-04 shift to token-based metering, `rateLimitResetCredits.availableCount` / `individualLimit` feed the credits line. The same response carries `credits` (`hasCredits`, `unlimited`, `balance`), `individualLimit` spend control and `rateLimitResetCredits` (`availableCount`, `credits[]` with `title`, `expiresAt`, `status`); a confirmed reset calls `account/rateLimitResetCredit/consume` with an `idempotencyKey`. |
| OpenRouter | [API key information](https://openrouter.ai/docs/api-reference/limits) | Limit, remaining balance, daily and monthly usage. `usage` is lifetime spend while `limit` resets with `limit_reset`, so the key-limit bar uses `limit - limit_remaining` (or the matching `usage_daily/weekly/monthly`) for the current window. `free_model_daily_requests` (`used` / `limit`, 50 or 1,000 per day, reset 00:00 UTC) becomes the bar for a key without a spending cap. Account balance: [`GET /api/v1/credits`](https://openrouter.ai/docs/api/api-reference/credits/get-remaining-credits) returns `total_credits` and `total_usage`; the reference says "Management key required", but on 2026-11-16 an ordinary inference key got HTTP 200 and the same totals as openrouter.ai/credits, so the adapter asks with the inference key unless `OPENROUTER_MANAGEMENT_KEY` is set. [`GET /api/v1/activity`](https://openrouter.ai/docs/api/api-reference/analytics/get-user-activity-grouped-by-endpoint) refuses ordinary keys (HTTP 403 `Only management keys can fetch activity for an account`), so the per-model rollup needs a management key. An [OAuth PKCE](https://openrouter.ai/docs/use-cases/oauth-pkce) exchange (`POST /api/v1/auth/keys`) returns an ordinary `sk-or-v1-` key. Errors are `{error:{code,message,metadata?}}`; 402 carries `metadata.limit_source` (`openrouter_credits`, `openrouter_key_limit`, `openrouter_in_flight_budget`). |
| DeepSeek | [Get user balance](https://api-docs.deepseek.com/api/get-user-balance/) | Remaining account balance. |
| Kimi/Moonshot (balance) | [Balance API](https://platform.kimi.ai/docs/intro) — `GET https://api.moonshot.ai/v1/users/me/balance` | Account balance where available for the selected regional host (USD on `.ai`, CNY on `.cn`). Uses an Open Platform key (`sk-xxx`). |
| Kimi Code (subscription quota) | First-party Kimi Code CLI usage client — `GET https://api.kimi.com/coding/v1/usages` (also global `api.kimi.ai`), `Authorization: Bearer sk-kimi-xxx`, `Accept: application/json` | Exact 5h counts in `limits[]`, plus optional `usages.limit_5h`, `limit_7d`, and `limit_month_total` ratio pools (`used_ratio`, `reset_time`). `limit_month_code` is a breakdown of the combined monthly total, not a separate allowance. The adapter does not invent a weekly window the plan does not return. Separate from Open Platform balance. This is a CLI-owned rather than public Open Platform API contract, so it remains best-effort. |
| Command Code | [Provider API](https://commandcode.ai/docs/provider) — experimental `GET https://api.commandcode.ai/alpha/billing/credits`, plus `/alpha/whoami` and `/alpha/billing/subscriptions` | Uses `COMMAND_CODE_API_KEY`, or the `apiKey` written by `cmd login` to protected `~/.commandcode/auth.json`; the explicit environment variable wins. Reports the 5-hour/weekly windows and monthly credit balance when supplied. The experimental response may return null windows for an account; the adapter then exposes the available credit information without fabricating a percentage. |
| OpenCode Go | [Go plan documentation](https://opencode.ai/docs/go/) and the [upstream usage handler](https://github.com/anomalyco/opencode/blob/b5caa022/packages/console/app/src/routes/zen/go/v1/usage.ts) — `GET https://opencode.ai/zen/go/v1/usage` | Uses `OPENCODE_API_KEY`, or the OpenCode CLI key at `${XDG_DATA_HOME:-$HOME/.local/share}/opencode/auth.json`. Returns server-computed 5-hour, weekly, and monthly `usagePercent` plus `resetInSec`; the adapter accepts only a complete valid three-window payload, otherwise it falls back to the documented `/zen/go/v1/models` auth-only endpoint. `useBalance: true` is shown as enabled fallback, never as a made-up balance. The endpoint is upstream-implemented but not a documented public contract, so it is treated as unstable. |
| 9Router | Local provider-owned SQLite/JSON usage store | Requests, tokens, and tracked cost; no network request. |
| Claude Code | Provider-owned local JSONL and credentials under `~/.claude` (or `$CLAUDE_CONFIG_DIR` when set); OAuth `api.anthropic.com/api/oauth/usage` | Local analytics plus the account's own usage endpoint. Since the Claude 5 rollout the response carries a canonical `limits[]` array (`kind`: `session`, `weekly_all`, `weekly_scoped` with `scope.model.display_name`, e.g. a weekly Fable allowance); the adapter prefers it and falls back to the flat `five_hour`/`seven_day` objects. `extra_usage` exposes usage-credit state (`monthly_limit`, `used_credits`, `currency`). The endpoint is account-scoped and undocumented — treated as best-effort. The request adds `?cedar_ember=1` (with a `claude-cli/<version> (external, cli)` User-Agent, which the endpoint requires for that block) to read limit-reset grants (`grants[]`: `resets_left`, `ends_at`, `usable_now`, `paused`), and `spend` gives the monthly spend limit and spend as minor units plus an exponent. A usage-billed seat (Claude Enterprise) answers with no session or weekly window (`five_hour` and `seven_day` null, `limits[]` empty), only `extra_usage` and `spend`: the adapter accepts that answer and shows spend against the cap as the card's only window, labelled with the cap's period from the active `limits[]` entry (`group`: `daily`, `weekly` or `monthly`, with its `resets_at`) and monthly otherwise, as Claude Code does. `extra_usage` amounts are minor units (`decimal_places`) and its `utilization` is a percentage. A seat with no cap keeps the plan windows (issue #148). Usage credits come from `GET /api/oauth/organizations/<org>/prepaid/credits` (balance and `promo_tranches`), cached for 10 minutes per organization; the organization UUID is read from Claude Code's `.claude.json`. A `403`/`404` there (a Team member, a plan without usage credits) is recorded and not asked again for 24 hours, and a `429` pauses the usage endpoint too, since both share the account's rate limit. A confirmed reset posts `{program:"cedar_ember", grant_id, request_id}` to `/api/organizations/<org>/reset_rate_limits`, as the Claude Code CLI does. |
| GitHub Copilot | Authenticated `copilot_internal/user` response used by GitHub's Copilot clients | `quota_snapshots.premium_interactions` — `remaining`, `entitlement`, `percent_remaining`, `overage_count`, `unlimited`, `has_quota`. Reset date from top-level `quota_reset_date_utc`. Chat/completions suppressed when `unlimited: true` and `entitlement: 0` (no cap). `token_based_billing: true` marks accounts migrated to GitHub AI Credits (usage-based billing, 2026-06-01); `access_type_sku` distinguishes Education/Student grants (`free_educational_quota`) and free tier from paid Pro, and the adapter surfaces it in the account label. This endpoint is not a documented public API and may change. |
| Antigravity | Local OAuth from the `agy` token file, desktop keyring, or IDE state; Cloud Code Assist `loadCodeAssist` + `retrieveUserQuotaSummary` on `daily-cloudcode-pa.googleapis.com` (fallback `fetchAvailableModels`) | Per-account Gemini / Claude & OpenAI 5-hour and weekly quota windows and resets. Fixture-backed tests cover both methods, malformed windows, fallback, partial account failure, and file-token discovery. The internal endpoints remain explicitly unstable. |
| Z.ai / GLM | [Z.ai API reference](https://docs.z.ai/api-reference/introduction) — `GET /api/monitor/usage/quota/limit`; China mirror on `open.bigmodel.cn` | Timed quota windows, percentages, reset timestamps, remaining units, and plan tier. Falls back to `GET /paas/v4/models` when the quota endpoint is unavailable. |
| Fireworks AI | [List quotas](https://docs.fireworks.ai/api-reference/list-quotas) | `GET /v1/accounts/{account_id}/quotas` when `FIREWORKS_ACCOUNT_ID` is set; otherwise inference-model API validation. |
| xAI (Grok Build / SuperGrok) | Grok CLI billing — `GET https://cli-chat-proxy.grok.com/v1/billing?format=credits` (same surface the official CLI uses after `grok login`) | Weekly or monthly `creditUsagePercent` plus period end from `config.currentPeriod`. An omitted percent on a parseable period is zero usage. Credentials: `~/.grok/auth.json` (or `$GROK_HOME`). Expired OIDC access tokens are renewed by the installed Grok CLI when a refresh token is present. Plan label from `/v1/settings` → `subscription_tier_display`. |
| xAI (API prepaid) | [Billing Management](https://docs.x.ai/developers/rest-api-reference/management/billing) — `GET https://management-api.x.ai/v1/billing/teams/{team_id}/prepaid/balance` | Prepaid ledger in inverted USD cents (`total.val` `"-1250"` → `$12.50`). Requires a Management key (`XAI_MANAGEMENT_KEY` / `XAI_MANAGEMENT_API_KEY`), not an inference key, plus `XAI_TEAM_ID`. |

## Verified analytics surfaces (consumption counters, not remaining quota)

| Provider | Upstream source | Plugin use |
| --- | --- | --- |
| Cloudflare | [GraphQL Analytics API](https://developers.cloudflare.com/analytics/graphql-api/) — `aiInferenceAdaptiveGroups` dataset | 7-day and latest-day requests/neurons when `CLOUDFLARE_ACCOUNT_ID` is set. Explicitly **not** a billing measure per Cloudflare's docs; graceful fallback to the token-verified note card. The dedicated Workers AI analytics tutorial was removed in 2025 — verify the node/fields via GraphQL introspection before relying on them. |
| pi | Provider-owned local JSONL under `~/.pi/agent/sessions` | Local cost, tokens, models, and projects via `get-pi-analytics`; no quota API and no network request. |
| Ori | Provider-owned local JSON under `~/.ori/global/.ori/logs/sessions/<id>/metadata.json`, written by `ori` for every session it runs (each session also lands in the starting workspace's `.ori/logs/sessions`, so only the global copy is read) | Cumulative `usage.costUsd`, `inputTokens`, `outputTokens` and `model` per session, summed into today, the last 7 days and the calendar month by the session's `endedAt`. Ori's SQLite stores and its encrypted credentials under `~/.ori/auth` are never opened; no network request. |
| Hermes | Provider-owned local SQLite under `$HERMES_HOME` (default `~/.hermes`): `state.db` (`sessions`, `session_model_usage`), plus `config.yaml` / `auth.json` for identity | Local sessions, tokens, API calls, models, projects, and session sources via `get-hermes-analytics`; billing provider and default model for the card identity. Read-only access (the gateway holds the database in WAL mode); no quota API and no network request. Upstream: [NousResearch/hermes-agent](https://github.com/NousResearch/hermes-agent). |

## Verified authentication or runtime surfaces

| Provider | Upstream source | Plugin use |
| --- | --- | --- |
| Gemini | [Gemini API models](https://ai.google.dev/api/models) — `GET https://generativelanguage.googleapis.com/v1beta/models`; Gemini CLI: `loadCodeAssist` and `retrieveUserQuota` on `https://cloudcode-pa.googleapis.com/v1internal` as called by [google-gemini/gemini-cli](https://github.com/google-gemini/gemini-cli/blob/main/packages/core/src/code_assist/server.ts) | API-key validation via `x-goog-api-key`. With a Gemini CLI sign-in and a Code Assist Standard/Enterprise project, per-model daily quota (`remainingFraction`, `resetTime`). Live-checked 2026-10-26: an individual account now gets `UNSUPPORTED_CLIENT` from `loadCodeAssist`, which the card reports. |
| Mistral | [Models API](https://docs.mistral.ai/api/#tag/models) — `GET https://api.mistral.ai/v1/models` | API-key validation. (`/v1/billing` and `/v1/usage` return `404`.) |
| Ollama | [`/api/tags`](https://docs.ollama.com/api/tags) and [`/api/ps`](https://docs.ollama.com/api/ps) | Installed and running models. |
| NVIDIA NIM | NGC key caller info (used by the official `ngc` CLI / `ngcsdk`) — `POST https://api.ngc.nvidia.com/v3/keys/get-caller-info` | Real key validation: `401` for an invalid key, key type and owner for a valid one. No documented balance API; credits at `build.nvidia.com/credits`. |
| Neuralwatt | [Quota API](https://docs.neuralwatt.com/api/quota) — `GET https://api.neuralwatt.com/v1/quota` | Prepaid USD balance, subscription kWh allowance and per-key allowance. |
| Ollama Cloud | [Balance API](https://docs.ollama.com/api/balance) — `GET https://ollama.com/api/balance` | Included monthly credits or legacy session/weekly limits, and purchased credits. |
| Anthropic API | [Usage and Cost Admin API](https://platform.claude.com/docs/en/manage-claude/usage-cost-api) — `GET https://api.anthropic.com/v1/organizations/cost_report` | Month-to-date and today's spend (amounts in cents). No balance or spend-limit endpoint for Console organizations. |
| OpenAI API | [Admin APIs](https://developers.openai.com/api/docs/guides/admin-apis) — `GET https://api.openai.com/v1/organization/costs` | Month-to-date and today's spend. No balance or budget endpoint. |
| Vercel AI Gateway | [AI Gateway REST API](https://vercel.com/docs/ai-gateway/sdks-and-apis/rest-api#check-credit-balance) — `GET https://ai-gateway.vercel.sh/v1/credits` | Credits balance and total used. |
| Cline | [Account API](https://docs.cline.bot/enterprise-solutions/api-reference) — `GET https://api.cline.bot/api/v1/users/me`, `/users/{id}/balance`, `/users/me/plan` | Credit balance (micro-USD) and ClinePass plan. |
| Cloudflare | [Verify API token](https://developers.cloudflare.com/api/resources/user/subresources/tokens/methods/verify/) — `GET https://api.cloudflare.com/client/v4/user/tokens/verify` | Token validation. |
| Vertex AI | [gcloud authentication](https://cloud.google.com/sdk/gcloud/reference/auth/print-access-token) | Local OAuth validation and selected project label. |
| BytePlus ModelArk | [ModelArk API reference](https://docs.byteplus.com/en/docs/ModelArk/1099455) | Models API validation. |
| Qwen/DashScope | [OpenAI-compatible API](https://www.alibabacloud.com/help/en/model-studio/compatibility-of-openai-with-dashscope) — `GET https://dashscope.aliyuncs.com/compatible-mode/v1/models` | Models API validation (best-effort; endpoint not officially documented in the OpenAI-compat surface). |
| Together AI | [Models API](https://docs.together.ai/reference/models) | Read-only API-key validation. Together does not document a stable read-only credits endpoint. |
| Groq | [Models endpoint](https://console.groq.com/docs/api-reference#models) and [rate-limit headers](https://console.groq.com/docs/rate-limits) | API-key validation; with `GROQ_QUOTA_MODEL`, requests/day and tokens/minute from one cached 1-token completion. |
| Cohere | [Cohere API reference](https://docs.cohere.com/reference/about) | Models API validation. |
| Replicate | [Account endpoint](https://replicate.com/docs/reference/http#account.get) | Token validation and account identity. |
| xAI (Grok) | [xAI API reference](https://docs.x.ai/) — `GET https://api.x.ai/v1/api-key` | Inference-key validation returning `{name, api_key_blocked, api_key_disabled, team_blocked, acls, ...}`. No remaining-credits field on this endpoint. Key: `XAI_API_KEY`. |
| MiniMax | [MiniMax API reference](https://platform.minimax.io/docs/api-reference) — `GET https://api.minimax.io/v1/token_plan/remains` (Token Plan keys) or `GET https://api.minimax.io/v1/models` (PAYG keys) | **Token Plan** (`sk-cp-…`, env `MINIMAX_TOKEN_PLAN_KEY` or back-compat `MINIMAX_API_KEY`): `model_remains[].current_interval_remaining_percent` (5h) and `model_remains[].current_weekly_remaining_percent` (7d), with `end_time` / `weekly_end_time` Unix-ms resets. **PAYG** (`sk-api-…`, env `MINIMAX_API_KEY`): `/v1/models` validation only — lists `MiniMax-M3`, `MiniMax-M2.7`, …; balance dashboard-only at `platform.minimax.io/user-center/payment/balance`. |
| Kilo | [Kilo Gateway](https://kilo.ai/docs/gateway) — `GET https://api.kilo.ai/api/gateway/models` | Best-effort models probe. **The endpoint is documented as no-auth**, so a `200` is inconclusive; only a `401` reliably rejects a malformed key. No balance API; `402` on a paid call carries `metadata.buyCreditsUrl`. Key: `KILO_API_KEY`. |

## No documented read-only quota endpoint

AI21, Perplexity, Kiro, Warp, and Amp do not currently provide a public, stable, read-only quota endpoint suitable for this widget. Kiro additionally has **no public API at all** (subscription-only IDE/CLI/Web with SSO login). The plugin therefore reports configured/authenticated status where possible or displays an informational card. It does not scrape dashboards or claim synthetic percentages.

Cursor documents team and Enterprise admin APIs, not an individual quota API. The adapter reads the session the Cursor IDE or `cursor-agent` already stored and calls `GET https://cursor.com/api/usage-summary`, the same route the cursor.com dashboard uses. The included-usage bars are `individualUsage.plan.autoPercentUsed` (Cursor Models) and `apiPercentUsed` (Other Models). `plan.used / plan.limit` is not shown: it can reach 100 while those pools are still partly unused. On-demand appears only when `individualUsage.onDemand.enabled` is true. Older request-quota accounts fall back to `GET /api/usage`.

## Local verification

The surfaces above are exercised locally by the fixture-backed suites in
`tests/` and by the offline readiness checker:

```bash
./providers/get-provider-health "codex,claude,copilot" | jq .
bash tests/test-commandcode.sh          # Command Code windows and fallback
bash tests/test-neuralwatt.sh           # Neuralwatt kWh allowance, balance and key allowance
bash tests/test-cline.sh                # Cline credits, organization balance and ClinePass plan
bash tests/test-nvidia.sh               # NVIDIA NGC key verification
bash tests/test-groq.sh                 # Groq opt-in rate-limit probe and cache
bash tests/test-xai.sh                  # xAI grok login billing, Management API, API-key fallback
bash tests/test-opencode.sh              # OpenCode Go windows, XDG credentials, and fallback
bash tests/test-kimi-code.sh            # Kimi Code routing and quota fixture
bash tests/test-minimax-token-plan.sh   # MiniMax Token Plan vs PAYG routing, exhausted/unavailable/malformed paths
bash tests/test-antigravity-live.sh     # Antigravity live-request safeguards
bash tests/test-quota-alert.sh          # quota notification deduplication
bash tests/test-hermes-analytics.sh     # Hermes telemetry (fixture database)
bash tests/test-ori.sh                  # Ori session telemetry (fixture sessions)
bash tests/test-history-export.sh       # usage-history export round-trip
```

Every suite that runs the real dispatcher (`get-provider-usage`) exports a
sandboxed `XDG_CACHE_HOME`, so fixture-backed snapshots are never appended to
your real `~/.cache/AiOverviewControl/usage-history.jsonl` — otherwise running
the suites locally would draw fixture values (for example Command Code's
constant 30%) into the dashboard sparklines.

CI runs all ten suites on every push (see `.github/workflows/ci.yml`).

## Review policy

1. Prefer an official CLI protocol or documented REST endpoint.
2. Do not call a paid inference endpoint merely to validate a key.
3. Do not scrape authenticated web dashboards.
4. Treat undocumented endpoints as unstable and label them explicitly.
5. Return an informational card when no truthful quota value can be obtained.
