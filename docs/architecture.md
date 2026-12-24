# Architecture

Module contracts and test boundaries: [refactoring.md](refactoring.md).
Currency policy and monetary units: [currency.md](currency.md).

## Components

```text
AiOverviewControlWidget.qml       Runtime controller and bar pills
DashboardContent.qml             Dashboard/hero/cards presentation
LocalAnalyticsReader.qml         Bounded JSON subprocess lifecycle
CurrencyFormatter.qml            Display-only monetary conversion
AiOverviewControlSettings.qml     Settings, provider selection, health UI
AiOverviewControlI18n.qml         Locale loading and interpolation
ProviderLogo.qml                  Local provider-logo resolution and fallback icons
HeaderAction.qml                  Icon-only capsule button shared by the popout, cards, and windows
AiOverviewSettingsWindow.qml      Standalone settings window and About window (hosts the settings page)
AiOverviewDashCard.qml            Dashboard "AI quotas" card; reads dash-snapshot.json, never queries providers
presentation/Quota.js             shared selection, remaining time and display units
pill/QuotaValue.qml               horizontal and vertical quota values in the widget and preview
lib/BarWindows.js                 bar window selection: barWindowOverrides parsing and the windows the pill shows
detect/DetectProvidersPanel.qml   Provider detection panel, shared by the dashboard sheet and the settings Providers group
detect/ProviderDetect.js          Provider detection: sorts health evidence into ready / unverified / already tracked
ClaudeProfiles.js                 Claude profile parsing and the per-profile details view model
providers/get-provider-usage      Multi-provider dispatcher and normalization
providers/native/*.bash          Native provider fetch implementations
providers/get-exchange-rates     Validated/cache-backed daily USD rate quotes
providers/get-provider-health     Prerequisite checks for settings and provider detection, with the evidence found
providers/claude-statusline-bridge Optional Claude Code statusLine wrapper: records rate_limits for get-claude-usage, then runs the chained status line
providers/get-usage-history       Local usage history reader
providers/record-usage-history    Serialized usage-history append and retention trim
providers/get-history-stats       Snapshot count and last trim, shown next to the retention setting
providers/export-usage-history    Usage history export (CSV/JSONL)
providers/send-quota-alert        Deduplicated quota notification sender; click opens the provider via IPC `focus`
providers/get-codex-usage         Codex app-server protocol bridge
providers/get-claude-usage        Claude local analytics and quota bridge
providers/get-copilot-usage       Authenticated GitHub Copilot quota bridge
providers/get-antigravity-usage   Local Antigravity session quota bridge
providers/get-9router-analytics   9Router local telemetry blob (expanded card)
providers/get-pi-analytics        pi coding-agent local session telemetry blob (expanded card)
providers/get-hermes-analytics    Hermes agent local state telemetry blob (expanded card)
providers/get-local-analytics     Codex, OpenCode, oh-my-pi, T3 Code, Goose and Factory Droid local telemetry (expanded card)
providers/reset-provider-limits   Redeems one held Claude/Codex limit reset per confirmed click
providers/http-common             Sourced helper: secret headers to curl through --config, never argv
providers/local-cost-common       Sourced helper: Hermes ledger cost SQL and LiteLLM list-price lookup
providers/claude-profile-common   Sourced helper: Claude profile id to CLAUDE_CONFIG_DIR lookup
providers/get-provider-wrapper    Single-provider wrapper
providers/get-*-usage             Canonical provider entrypoints
scripts/package-release           Release archive build and validation
```

Most API-backed and informational providers expose a normalized JSON
`get-<id>-usage` entrypoint that delegates through `get-provider-wrapper`. The
specialized Claude helper emits `KEY=VALUE` analytics for the dispatcher to
normalize, `pi` and `hermes` use inline dispatcher envelopes plus
`get-pi-analytics` / `get-hermes-analytics`, and `ori` uses an inline envelope
alone. Note that the "stub" shape
describes only the entrypoint file: several adapters implement their real logic
as native envelopes inside `get-provider-usage` (for example `commandcode`,
`ollama`, and Antigravity), while the thin `get-<id>-usage` files remain the
stable contract surface.

## Runtime flow

1. The widget resolves its own plugin directory through `PluginService` or its QML URL.
2. It verifies that the dispatcher and core commands are available.
3. It executes `get-provider-usage <provider-csv> <copilot-helper>`.
4. The dispatcher calls one adapter per provider and validates every result with `jq`.
5. QML normalizes the JSON array, isolates errors, updates stale timestamps, and renders cards.
6. Claude details come from the dispatcher item of each Claude provider (`claude` and every `claude-*` profile): the adapter puts the local analytics in `.analytics`, and the dashboard builds one details panel per provider from it through `ClaudeProfiles.details()`. No extra process runs; an OAuth error keeps the local analytics next to the error.
7. `pi` follows the same isolation principle via a lighter mechanism: its dispatcher-side envelope (`fetch_pi_native`, inline in `get-provider-usage`) only ever reads a cached snapshot and never scans session files itself; the expanded card's own process (`get-pi-analytics`) does the actual scan on the normal refresh cycle.
8. `hermes` splits the same way, but its collapsed-card envelope (`fetch_hermes_native`) queries `~/.hermes/state.db` directly instead of a cache: the aggregates are indexed SQLite sums that complete in milliseconds, so first paint carries real numbers without waiting for the analytics process.
9. `herdr` needs no analytics process either: its envelope (`fetch_herdr_native`) reads each herdr-core instance's `terminals.json` registry and tells a running core by its `core.lock` flock in `/proc/locks` or its listening socket in `/proc/net/unix`, never running `hc`, and carries the agent list for the expanded card in `.herdr`.
10. `ori` needs no analytics process: its envelope (`fetch_ori_native`) reads the per-session `metadata.json` files Ori writes under `~/.ori/global/.ori/logs/sessions`, only those touched since the start of the month or the last 7 days (at most 2,000), and sums them in one `jq` pass.
11. After each refresh the widget writes `dash-snapshot.json` (owner-only, in the plugin cache directory) with the providers ordered for the overview. The Dashboard card (`AiOverviewDashCard.qml`) only reads and watches that file, so adding the card starts no extra provider requests; until the bar widget has refreshed once, the card has nothing to show.
11. Limit resets run only from an explicit confirmation in the expanded Claude or Codex card: the widget calls `providers/reset-provider-limits <provider>` once per click, which sends a single request and never retries or polls.

## Claude adapter

`get-claude-usage` combines the OAuth usage API with local session transcript analytics. All of its caches live under `${XDG_CACHE_HOME:-$HOME/.cache}/AiOverviewControl/` — never inside Claude Code's config dir; the only `~/.claude` file it touches is `stats-cache.json`, which is Claude Code's own file and is only read. On first run after 1.17.2 the legacy `pricing-cache.json` / `usage-cache.json` files are migrated out of `~/.claude` and removed from it.

Claude usage snapshots and transcript caches are scoped by the SHA-256 of the canonical `CLAUDE_CONFIG_DIR` under `claude-profiles/` in the plugin cache; a per-directory `flock` serializes overlapping refresh/retry runs of the same directory, and the shared pricing and version caches are replaced atomically (`mktemp` + `mv`) because profiles refresh in parallel. `ClaudeProfiles.js` validates the settings/UI catalog; `claude-profile-common` resolves explicit profile IDs for the dispatcher and readiness helper without shell evaluation. IDs remain distinct through history, notifications and IPC, while logos and console links use Claude's brand. Pricing and version caches remain shared. When the OAuth usage request is rejected or fails, the item carries `.error` with `.usage` null but keeps `.analytics`, so the details panel still shows local history. A transient failure (HTTP 429 or 5xx, network) instead reuses the last good usage snapshot, at any age, with its original fetch time as `usage.updatedAt`, so the card turns visibly stale after two refresh intervals rather than passing old numbers off as live. A window in that snapshot whose `resets_at` has already passed reports 0% with no reset time instead of its pre-reset percentage. HTTP 429 and 5xx also start a backoff recorded in `claude-usage-backoff.json` in the account cache (`until`, `failures`, `status`): no usage or credits request is sent until it ends. The delay is the 120 s cache TTL doubled per consecutive failure up to 30 minutes, or the response's `Retry-After` (seconds or an HTTP date) when longer, capped at one hour; a deadline beyond that cap (the clock moved back) is ignored, a network failure (HTTP 000) starts none, and a successful request removes it. Because it sits under the account `flock`, every widget instance (Dux Shell builds one per bar screen, each with its own refresh timer) and every overlapping refresh shares it. While it holds, the item carries `usage.retryAt` (ISO time of the next request) and `usage.retryReason` (`rate_limited` or `server_error`); without a snapshot the error message names the next attempt.

Transcript analytics over `~/.claude/projects/**/*.jsonl` (31-day window) use a per-transcript extraction cache, `claude-transcripts.tsv`: jq parses each session file once per (size, mtime) and keeps only its assistant-message rows (local date, model, token counts, session, cwd). A refresh re-parses only files that changed — normally just the active session — and awk aggregates the cached rows, so daily buckets, costs and pricing updates never need a re-parse. Rows carry the local date, so a UTC-offset change (timezone or DST) rebuilds the cache; a batch whose jq call fails is not cached and is retried on the next refresh. The rewrite goes to a temporary file that an exit trap removes; under the account lock each run also drops partial rewrites a killed run left behind, plus the unscoped `claude-transcripts.tsv` / `claude-usage-cache.json` that predate the per-account caches. The `claude --version` probe used for the API User-Agent is cached for 24h in `claude-version-cache.json` instead of spawning the CLI per refresh.

Model pricing comes from LiteLLM's public `model_prices_and_context_window.json` on `raw.githubusercontent.com`, refreshed at most once per day into `claude-pricing-cache.json`; on fetch failure the last snapshot is reused, and without any snapshot cost fields report 0.00. `AIOC_NO_LITELLM=1` disables this third-party fetch entirely. Hermes reuses the same table, trimmed to per-token prices for every chat model, in `litellm-prices.json` (also daily, same opt-out).

Status line readings: `providers/claude-statusline-bridge`, chained first into Claude Code's `statusLine` command, reads the status line input from stdin, keeps only `rate_limits.five_hour` / `seven_day` (`used_percentage`, `resets_at` in epoch seconds) and merges them into `claude-statusline.json` in the account cache (`{at, five_hour: {usedPercent, resetsAt}, seven_day: …}`) under its own `statusline.lock` (never the account lock, which the adapter holds across requests), then `exec`s the chained command with the same stdin. A window replaces the stored one only for a later window (reset more than 10 minutes later) or a higher percentage of the same window, and only then does `at` move, so an idle session repeating older numbers neither regresses the reading nor keeps it alive. `get-claude-usage` treats a reading with `at` under 10 minutes old as fresh: the usage cache TTL becomes 15 minutes instead of 120 s, and when the reading is newer than the snapshot (or there is none, after a 429/5xx/network failure) its windows replace `FIVE_HOUR_*` / `SEVEN_DAY_*`, `USAGE_UPDATED_AT` takes its `at`, a non-authentication error is cleared and `USAGE_SOURCE=statusline` makes the dispatcher report `source: "claude-statusline"`. `reset-provider-limits` removes the reading with the usage cache after a redemption. Temporary files of a bridge Claude Code cancelled mid-write are swept after a minute.

## Provider contract

Successful adapters return:

```text
provider
source
usage.identity.providerID
usage.identity.accountEmail
usage.identity.loginMethod
usage.primary / secondary / tertiary
  usedPercent
  windowMinutes
  resetsAt
  resetDescription
  displayValue (optional)
  isBalance (optional; true when displayValue is a prepaid balance amount)
  hasLimit (optional; true when a balance is measured against a cap, budget or goal;
            false when a non-balance window is a plain reading with nothing to compare against)
usage.updatedAt
usage.retryAt / retryReason (optional; set while an adapter backs off a failing endpoint)
accounts[] (optional; local multi-account providers)
  windows (concise quota families)
  modelWindows (optional advanced detail)
credits.remaining
```

A window marked `isBalance: true` is a prepaid balance: `displayValue` holds the formatted amount (`$95.50`, `¥9.34`) and `usedPercent` only says whether it is used up (0 or 100). The bar pill, its tooltip and the card header show that amount instead of a percentage; any other window, including an informational `displayValue` such as `Unlimited`, keeps its percentage in the bar. A balance has nothing to compare with unless the adapter also sets `hasLimit: true`, so it is information rather than a warning: the pill, the card header, the history line and the Dashboard card show it in the neutral text colour, the card draws no usage bar and the header ring stays empty. Only a used-up balance (`usedPercent` 100) takes the error colour. A balance measured against a cap (`hasLimit: true`, such as OpenRouter's **Key balance** against the key's spending cap) sets `usedPercent` to the share of that cap already spent, and keeps the bar and the usage colours.

The same rule covers readings that are not balances. A window the adapter marks `hasLimit: false` (spend without a budget, coding-agent telemetry, a status or plan line) has `usedPercent` 0 by construction, so a percentage would fake a measurement. The pill, its tooltip and the card header show its `displayValue` (a dash when it has none) in the neutral text colour, the card draws no usage bar, the header ring stays empty, and the fleet's average load leaves it out. Adapters set it on the **Spent today** and week lines of OpenRouter, an uncapped OpenRouter key, the month-to-date spend of `anthropic` and `openai` without a budget (`hasLimit: true` once a budget is set), every `pi`, `omp`, `t3code`, `herdr`, `ori`, `hermes`, `opencode` (local), `9router` and `cloudflare` window, the Vercel and Cline spend lines, and the status lines of `ollama`, `nvidia`, `replicate` and Kimi's voucher/cash split. A window without the field keeps the quota behaviour.

Errors return:

```json
{
  "provider": "example",
  "source": "example-api",
  "error": {
    "code": 2,
    "kind": "provider",
    "message": "EXAMPLE_API_KEY is not set."
  }
}
```

## Codex protocol

`get-codex-usage` starts `codex app-server`, completes the `initialize` / `initialized` handshake, sends `account/read` and `account/rateLimits/read`, then maps the official response to the common schema. The bridge reads until both account and rate-limit responses arrive instead of closing stdin after a fixed delay. It retries an authenticated account's transient rate-limit failure once, then may reuse a successful snapshot for up to 15 minutes while preserving its original `updatedAt` timestamp. Authentication failures never fall back to cached data. The bridge uses a bounded process lifetime and never reads browser state.

Window labels are derived from `windowDurationMins`, not from whether app-server placed a limit in `primary` or `secondary`. This matters for current weekly-only responses, where `primary.windowDurationMins` is `10080` and `secondary` is null. OpenAI's current pricing page still documents a shared five-hour window with additional weekly limits, so a weekly-only app-server payload is handled as a temporary or account-specific response shape rather than interpreted as a confirmed policy removal.

## Antigravity protocol

`get-antigravity-usage` reads local Antigravity OAuth sessions from the `agy` CLI token file (`~/.gemini/antigravity-cli/antigravity-oauth-token`), desktop keyring, and each IDE SQLite state database. The keyring holds two entries under `service=gemini`: `antigravity-unified`, the sign-in the app and `agy` share, and the older `antigravity`. Each sign-in has its own OAuth client and Google answers `unauthorized_client` for the other one, so the likely client is tried first and the second only after that answer. Stated plainly: for IDE sessions the adapter scrapes the Google refresh token out of Antigravity's `state.vscdb` (peeling base64/protobuf layers), exchanges it at `oauth2.googleapis.com` using the OAuth client credentials embedded in the public Antigravity/gemini-cli bundles (not secrets — any install exposes them; overridable via env), and calls Google's internal Cloud Code endpoints with the Antigravity IDE's User-Agent. Google gives each account its quota pools per client identity (one account receives Gemini Models only as the `agy` CLI, another receives the Claude and GPT pool only as the IDE), so the quota summary is asked a second time as `antigravity/cli/<version>` and the groups the first answer lacks are added; a failed second answer leaves the first unchanged, and `ANTIGRAVITY_USER_AGENT` pins a single identity. The provider is opt-in (disabled unless selected), and tokens only ever travel to Google: refresh tokens are form-encoded from stdin and bearer tokens use an ephemeral curl config descriptor, so neither secret is printed or placed in process arguments. It refreshes each session and calls `v1internal:loadCodeAssist` followed by `v1internal:retrieveUserQuotaSummary` on `daily-cloudcode-pa.googleapis.com`. Supplying the account's Cloud Code Assist project is essential: an empty request may receive a generic entitlement view and incorrectly report 0% use. When the project is absent the account reports an error instead. A session refreshed with the unified client also sends `X-Aicode-Account-Track: consumer`, as the app does: without it Google treats the client as unsupported (`GOOGLE_TOS_NOT_SUPPORTED_BY_CLIENT`), names no project and refuses the quota summary with HTTP 403. `v1alpha:fetchQuotaStatus` on `aicode.googleapis.com` answers for the token alone, but it must not be used: the app only compares it in the background, and it can report a used pool as unused (issues #171 and #173). An account signed in twice is read from the first session that answers. The running app's own answer is cached, so it never replaces cloud numbers: it adds the groups the cloud leaves out, and is used whole, last, for an account no stored session could be read for.

Quota-summary groups publish separate 5-hour and weekly `windows` for **Gemini Models** and **Claude & OpenAI Models**. Unknown window kinds and buckets without a numeric remaining fraction are omitted rather than invented; if no readable window remains, that account reports a schema error. The compact card chooses the most constrained window, while the expanded single-account and multi-account views render every reported window. If quota-summary is unavailable on a deployment, the adapter retries the previous `fetchAvailableModels` method and preserves its per-model values in `modelWindows`; that fallback groups models by family and exposes the optional `showAntigravityModelDetails` troubleshooting view.

Every account request captures HTTP status and validates the response schema. Partial failures are retained in `accountErrors` while healthy accounts remain usable; an all-account failure becomes a provider error carrying the first precise cause instead of the generic “no session” message.

## pi protocol

`pi` is Analytics-only (no quota API) — same tier as Claude's local half, Cloudflare, and 9Router. It splits the same way 9Router does: `fetch_pi_native()` (inline in `get-provider-usage`) builds the cheap collapsed-card envelope, and the standalone `providers/get-pi-analytics` does the real work for the expanded "pi telemetry" card.

`get-pi-analytics` scans `~/.pi/agent/sessions/**/*.jsonl` (recursively, `find -L` — the sessions directory may be a symlink to a synced folder, and plain `find` silently returns nothing in that case). Each session file is aggregated once (cwd from its `{type:"session"}` header, tokens/cost from `{type:"message"}` lines with a `usage` payload) and the whole file's totals are bucketed to its local start day — sessions are not split across midnight, matching the existing `~/.pi/agent/extensions/session-breakdown.ts` TUI tool's convention. Provider/model come directly off each message; a `{type:"model_change"}` fallback exists for older/partial formats. Results are cached at `${XDG_CACHE_HOME:-$HOME/.cache}/AiOverviewControl/pi-analytics-cache.json` with a 120s TTL (matches the default `refreshInterval`), so the full scan only runs once per window regardless of poll frequency; the envelope function only ever reads that cache, never triggering a scan itself.

## Hermes protocol

`hermes` ([NousResearch/hermes-agent](https://github.com/NousResearch/hermes-agent)) is the only **dual-nature** entry: an agent harness that is simultaneously a provider front (it routes its own spend through Nous Portal, OpenRouter, and friends). The dashboard therefore tags it `Agent · Provider`, and the two natures come from different files under `$HERMES_HOME` (default `~/.hermes`):

| Nature | Source | Rendered as |
| --- | --- | --- |
| Agent harness | `state.db` — `sessions` joined to `session_model_usage` | Today/Week/Month tokens + cost, 7-day chart, top models, top projects, session sources, session/message/API-call counters |
| Provider front | `config.yaml` (`model.default`, `model.provider`) and `auth.json` (`active_provider`) | Card identity line (`<billing provider> · <default model>`), login method, "Open console" → [Nous Portal](https://portal.nousresearch.com) |

Coverage is Analytics-only: Hermes exposes no local quota API. Its ledger often leaves cost unresolved (`cost_status = 'unknown'`, or zero costs in older ledgers) because pricing happens upstream. Those rows are priced per model at LiteLLM list price; `included` rows stay free and ledger costs are kept. A model with no LiteLLM entry (a local Ollama tag, for example) leaves its totals unknown rather than partial. The expanded chart plots cost when every day is priced and some of it is paid, and tokens otherwise.

All SQLite access is `-readonly`: the gateway keeps `state.db` live in WAL mode, and the adapter must never take a write lock on a database the agent is actively using. Usage rows bucket to each session's **local start day** (`date(started_at,'unixepoch','localtime')`), matching the pi adapter's convention — sessions spanning midnight are not split.

`providers/get-hermes-analytics` caches its snapshot at `${XDG_CACHE_HOME:-$HOME/.cache}/AiOverviewControl/hermes-analytics-cache.json` with a 120s TTL (matches the default `refreshInterval`). Counters are queried independently rather than as one combined `SELECT`, so an older Hermes schema missing a table degrades that single counter instead of zeroing all of them. A missing `state.db` returns a provider error, and a missing `sqlite3` binary returns a runtime error — never a crash or an empty card.

## Settings keys

| Key | Default | Purpose |
| --- | --- | --- |
| `providerSelection` | `codex,claude,copilot` | Comma-separated provider IDs. |
| `refreshInterval` | `120000` | Poll interval in milliseconds. |
| `showErrorProviders` | `true` | Keep provider failures visible. |
| `pillMode` | `auto` | Automatic, custom, or highest-usage (`top`) bar provider list. |
| `pillProviders` | selection | Strict custom bar provider subset; independent from the tracked provider list. |
| `barWindowOverrides` | empty | Per-provider bar usage window (`provider:slot`, e.g. `claude:secondary`); slot is `primary`/`secondary`/`tertiary`/`highest`/`all` or a `+`-joined set such as `primary+secondary`, parsed by `BarWindows.js` for both the widget and settings. Absent windows are skipped, with fallback to the primary window when none of the chosen ones exists. Without a pair the bar shows `BarWindows.headlineWindow()`: the primary window, or a later one once it is used up; the card header and ring use the same window. Sorting, hero, fleet rollup and history keep `primaryUsageWindow()`; notifications follow the displayed window by default through `notifyWindowScope`. |
| `densityMode` | `comfortable` | Comfortable or compact card layout. |
| `languageOverride` | `auto` | Plugin locale override. |
| `quotaNotifications` | `true` | Enable desktop quota notifications. |
| `notifyThreshold` | `85` | Global quota notification threshold. |
| `notifyThresholds` | empty | Per-provider `id:percent` notification overrides. |
| `notifyWindowScope` | `displayed` | Quota windows evaluated by `checkNotifications()`: `displayed` (the windows the bar shows, per `barWindowOverrides`), `all` (every window in the payload), or `primary`. |
| `notifyCooldownMinutes` | `0` | Minimum minutes between in-place notification updates; `0` means once per quota window. |
| `historyRetention` | `2000` | Maximum local usage-history snapshots. |
| `pinnedProviders` | empty | Provider IDs sorted before unpinned cards. |
| `providerLogoColor` | current Dux Shell primary color | Monochrome tint for provider logos and notification icons. |
| `pillResetMode` | `off` | The horizontal and vertical pills and their settings previews share `pill/QuotaValue.qml`. Countdown (`compact`) reads `resetsAt`, while `progress` also needs `windowMinutes`. The existing 10-second stale clock updates both without fetching usage. |
| `pillTooltip` | `true` | Show the hover tooltip describing the bar pill's provider, window, percentage, and reset. |
| `pillShowNames` | `true` | Render provider names in the horizontal bar pill; `false` keeps logo + percentage. |
| `pillCompact` | `false` | Tighten the separator and entry spacing of the bar pill. |
| `showClaudeProjects` | `true` | Show Claude local project analytics. |
| `showAntigravityModelDetails` | `false` | Replace Antigravity family rows with per-model rows in expanded cards. |
| `openrouterView` | `key` | OpenRouter main bar: key limit, key balance (`key-balance`) or account credits (`account`); passed to the adapter as `AIOC_OPENROUTER_VIEW`. |

Legacy settings unknown to the current code are ignored.

## Resilience

- Overall collection timeout: 45 seconds.
- Provider failures are data, not dispatcher failures.
- Temporary files live in one per-run directory and are removed on exit.
- Informational, local-runtime, balance-only, and analytics-only providers may return a valid `usage` object with a truthful `0%` placeholder; those placeholders are rendered but not written to history.
- `usage-history.jsonl` records non-zero quota/spend pressure and optional Codex reset-credit balances (including zero); credit-only records have no percentage and are excluded from sparklines. Persistence is handled by `providers/record-usage-history` with serialized append/retention. See [development gates](development-gates.md).
- Fixture-backed test suites export a sandboxed `XDG_CACHE_HOME` before invoking the real dispatcher, so they never append snapshots to a real history store.
- The dashboard marks data stale after two refresh intervals; the bar pill fades a stale provider's percentage and its tooltip says since when.
- Adapters that back off a rate-limited endpoint (Claude: HTTP 429/5xx) serve the last good snapshot with its original `updatedAt` and report the next request as `usage.retryAt`.
- Process command arrays are snapshotted before execution to avoid reactive mutation.

## UI structure

- Bar pill: selected measurable providers. Per provider, `barWindowOverrides` selects which usage windows the pill displays (the automatic headline window by default — primary, or a later window once it is used up — or `primary`, `secondary`/`tertiary`/`highest`, or several at once such as `primary+secondary`/`all`, each tagged with its length); the ranking used by `top` and `auto` pill modes follows the highest displayed number.
- Overview: active/error counts and local backend status.
- Provider manager: add and remove providers without editing settings files.
- Detect providers: the header magnifier (and the empty state) opens a sheet over the dashboard; the settings Providers group embeds the same `detect/DetectProvidersPanel.qml`. It runs `get-provider-health` over the whole catalog except Claude profiles. Each ready item carries `evidence: {kind, label}` (`key` variable name, `login` sign-in file, `local` data store, `vault` configured keyring spec, `cli` command on `PATH`, `keyring` the bare `secret-tool`; labels are names or `~` paths, never values). `ProviderDetect.classify()` ticks `key`/`login`/`local`/`vault`, leaves `cli`/`keyring` unticked as sign-in not verified, and lists already tracked providers separately; the host saves the merged selection once.
- Filter: shown when more than five cards are visible. Status chips (All / Live / Issues, with counts) appear whenever any provider is configured.
- Cards: collapsed preview, expanded windows, identity, credits, source, and timestamps.
- Pace: `BarWindows.pace(window, nowMs)` (in `lib/BarWindows.js`) returns the even-use share elapsed (`expected`), the minutes to the reset, and whether the window `runsOut` before it (past 15% of the window and 5 points over even use), or null for a balance, an `Unlimited` allowance, a window without `windowMinutes` or `resetsAt`, or a reset outside the window. `UsageBar` draws the tick and the flame from it and shows the numbers on hover; the widget's `paceFor()` re-evaluates with the stale clock and reads a cached module without `pace()` (a shell running since before the update) as no pace.
- Claude details: one panel per Claude provider (the default account and every profile) with token/cost history, model and project distribution.
- pi details: token/cost history, 7-day chart, top models, top projects (same expanded-card slot pattern as 9Router).
- Hermes details: identity pills (default model, billing provider, session/message/API-call counters, version), token/cost tiles, 7-day cost (or token) chart, top models, top projects, and session-source badges.

## Validation

```bash
find providers -maxdepth 1 -type f -print0 | xargs -0 bash -n
for test in tests/*.sh; do bash -n "$test"; done
bash -n scripts/package-release
find providers -type f -print0 | xargs -0 shellcheck -S warning
shellcheck -S warning tests/*.sh scripts/package-release
QT_FORCE_STDERR_LOGGING=1 qmllint *.qml detect/*.qml pill/*.qml tests/settings-window.qml
./providers/get-provider-health "codex,claude,copilot,pi" | jq .
./providers/get-provider-usage "codex,claude,copilot,pi" ./providers/get-copilot-usage | jq .
./providers/get-pi-analytics | jq .
./providers/get-hermes-analytics | jq .
for test in tests/*.sh; do bash "$test"; done
```
