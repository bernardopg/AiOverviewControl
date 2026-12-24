# Changelog

## Unreleased

## 2.11.4 - 2026-12-24

[Release guide](docs/releases/2.11.4.md) · [Antigravity](docs/providers.md#antigravity-google) · [Troubleshooting](docs/troubleshooting.md#antigravity-quota-or-account-layout)

### Fixed

- **Antigravity** shows real usage again for the sign-in that the current app and `agy` CLI share. Version 2.11.3 read it from an endpoint that can report a used pool, such as Gemini Models, as 0% used with a reset that moves on each refresh, and skipped the older sign-in of the same account, which had the right numbers. The adapter now identifies the shared sign-in to Google the way the app does and reads the same quota summary for both. When an account is signed in twice and one sign-in cannot be read, the other one answers (#171, #173).
- **Antigravity** reads the running app again on version 2.42, which serves plain HTTP on loopback only. The app's answer is cached and can lag behind real use, so it no longer replaces the cloud's percentages: it adds pools the cloud leaves out and stands in for an account the cloud cannot answer for.
- **Antigravity** finds the shared sign-in when it is kept in a file because no desktop keyring is available.
- **Antigravity** account rows show the used percentage and the time until the reset for every quota window. A partly used window showed an English sentence from Google instead, without the percentage and in any interface language.

### Thanks

- Thanks to [@ShrHang](https://github.com/ShrHang) for the report (#173), which compared the two keyring entries of one account and pointed straight at the wrong reading.
- Thanks to [@cf2irfgin10-cyber](https://github.com/cf2irfgin10-cyber) for testing 2.11.3 (#171), comparing each pool with the app's own screen and noticing that the running app was not read.

## 2.11.3 - 2026-12-24

[Release guide](docs/releases/2.11.3.md) · [Antigravity](docs/providers.md#antigravity-google) · [Troubleshooting](docs/troubleshooting.md#antigravity-quota-or-account-layout)

### Fixed

- **Antigravity** finds the sign-in that the current app and `agy` CLI share, instead of reporting `No usable Antigravity session was found.` It reads the new keyring entry next to the older one, refreshes each with the OAuth client that issued it, and reads quota for an account without a Cloud Code project. While the app is open, its account is listed even when no stored sign-in can be used, in tracked account cards too (#171).

### Thanks

- Thanks to [@cf2irfgin10-cyber](https://github.com/cf2irfgin10-cyber) for the report (#171), which traced the failure through the keyring entry, the OAuth client, the missing project and the app's own server.

## 2.11.2 - 2026-12-22

[Release guide](docs/releases/2.11.2.md) · [Settings](docs/configuration.md) · [Troubleshooting](docs/troubleshooting.md)

### Fixed

- The settings window opened from the dashboard's gear button now shows new options right after an update. It could keep the page from the previous version until `dms restart`, so **Reset time** was missing there while **Settings → Plugins** showed it. Thanks to [@guidi-injenia](https://github.com/guidi-injenia) for spotting the pattern in [#169](https://github.com/bernardopg/AiOverviewControl/pull/169#issuecomment-7956490702).

## 2.11.1 - 2026-12-22

[Release guide](docs/releases/2.11.1.md) · [Bar pill](docs/usage.md#the-dankbar-pill) · [Installation](docs/installation.md)

### Changed

- **Time progress** now runs under the `5h` and `7d` tags as well as the percentage, so the line is wider and easier to read. The percentage also stays level with its tag on horizontal bars. Thanks to [@guidi-injenia](https://github.com/guidi-injenia) for the follow-up in [#161](https://github.com/bernardopg/AiOverviewControl/issues/161).

### CI

- Check that the shared quota component keeps its properties, so a running shell can load the next update without a restart.
- Update the ClusterFuzzLite Python builder to the December 14 OSS-Fuzz image after its seven-day quarantine.
- Validate release link paths component by component and enforce the seven-day OSS-Fuzz image quarantine using registry upload times.

## 2.11.0 - 2026-12-21

[Release guide](docs/releases/2.11.0.md) · [Settings](docs/configuration.md) · [Installation](docs/installation.md)

### Added

- **Settings → Dashboard** now shares the AI quotas card's provider count and tone with the Dux Shell overview editor.

- **Reset time** in **Settings → Bar pill** shows a countdown beside each quota or a thin line for elapsed time below it. Both options work on horizontal and vertical bars, with a live preview. The default is off. Thanks to [@guidi-injenia](https://github.com/guidi-injenia) for the suggestion in [#161](https://github.com/bernardopg/AiOverviewControl/issues/161).

- Search translated settings and jump to any section. The standalone window offers a floating preview while you scroll. Diagnostics now run one selected check at a time with a local pass/fail result.

### Fixed

- The AI quotas card keeps names and values inside narrow cells, fits six providers in two columns on larger cards and follows manual pin order. Pin, window and remaining-quota changes reach the card without waiting for the next provider refresh.

- The AI quotas card now matches the pill for OpenRouter key balances and OpenCode Console balances with a credit limit or top-up baseline. The usage bar stays visible and is empty at zero usage.
- Short dashboard windows now scroll to the last provider’s controls even when the compositor allocates less than the requested height.

- Retry updates the dashboard error count and refreshes the selected provider's local telemetry without waiting for the next scheduled refresh.

- History graphs reveal a cached line instead of repainting every frame. Bulk settings changes skip simultaneous icon transitions and daily bars respect reduced motion.

- The preview follows the bar's automatic selection, shows every vertical entry in a scrollable strip and uses the same reset rounding. Empty quotas draw no fill, the 9Router icon keeps its numeral and the dashboard explains its pace markers.
- Closed settings windows stop polling history. Bulk section changes avoid repeated layout animations, and the plugin respects reduced motion. Checkout installation includes both shared presentation directories.

### CI

- Exercise Codex / ChatGPT, Claude, Antigravity and pi from unavailable sessions through recovery, both bar layouts, expanded cards and Dash snapshots with the native adapters.

- Exercise the settings window with pointer and keyboard events, verify every preference across a process restart, check eight rendered states and report animation timings separately from shell statement coverage.

- Exercise all eight Dux overview card sizes, option synchronization, persistence and recovery from a malformed snapshot.
- Validate signed release tags before running the full CI suite. Keep Crowdin credentials in the main-branch sync, update English-only changes and verify translation uploads.
- Expand Dependabot to the fuzz environment, refresh verified tool pins and run both fuzz harnesses in parallel. Reject incomplete shell coverage reports and guard local file paths in test utilities.


## 2.10.0 - 2026-12-14

### Providers
- New **T3 Code** card (`t3code`, aliases `t3`, `t3-code`) for [T3 Code](https://t3.codes), which drives Claude Code, Codex, OpenCode and other agents from one app. It has no quota API, so the bar pill shows today's and the week's cost and tokens, and the expanded card adds the month, input, output, cache-read and reasoning tokens, turns, sessions, a seven-day chart, top models and top projects. It reads each turn's recorded token usage from T3 Code's state database (`$T3CODE_HOME/userdata/statev2.sqlite`, default `~/.t3`) without opening it for writing; `AIOC_T3CODE_HOMES` adds more homes, such as a desktop app's next to a background service's. T3 Code records tokens, not money, so each turn is priced at its model's LiteLLM list price, or stays unknown. Because T3 Code runs the real tools, the same turns also count on the Claude, Codex and OpenCode cards; the expanded card says so. Detection offers it when the state database or the `t3code` command is present. Covered by `tests/test-local-analytics.sh`.
- New **Herdr** card (`herdr`, aliases `herdr-app`, `herdr-core`) for [Herdr](https://herdr.dev), which keeps coding agents alive in persistent terminals. Herdr records no tokens or cost, so the card counts agents instead: the bar pill shows working agents out of all agents, then how many need you (blocked on a permission, a question or a sign-in, or in error), then live terminals, and the expanded card lists every agent, most urgent first, with its program, folder, parent agent and time in that status. It reads herdr-core's own registry under `~/.local/state/herdr-core` and never runs `hc`, which would start a stopped core; a stopped core shows as **Core stopped** with no live terminals. A terminal's command line is never read. Detection offers it when the state directory or the `herdr-core`, `hc` or `herdr-app` command is present. Covered by `tests/test-herdr.sh`.
- New **Goose** card (`goose`, alias `goose-cli`) for [Goose](https://goose-docs.ai), Block's open-source agent. It has no quota API, so the bar pill shows today's and the week's cost and tokens, and the expanded card adds the month, input, output and cache-read tokens, model calls, sessions, a seven-day chart, top models and top projects. It reads the usage ledger Goose keeps for every model call (main agent, subagents and compaction) in its session database (`~/.local/share/goose/sessions/sessions.db`, or under `$GOOSE_PATH_ROOT`) without opening it for writing; subagent sessions count toward the session that started them. The cost Goose recorded is kept; a missing or zero cost is priced at the model's LiteLLM list price, and a model with no list price shows `—`. A database from before Goose 1.42 asks for an update.
- New **Factory Droid** card (`droid`, aliases `factory`, `factory-droid`) for [Factory Droid](https://factory.ai). Factory credits have no read-only API, so the card shows the tokens Droid records per session in `~/.factory/sessions`: the bar pill shows today's and the week's cost and tokens, and the expanded card adds the month, input, output, cache-read and reasoning tokens, model calls, sessions, a seven-day chart, top models and top projects. Droid keeps running totals per session, so a session counts on the day it last changed; subagents count inside their parent, bring-your-own-key models show the model they stand for, and a damaged session file is skipped. Tokens are priced at the model's LiteLLM list price, not in Factory credits, and a model with no list price shows `—`. API keys, prompts and messages are never read into the card. The dashboard link opens Factory's usage page.

## 2.9.0 - 2026-12-10

### Providers
- New **oh-my-pi** card (`omp`, alias `oh-my-pi`) for [oh-my-pi](https://omp.sh), the pi fork. Like pi it has no quota API, so the bar pill shows today's and the week's cost and tokens, and the expanded card adds the month, input, output, cache-read and reasoning tokens, usage events, sessions, a seven-day chart, top models and top projects. It reads the session transcripts under `~/.omp/agent/sessions` (or `$XDG_DATA_HOME/omp/sessions` after `omp config init-xdg`) and every named profile's sessions; subagent and advisor transcripts count toward their parent session, and side calls such as title generation and compaction (`model_usage` entries) count too. A recorded cost of zero for real tokens is priced at the model's LiteLLM list price, or stays unknown. Detection offers it when the sessions directory or the `omp` command is present. Covered by `tests/test-local-analytics.sh` (#155, #156).

### Thanks

- Thanks to [@aacebedo](https://github.com/aacebedo) for asking for oh-my-pi support (#155).

## 2.8.0 - 2026-12-09

### Providers
- New **OpenCode Console** card (`opencode-console`) for the pay-as-you-go balance of an OpenCode Console (formerly Zen) workspace. The bar pill and card header show the balance, and its bar measures it against what it was right after the last top-up (**Since top-up**), so credits left from before the top-up count, or against the credit limit of an invoiced workspace (**Credit limit**); the popout adds the auto-recharge rule, today's spend, the last 7 days and the week's top models. The balance comes from the routes the Console's Billing pages read, so it needs an owner's or admin's personal API key; a service account key shows the usage readings only. The key comes from `OPENCODE_CONSOLE_API_KEY` or a keyring entry (`AIOC_VAULT_OPENCODE_CONSOLE`). Covered by `tests/test-opencode-console.sh` (#153).

### Project
- Bump `github/codeql-action/upload-sarif` to v4.39.5 in the Scorecard workflow.
- The **Labeler** workflow runs again. Since 2026-12-02 GitHub blocks `pull_request_target` in public repositories unless an Actions event policy allows it, so every Labeler run ended in **Startup failure**. The repository Actions policy `Labeler: allow pull_request_target`, versioned in `.github/repository-rules/labeler-pull-request-target.json` and documented in `docs/repository-rules.md`, allows that event for `labeler.yml` only; every other workflow keeps GitHub's default.

### Thanks

- Thanks to [@brunofin](https://github.com/brunofin) for the OpenCode Console adapter (#153), with the Console's billing routes worked out and the baseline checked against a live workspace to the cent.

## 2.7.1 - 2026-12-03

### Fixes

- **Claude** usage-billed seats (Claude Enterprise) no longer show `Claude usage request failed with HTTP 200.` The usage endpoint answers these seats with no session or weekly window, only `extra_usage` and `spend`, and the adapter rejected that answer as a failed request. It now accepts it, and the card shows spend against the cap as its only window, **Monthly spend** (or **Weekly spend** / **Daily spend** when the active limit has that period, with its reset), instead of an error or two idle 0% windows. The **Claude Code details** panel names that window too instead of calling it a session, and the **Credits & limit resets** panel takes the cap and what was spent from `extra_usage` when `spend` leaves them out. A seat with no cap keeps the plan windows. Covered by `tests/test-cov-b-claude.sh` (#148).

### Thanks

- Thanks to [@gitblit](https://github.com/gitblit) for the report (#148), with the endpoint's answer for an Enterprise seat, the failing check and a proposed fix.

## 2.7.0 - 2026-12-03

### Added

- **Antigravity accounts**: track each Google account signed in to Antigravity as its own provider (`antigravity-<id>`), with its own card, bar pill, pin, bar window, alerts and IPC focus target, the way Claude profiles work. Settings → **Antigravity accounts** lists the accounts the adapter can read (**Find signed-in accounts** → **Track**) or adds one by email; each card reads only the session signed in to that email, says so when that account is not signed in or its session fails to refresh, and shows the plan name Google reports for it. The combined `antigravity` card keeps listing every account. Up to 16 accounts, stored as `antigravityAccounts` in the local plugin settings. Covered by `tests/test-antigravity-accounts.sh`, the QML smoke test and the widget runtime test. The new `accounts/` module ships in its own directory, so the upgrade needs no restart.

### Docs

- Antigravity plans and quotas (Individuals, Google AI Pro, Ultra, Gemini Enterprise), why Workspace and Workspace for Education accounts stay on the starter quota, the internal quota endpoints the adapter calls, and the Gemini CLI daily request limits and the 2026-06-18 move of individual and Google One accounts to Antigravity, in `docs/providers.md`.

### Fixes

- **Antigravity** shows every cloud quota pool again for accounts whose pools depend on the client identity. Google now gives each account its quota pools per User-Agent: one account receives **Gemini Models** only when asked as the `agy` CLI (`antigravity/cli/*`), another receives **Claude & OpenAI Models** only as the IDE (`antigravity/ide/*`), so switching the default identity would fix one and break the other. The adapter now asks the cloud quota summary as both identities and merges the groups; a failed second answer leaves the first one unchanged, and setting `ANTIGRAVITY_USER_AGENT` pins a single identity as before. Covered by `tests/test-antigravity-live.sh` (#144).

### Project

- Bump `ossf/scorecard-action` to v2.6.0 and `github/codeql-action/upload-sarif` to v4.39.4 for the Scorecard workflow, once past the seven-day quarantine.

### Thanks

- Thanks to [@SlobCoder](https://github.com/SlobCoder) for the report (#144), which pinned the missing Gemini pool to the User-Agent with a version-by-version matrix and a tested workaround.

## 2.6.1 - 2026-11-24

A bug-fix release for Dux Shell 2.0 and 2.1. Antigravity 2.34 and later stopped passing the CSRF token on the language server's command line, so the adapter could no longer reach the running app and silently fell back to the cloud endpoint for every account. The adapter now reads the token from the hub daemon descriptor the app writes, and the app's own quota summary is shown again. Only the Antigravity adapter changed: update through **Settings → Plugins → Check for updates**, no restart needed. Settings, profiles, pins and history carry over unchanged.

Long-form notes: [docs/releases/2.6.1.md](docs/releases/2.6.1.md).

### Fixes

- **Antigravity** 2.34 and later find the running app's local language server again. The app no longer passes `--csrf_token` on the language server's command line; it writes the token to a hub daemon descriptor under `~/.gemini/antigravity/daemon/hub_*.json`, so the adapter silently fell back to the cloud endpoint and lost pools only the app reports. The adapter now reads those descriptors (only for a daemon that is still running, sending the token only to loopback ports that process owns), keeps the command-line path for older builds, and asks each account once when the app and the `agy` CLI hub share it. Covered by `tests/test-cov-b-antigravity.sh` (#140).

### Thanks

- Thanks to [@carrotciallo](https://github.com/carrotciallo) for the report (#140), which traced the token to the hub daemon descriptor, documented its schema without exposing a value, and included a tested patch.

## 2.6.0 - 2026-11-22

A minor release for Dux Shell 2.0 and 2.1. **QwenCloud** joins as a new provider for Alibaba's international Qwen storefront. Claude local analytics now count multi-block assistant messages once and render daily bars correctly when QML exposes array-like wrappers. Antigravity cloud quota requests default to client version 2.6.0 to restore the Gemini Models pool, and the adapter/health check discover ACP token sessions. Settings, Claude profiles, pins and history carry over unchanged.

Long-form notes: [docs/releases/2.6.0.md](docs/releases/2.6.0.md).

### Providers

- New **QwenCloud** provider for Alibaba's international Qwen storefront ([home.qwencloud.com](https://home.qwencloud.com/)), a separate account from the DashScope `qwen` card. Through the official QwenCloud CLI (`qwencloud auth login`, read-only `usage:read` scope) the card shows the **Token Plan** monthly Credits bar with its reset date, this month's pay-as-you-go spend, and how many free-tier model quotas are still valid. Without a Token Plan the free tier or the PAYG spend leads the card. Alias: `qwen-cloud`. Covered by `tests/test-qwencloud.sh` (#134).

### Fixes

- Claude local analytics no longer double-count assistant messages that Claude Code writes as multiple JSONL content blocks. Each assistant `message.id` is now counted once, so week/month/day tokens, costs, model splits and project splits match the transcript again. Existing transcript caches rebuild on the next refresh (#131, #135).
- Claude dashboard daily token/cost bars and the Today tokens tile no longer render zero when QML delivers the analytics arrays as array-like QVariantList wrappers instead of JS arrays (#130, #136).
- Antigravity cloud quota requests now identify as client version 2.6.0 by default (configurable via `ANTIGRAVITY_CLIENT_VERSION`), restoring the Gemini Models quota pool that the cloud endpoint gates on newer User-Agent/X-Client-Version values (#133, #137).
- Antigravity adapter and health check now discover ACP sessions stored at `~/.gemini/antigravity-acp/acp_token.json`, including top-level refresh tokens written by Antigravity ACP clients (#132, #138).

### Documentation

- Updated `README.md`, `docs/README.pt-BR.md`, `docs/providers.md`, and `docs/configuration.md` for QwenCloud and Antigravity ACP/client version behavior.

### Thanks

- Thanks to [@gtheys](https://github.com/gtheys) for contributing QwenCloud support (#134).
- Thanks to [@SlobCoder](https://github.com/SlobCoder) for the detailed Antigravity and Claude transcript reports (#131, #132, #133).
- Thanks to [@carrotciallo](https://github.com/carrotciallo) for the Claude daily bars runtime diagnosis (#130).

## 2.5.0 - 2026-11-16

A feature release for Dux Shell 2.0 and 2.1. The **OpenRouter** card can headline money left instead of the key limit: the key's balance against its spending cap, or the account's credits as openrouter.ai shows them (#127). A new **Ori** provider tracks OpenRouter's coding agent from its local session files. Balances, spend and coding-agent telemetry with nothing to compare against now read as plain amounts in the neutral colour, without a usage bar, instead of a green `0%`. The README gains a new product video, banner, dashboard gallery and registry screenshot. Settings, Claude profiles, pins and history carry over unchanged.

Long-form notes: [docs/releases/2.5.0.md](docs/releases/2.5.0.md).

### Features

- The **OpenRouter** card can show money left instead of the key limit (#127). **Settings → OpenRouter main bar** offers **Key limit** (the default, unchanged), **Key balance** (what is left of the key's spending cap, in dollars) and **Account credits** (the balance on openrouter.ai/credits, `total_credits - total_usage` from `GET /api/v1/credits`). The bar pill and card header show the amount like other balance providers, and a negative balance reads `-$1.50`. A key without a cap has no key balance and keeps the key-limit bar. OpenRouter's reference lists `/credits` as management-key only, yet it answers an ordinary key, so the card asks with `OPENROUTER_API_KEY`; an optional `OPENROUTER_MANAGEMENT_KEY` (or the `AIOC_VAULT_OPENROUTER_MANAGEMENT` keyring entry) is used instead when set. If the route refuses, the card keeps the key-limit bar and its credits line names the fix. The settings preview shows the amount as well, and **Diagnostics and tests** gains commands that run the OpenRouter adapter with the chosen view and the Ori adapter. Covered by `tests/test-openrouter.sh` and `tests/test-widget-runtime.sh`.
- A prepaid balance with nothing to compare it with (Kimi, DeepSeek, Cline, Ollama Cloud purchased credits, Vercel AI Gateway, xAI prepaid and the new OpenRouter account credits) is no longer drawn as a quota. The pill, the card header, the history line and the Dashboard card show the amount in the neutral text colour instead of green, and the card shows no usage bar under it. Only a used-up balance turns red. A balance measured against a cap, such as OpenRouter's key balance, keeps its bar and colours.
- Spend and telemetry readings with nothing to compare against follow the same rule. OpenRouter's **Spent today** and week lines, an uncapped OpenRouter key, Anthropic and OpenAI month-to-date spend without a budget, and the pi, Ori, Hermes, OpenCode, 9Router and Cloudflare cards now show their amount in the neutral colour, with no usage bar and an empty ring, instead of a green `0%`. They also no longer pull the fleet's average load down. Adapters mark these windows `hasLimit: false`. The OpenRouter week line also drops the English words "Week" and "Month" from its value, since its translated label already names both. Covered by `tests/test-widget-runtime.sh`, `tests/test-openrouter.sh`, `tests/test-ori.sh` and `tests/test-spend-providers.sh`.

### Providers

- New **Ori** provider for OpenRouter's coding agent CLI. The card sums the cost and tokens of the sessions Ori records in `~/.ori/global/.ori/logs/sessions` into today, the last 7 days and this month, and names the latest model and the sign-in method. It reads only those session files: Ori's databases and its encrypted OAuth or API key under `~/.ori/auth` are never opened, and no request is sent. **Detect providers** finds it from the session directory or the `ori` command. Covered by `tests/test-ori.sh`.
- The **OpenRouter** logo is the current "OR" glyph from OpenRouter's brand page instead of the old routing-arrows mark; the Ori card uses it too.

### Fixes

- The OpenRouter card no longer asks `GET /api/v1/activity` with an ordinary key. That route rejects every key except a management key (HTTP 403), so the 30-day top-models line never appeared and each refresh sent a request that could only fail. With `OPENROUTER_MANAGEMENT_KEY` set, the top models come back.

### Documentation

- The README banner and `screenshot.png`, the image the Dux Shell plugin registry turns into its 960×540 preview card, are redrawn at 16:9 for the current purple brand. They show the bar pill, the dashboard with a plain OpenRouter balance and the main features, without a version tag that would go stale. The settings and About screenshots are retaken from the current release, and the README lists Ori and the OpenRouter views. The repository's social preview (`docs/assets/github-preview.png`, 1280×640) follows the same design. The README demo is a new 46-second product video (1080p60 MP4 and a 640 px GIF) that walks through the bar pill, the dashboard, plain balances, Claude credits and resets, local agent telemetry, the live settings preview and provider detection.
- The README adds a dashboard gallery (the overview, provider cards, Claude credits and resets, local agent telemetry) next to the settings and About screenshots, and a summary of what is new in 2.5 in English and Portuguese. `docs/usage.md` describes plain readings in the bar pill, the Dashboard card and the provider cards, and the OpenRouter main bar.

### Project

- Bump `github/codeql-action/upload-sarif` to v4.39.3 for the Scorecard upload, once past the seven-day quarantine.

### Thanks

- Thanks to [@Dukko](https://github.com/Dukko) for asking for the OpenRouter balance (#127).

## 2.4.1 - 2026-11-11

A bug-fix release for Dux Shell 2.0 and 2.1. On a Claude Team plan, a member's sign-in cannot read the organization's usage credits, and the plugin asked for them again on every refresh until Anthropic rate limited the usage endpoint behind the Claude card. A refusal is now remembered for a day per organization, a rate limit on the credits endpoint pauses both requests, and the card names the next try. Only the Claude adapter changed: update through **Settings → Plugins → Check for updates**, no restart needed. Settings, profiles, pins and history carry over unchanged.

Long-form notes: [docs/releases/2.4.1.md](docs/releases/2.4.1.md).

### Fixes

- Claude accounts whose sign-in cannot read the organization's usage credits (a Team plan member gets HTTP 403 from `prepaid/credits`) no longer ask for them on every refresh. Nothing was recorded for a refusal, so each widget instance and each refresh asked again, and the account was soon rate limited (HTTP 429) on the usage endpoint that feeds the Claude card. A 403 or 404 is now remembered for 24 hours per organization and shows no credits, a 429 there pauses the usage endpoint as well and the card names the next try, credits are not asked while that pause holds, and switching organization re-checks at once instead of reusing the other organization's balance. The record is replaced atomically, so a refresh killed mid-write keeps the last balance, and a record written by 2.4.0, which names no organization, is checked again once (#123).

### Thanks

- Thanks to [@guidi-injenia](https://github.com/guidi-injenia) for the report and for logging every request, which showed the refused credits call repeating while the usage request was still served from its cache.

## 2.4.0 - 2026-11-09

A feature release for Dux Shell 2.0 and 2.1. **Detect providers** finds the AI tools, sign-ins and API keys already set up on this computer and tracks them in one click, from a 🔍 button in the dashboard header or the settings. Every quota bar now shows its **pace**: an even-use tick, and a flame when the window runs out before it resets. An optional **Claude Code status line bridge** lets Claude Code hand over its own 5 hour and weekly usage, so the Claude cards stay current while you work and Anthropic's usage endpoint is asked far less often. The dashboard hero is tidier, and DeepSeek reads the right currency of a multi-currency balance. Settings, profiles, pins and history carry over unchanged; run `dms restart` once after updating.

Long-form notes: [docs/releases/2.4.0.md](docs/releases/2.4.0.md).

### Features

- **Detect providers** finds the providers already set up on this computer and tracks them in one step. A 🔍 button next to ❤ in the dashboard header (and on the empty dashboard) opens it as a sheet, and the top of the **Providers** settings group embeds the same panel. It checks every supported provider for an API-key variable, a saved sign-in, the tool's local data or a configured keyring entry, and names what it found (`DEEPSEEK_API_KEY is set`, `Signed in · ~/.codex/auth.json`); those are ticked. A provider whose command is installed but whose sign-in cannot be confirmed without asking the provider (`gcloud installed · sign-in not verified`) is offered unticked, and providers already tracked are named, not offered. **Track selected** saves the selection once and refreshes. The check runs locally, sends no request, reads no key value and never unlocks the desktop keyring. The readiness helper now reports this evidence for every ready provider. See [Detect providers](docs/usage.md#detect-providers).
- Every quota bar with a known window length and reset is paced, not only the Claude details panel: a thin tick marks where an even spend would be by now, and a flame appears next to the number only when the window, at its average rate so far, runs out before it resets. Hovering the bar shows the numbers (**Even pace: 40% by now · At this pace: used up in 51m · resets in 3h**), and the bar pill tooltip adds **used up in … at this pace** for such a window. The projection waits for 15% of the window and needs 5 points over even use, so an early burst stays quiet; balances, **Unlimited** allowances and windows without a reset are not paced. It follows **Show remaining quota**. The Claude details panel uses the same bars instead of its own forecast lines. A shell that was running before the update shows the pace after `dms restart`; until then the bars look as before. See [Pace](docs/usage.md#pace).
- An optional **Claude Code status line bridge** keeps the Claude cards current while you work and asks Anthropic's usage endpoint far less often. On Claude Pro and Max, Claude Code passes its own 5 hour and weekly usage to its status line after each response; put `providers/claude-statusline-bridge` first in the `statusLine` command, followed by the status line you already use (it keeps working unchanged). Settings → **Claude profiles** → **Claude Code status line** shows the command for this install with a copy button. A reading less than 10 minutes old replaces the endpoint's session and weekly numbers when newer, the card source reads `claude-statusline`, and the endpoint is asked every 15 minutes instead of every 2 for what the status line does not carry (the model-scoped week, extra usage, limit resets). When the endpoint is rate limited with no earlier snapshot (#96), the reading fills the card instead of an error. Only the two percentages and reset times are kept, per `CLAUDE_CONFIG_DIR`, owner-only in the plugin cache; nothing is written into `~/.claude`. See [Claude Code status line bridge](docs/configuration.md#claude-code-status-line-bridge).
- The dashboard hero is tidier: its stats sit in an even grid (two rows of three when six do not fit on one line) instead of a wrapping row that left the last tile alone, the hottest provider reads **Peak · Copilot** instead of a bare provider name, the **Last sync** tile is gone (the header line under the title already gives the time), the status pill only appears when something needs attention since the line above the name already says the provider is live, and the ambient glow behind the card is blurred instead of a hard-edged disc.

### Fixes

- DeepSeek accounts carry one `balance_infos` entry per currency (USD and CNY); the adapter read only the first, so a CNY-funded account showed `$0.00` at 100% used. The first entry that holds funds is now reported (amounts in different currencies are not compared), and `is_available` is read from the response root where the API places it, so `false` marks the balance depleted even when a total is positive.

### Project

- `TODO.md` gains a backlog of features (pace for every quota window, forecast alerts, IPC `refresh`/`status`, a quota burndown chart, an activity heatmap), provider work (a Claude Code status line bridge, Codex profiles, status page incidents), polish (first-run state, loading placeholders, screen reader names) and integrations, checked against similar quota trackers and the roadmap's non-goals.

## 2.3.0 - 2026-11-08

A feature release for Dux Shell 2.0 and 2.1. A new **Grok Bot** provider reads the weekly Grok Bot Plan pool, API keys for OpenRouter, Z.ai, GLM and OpenCode Go can stay in the desktop keyring, and the bar stops hiding a used-up weekly limit behind an idle 5 hour window or a prepaid balance behind a percentage. The settings page is reorganised into foldable groups under a live preview of the bar pill. OpenCode Go reads the endpoint's new usage envelope, the Antigravity app's local language server answers for its own account, readiness details are translated, and shell statement coverage reaches 100%. Settings, profiles, pins and history carry over unchanged.

Long-form notes: [docs/releases/2.3.0.md](docs/releases/2.3.0.md).

### Features

- The settings page is reorganised into foldable groups (General, Bar pill, Dashboard, Notifications, Providers, Claude profiles, History and data, Diagnostics), each summarising its state while folded, with a button to expand or collapse them all. A **Live preview** at the top draws the bar pill, a vertical bar and the hover tooltip with sample numbers and follows every bar setting as you change it. The provider grid gains a search field, the bar usage window list shows each provider's logo with its long explanation behind **How it works**, Claude profiles become cards with a remove button, and the provider logo color can return to the theme accent. Every setting the plugin stores is still on the page.
- The bar pill, its tooltip and the card header show a prepaid balance as its amount (`$95.50`, `¥9.34`) instead of a percentage that read 100% left for any non-empty balance. Adapters mark these windows with `isBalance`: DeepSeek, Kimi, xAI prepaid credits, Cline credits, Ollama Cloud purchased credits and Vercel AI Gateway. DeepSeek amounts now carry the currency symbol and two decimals (`¥9.34` rather than `CNY 9.34`).

### Providers

- A provider key can come from the freedesktop keyring, read at the moment of use, for a session that never exported it. `AIOC_VAULT_OPENROUTER`, `AIOC_VAULT_ZAI`, `AIOC_VAULT_GLM`, and `AIOC_VAULT_OPENCODE` name the `secret-tool lookup` attribute/value pairs for an entry, and the OpenRouter, Z.ai, GLM, and OpenCode Go adapters use that key when the environment has none. The spec is not a secret, so it can live in a display manager or user-service environment file. An exported key still wins. A background refresh never raises an unlock prompt: an entry the Secret Service reports in a locked collection is skipped, and `AIOC_VAULT_TIMEOUT` (default 3 s) bounds any other lookup. Readiness accepts a spec without asking the keyring, so the settings page cannot raise a prompt either.
- New **Grok Bot** (`grokbot`, alias `grok-bot`) provider: the weekly Grok Bot Plan pool and its reset time from the signed-in Grok Bot desktop app (`GetSandUsageStatus`), with the app's own saved reading when the request fails. The session token is decrypted in memory from Electron's basic text store and sent through a `curl --config` pipe. A session whose key lives in the desktop keyring is not read: the card serves the app's saved reading or says to start Grok Bot with `--password-store=basic`, and readiness reports it instead of **Ready**. `GROKBOT_CONFIG_DIR` and `GROKBOT_API_URL` are documented overrides.

### Fixes

- The OpenCode Go adapter accepts the endpoint's nested `usage.rolling` / `percent` / `resetsAt` envelope, so the 5-hour, weekly and monthly windows survive the API's change instead of degrading to the authenticated-only card. The older flat `rollingUsage` / `resetInSec` shape is still parsed, so an older deployment is unchanged.
- A provider whose later quota window is used up while its primary window still has room now shows that window in the bar pill and the card header, so a Codex or Claude account blocked by its weekly limit reads 100% instead of the idle 5 hour window's 0% (or 100% left in green). The new **Automatic** bar window (the default) does this; picking **Primary** keeps the primary window as before. Sorting, the hero, the fleet rollup and history still follow the primary window, and with the default `notifyWindowScope` (`displayed`) the alert follows the window the bar shows.
- While the Antigravity app runs, the account it is signed in to is read from the app's local language server, which also reports the Gemini pool the cloud endpoint can leave out. The answer is matched to its account by the email the server reports, so with several signed-in accounts each one keeps its own numbers; the server is found by its executable and contacted on loopback only, with its token kept off the command line. `ANTIGRAVITY_NO_LOCAL_RPC=1` turns it off.
- Antigravity reads a pool whose remaining fraction is omitted (protobuf drops a zero) as used up instead of hiding it, accepts the fraction nested under `remaining`, labels the Gemini 4 Argon pool and recognizes Chinese 5-hour and weekly window names.
- Antigravity keeps each account's email on systems whose `base64` rejects stray padding, such as Ubuntu 26.04 with uutils coreutils; an id_token payload that needed no padding lost its email and showed "Antigravity account".
- Antigravity account windows show the reset countdown next to a bare percentage, and keep the server's own description in used mode.
- The readiness detail in Settings (what a provider is missing, such as "Grok Bot desktop app sign-in") is translated in every language instead of always showing English.
- Settings no longer truncates option labels such as "Once per window" or "2,000 snapshots", and the Brazilian Portuguese and German texts use one term each for the bar pill and for providers instead of mixing in English.
- The Claude adapter never moves its LiteLLM pricing table into a directory that occupies the cache path, and `scripts/qmlls-setup` looks for the running shell under `XDG_RUNTIME_DIR` when it is set.

### Documentation

- The Crowdin sync workflow treats a Crowdin project already equal to the merged commit as in step instead of reporting drift, and always reads the current `crowdin.yml`.
- Crowdin holds every translated string again, including the dash card terms (`translations/`), and a **Crowdin sync** workflow uploads the bundles on every merge and fails when Crowdin has a translation the repository lacks, so the two cannot drift apart silently.
- Statement coverage of the shell adapters and scripts is 100%, and CI fails below 97% (was 95%). `docs/development-gates.md` explains how to keep a multi-line command attributable to coverage.
- The README contributor grid, in English and Portuguese, credits [@alvorithm](https://github.com/alvorithm) and [@DotRedstone](https://github.com/DotRedstone).
- The README shows a test **coverage** badge, read from `docs/badges.json`; the Statement coverage CI job fails when that number no longer matches the measurement. The README and its Portuguese copy describe the 2.3 features.

### Project

- A compiled Python file that slipped into the repository with the coverage work is removed, `__pycache__/` and `*.pyc` are ignored, and `scripts/check-metadata` rejects tracked bytecode. OpenSSF Scorecard had flagged it as a binary artifact.

### Thanks

- Thanks to [@alvorithm](https://github.com/alvorithm) for tracking down the OpenCode Go envelope change and fixing it ([#103](https://github.com/bernardopg/AiOverviewControl/pull/103)), and for reading provider keys from the desktop keyring ([#102](https://github.com/bernardopg/AiOverviewControl/pull/102)).
- Thanks to [@DotRedstone](https://github.com/DotRedstone) for the Grok Bot provider, for showing a used-up quota window and prepaid balances in the bar, and for reading Antigravity's local language server ([#101](https://github.com/bernardopg/AiOverviewControl/pull/101)).

## 2.2.4 - 2026-11-04

A bug-fix release for Dux Shell 2.0 and 2.1, the shell formerly called DankMaterialShell. The Claude card stops polling Anthropic's usage endpoint while it is rate-limited, sharing one backoff across every bar, and the bar fades numbers that are no longer fresh. The docs and settings strings use the Dux Shell names, and the documented checkout install works again. Settings, profiles, pins and history carry over unchanged; no restart is needed.
Long-form notes: [docs/releases/2.2.4.md](docs/releases/2.2.4.md).

### Fixes
- The Claude adapter backs off a rate-limited usage endpoint instead of polling it at the normal interval ([#96](https://github.com/bernardopg/AiOverviewControl/issues/96)). After HTTP 429 or a 5xx it waits one cache TTL (120 s), doubling per consecutive failure up to 30 minutes, or longer when the server sends `Retry-After` (capped at one hour), and keeps serving the last good snapshot meanwhile. The backoff is shared by every widget instance on the account (one per monitor) and by the credits request, so a bar on several screens no longer multiplies requests while the account is already limited. The card's **Updated** line says **Rate limited · next try HH:MM**; without a snapshot the error names the next attempt.
- The bar pill fades a provider's percentage once its numbers are stale (older than two refresh intervals), and its tooltip adds **stale since HH:MM:SS** and the next try, so an old snapshot no longer reads as live on the bar ([#96](https://github.com/bernardopg/AiOverviewControl/issues/96)).
- The checkout install in [docs/installation.md](docs/installation.md) now copies `lib/`. Since 2.2.3 the widget and settings import `lib/BarWindows.js`, so a plugin installed with the documented command did not load; `scripts/check-metadata` now rejects an install command that leaves out `lib/`, `providers/`, `assets/`, `i18n/` or a root `.js` module. The first-validation commands no longer run two helpers on one line.

### Documentation
- DankMaterialShell is now [Dux Shell](https://github.com/duxlabs-dev/dux-shell), and the README (English and Portuguese), the docs, the issue templates, the manifest description and the settings and About strings in all five languages say so. The bar and the dashboard card use the shell's own names (**Bar usage window**, **Dashboard** card) instead of DankBar and DankDash. The `dms` CLI, `~/.config/dms` and `requires_dms` are unchanged, and the old `usage.md` anchors still resolve.
- [Installation](docs/installation.md) covers the rename: Dux Shell 2.0 or newer is required and 2.1 is tested, packages are now `dux-shell`, and `dms migrate dux` moves an install off the legacy package repositories without touching plugins.
- The README and [Network endpoints](docs/usage.md#network-endpoints) said the plugin contacts two third-party hosts; it contacts three, each optional, including the Frankfurter exchange-rate API (`AIOC_NO_FX=1`). The security model now says the LiteLLM price table prices Claude as well as Hermes usage, and the Portuguese README gains the privacy note.
- The contributor guide lists every local gate CI runs, and its shell lint list matches CI, `AGENTS.md` and the release checklist.

### Project
- CI also syntax-checks and lints `scripts/qmlls-setup`.
- The native UI suite now runs against Dux Shell 2.1.0 (`duxlabs-dev/dux-shell` at `7627111`), the release distributions now ship as `dux-shell`. 2.1.0 changed no plugin API the widget uses, so `requires_dms` stays `>=2.0.0`; the pin was adopted on its publication day, an exception to the seven-day quarantine recorded in [docs/update-audit.md](docs/update-audit.md).
- Bump `github/codeql-action/upload-sarif` to v4.39.1 for the Scorecard upload, once past the seven-day quarantine.

### Thanks

- Thanks to [@guidi-injenia](https://github.com/guidi-injenia) for the report and for tracing it to HTTP 429 from several pollers on one account, with the per-monitor detail that pinned it down.

## 2.2.3 - 2026-11-01

A bug-fix release for DMS 2.0. The plugin loads again right after an update, without restarting the shell; this also repairs a 2.2.1 or 2.2.2 install that an in-session update left disabled. Settings, profiles, pins and history carry over unchanged.
Long-form notes: [docs/releases/2.2.3.md](docs/releases/2.2.3.md).

### Fixes
- The plugin loads again after an update without restarting the shell ([#92](https://github.com/bernardopg/AiOverviewControl/issues/92)). 2.2.1 added `BarWindows.js` to the plugin root, but a running shell keeps the file list of that directory from when it first loaded the plugin, so after an update the new file read as missing (`BarWindows.js unavailable … File name case mismatch`) and the plugin could not be enabled until `dms restart`. The module now lives in `lib/BarWindows.js`, a directory the shell has never listed, so updating from any earlier version, including a 2.2.2 install that is stuck disabled, loads the plugin as soon as DMS rescans it. A new test keeps future modules out of directories a running shell has already listed.

### Thanks

- Thanks again to [@TMS-Namespace](https://github.com/TMS-Namespace) for reporting it right after updating, with the exact error text.

## 2.2.2 - 2026-10-30

A bug-fix release for DMS 2.0. The Claude card no longer shows an old usage snapshot as live when Anthropic's usage endpoint is rate-limiting the account; it is flagged **Stale** with the time it was really fetched. Settings, profiles, pins and history carry over unchanged; the usual plugin reload is enough.
Long-form notes: [docs/releases/2.2.2.md](docs/releases/2.2.2.md).

### Fixes
- The Claude card no longer passes an old usage snapshot off as live ([#89](https://github.com/bernardopg/AiOverviewControl/issues/89)). When Anthropic's usage endpoint fails transiently (HTTP 429 is common, since it is rate-limited per account), the adapter reuses the last good snapshot; it used to stamp that copy with the current time, so the card read **Live** while its percentages trailed Claude Code's (weekly 79% against 89%). The snapshot now keeps the time it was fetched, so the card shows **Stale** with the real **Updated** time, and a window whose reset has passed since then reads 0% instead of its pre-reset value.

### Thanks

- Thanks to [@TMS-Namespace](https://github.com/TMS-Namespace) for the report and the side-by-side screenshots that pinned it down.

## 2.2.1 - 2026-10-29

A small release for DMS 2.0. The DankBar pill can show Claude's 5 hour and 7 day windows side by side, or every window of any provider, each tagged with its length (`Claude 5h 45% / 7d 80%`). Settings, profiles, pins and history carry over unchanged, and single-window choices look exactly as before. Run `dms restart` once after upgrading.
Long-form notes: [docs/releases/2.2.1.md](docs/releases/2.2.1.md).

### Features
- The DankBar pill can show several quota windows of one provider at once ([#86](https://github.com/bernardopg/AiOverviewControl/issues/86)). **DankBar usage window** adds **Primary + secondary** and **All windows**; each percentage is then tagged with its window length and coloured on its own, as in `Claude 5h 45% / 7d 80%`, and the tooltip names every window. In `barWindowOverrides` the same choice reads `claude:primary+secondary` or `claude:all`. The `top` and `auto` pill modes rank such a provider by its highest window, and with the default `notifyWindowScope` each shown window raises its own alert. Single-window choices look exactly as before. Run `dms restart` once after upgrading: the new `BarWindows.js` module does not load on a hot reload, which leaves the plugin disabled until the shell restarts.

### Thanks

- Thanks to [@guidi-injenia](https://github.com/guidi-injenia) for the request that shaped this release.

## 2.2.0 - 2026-10-26

A feature release for DMS 2.0. Four providers join the catalog (Anthropic API, OpenAI API, Ollama Cloud and Vercel AI Gateway, 43 in all), and the Gemini card shows per-model daily quota for Gemini CLI accounts on a Code Assist Standard or Enterprise project. The DankDash card no longer clips its last row. Settings, profiles, pins and history carry over unchanged; no restart is needed beyond the usual plugin reload.
Long-form notes: [docs/releases/2.2.0.md](docs/releases/2.2.0.md).

### Providers
- **Anthropic API** (`ANTHROPIC_ADMIN_KEY`) and **OpenAI API** (`OPENAI_ADMIN_KEY`): month-to-date and today's spend of a Claude Console or OpenAI Platform organization from the official Admin cost APIs. Neither API exposes a balance or budget, so `ANTHROPIC_MONTHLY_BUDGET_USD` / `OPENAI_MONTHLY_BUDGET_USD` optionally turn the month into a percentage. Subscription limits stay on the Claude and Codex cards.
- **Ollama Cloud** (`OLLAMA_API_KEY`): included monthly credits, or the session and weekly limits of a legacy plan, plus purchased credits, from the official `/api/balance`. The local Ollama card is unchanged.
- **Vercel AI Gateway** (`AI_GATEWAY_API_KEY`): AI Gateway Credits balance and total used from the official `/v1/credits`.
- **Gemini**: with a Gemini CLI sign-in, the card shows per-model daily quota from the Code Assist API the CLI uses, for accounts with a Code Assist Standard or Enterprise project (`GOOGLE_CLOUD_PROJECT` selects one). Google no longer offers Code Assist for individuals to the Gemini CLI; such an account now shows Google's reason instead of "Gemini CLI authenticated". An expired CLI token is renewed in memory and never written back. A configured API key still produces the key-check card.

### Fixes
- The DankDash card fits its provider rows into the padded content area, so the last row no longer runs into the bottom edge, and its usage bars use the theme's height, rounding and spacing like the DMS example cards.

### Documentation
- The README states "40+ providers", which only changes at the next ten, lists provider examples that match the coverage matrix, points at the 2.1 notes and links the development gates.
- `TODO.md` is grouped into the next release, partial work with its follow-up, blocked and candidate providers, CI and project health, and the roadmap adds live verification of the new spend providers and the kcov upstream report.
- `TODO.md` lists only open work again, with the date of the last upstream check for each blocked provider and the measured coverage gaps. The roadmap now plans the ClinePass usage windows, which the Cline dashboard reads from a read-only endpoint.
- Troubleshooting covers a missing or empty DankDash card and a refused limit reset, and the architecture guide describes the DankDash snapshot, the reset helper and the shared helper scripts added in 2.1. The NVIDIA notes reflect that build.nvidia.com replaced trial credits with rate limits.

### Quality
- Statement coverage counts a multi-line command as covered when kcov records its hit on the closing line, and new tests cover the missing-prerequisite results of every provider health check, the Copilot helper hand-off, a failed Antigravity token refresh (the refresh token never reaches the output) and Hermes analytics cache recovery.
- Statement coverage rises to 97% and the CI gate to 95%. The Hermes analytics and summary, limit resets, OpenCode, local analytics, quota alert, history export, 9Router and package checks now reach 100%. CI builds kcov from a pinned, checksum-verified commit that keeps line tracking after multi-line SQL, and the coverage report no longer counts lines bash never traces (empty case branches, array continuations, redirected block ends).

## 2.1.1 - 2026-10-26

A patch release for DMS 2.0. The DankDash card name and its options are now translated into every plugin language. Settings, profiles, pins and history carry over unchanged; if the card is missing from **Add widget** after upgrading from 2.0.x, run `dms restart` once.
Long-form notes: [docs/releases/2.1.1.md](docs/releases/2.1.1.md).

### Fixes
- The DankDash card name and its options (**AI quotas**, **Providers**, **Fit to size**, **Tone** and the tone choices) are now translated into Portuguese, Spanish, German and Chinese. DMS renders these `plugin.json` strings itself and reads their translations from the new `translations/` directory, which follows the DMS language. `tests/test-i18n.sh` fails when a manifest string lacks a translation in any locale.

## 2.1.0 - 2026-10-26

A feature release for DMS 2.0. Claude and Codex cards show credits, extra usage and limit resets, and can redeem a held reset after a confirmation; Codex local telemetry is priced like Claude's; a new DankDash card shows the providers closest to their limits; credentials no longer reach any process command line. Run `dms restart` once after upgrading: the manifest becomes a composite plugin.
Long-form notes: [docs/releases/2.1.0.md](docs/releases/2.1.0.md).

### Features
- **DankDash card.** The plugin is now a composite DMS plugin with an **AI quotas** overview card (1x1 up to 4x2): the provider closest to its limit as one number, or a list of providers with usage bars and reset times, pinned first. It follows **Show remaining quota**, has count and tone options, opens the dashboard on click, and reads the snapshot the bar widget writes after each refresh (`dash-snapshot.json`, owner-only) instead of querying providers again. Covered by the widget runtime test.
- **Credits & limit resets** for Claude (every profile) and Codex. The expanded card shows whether extra usage is on, the monthly spend limit and what was spent, usage credits (promotional credits with their expiry; they are used before purchased ones), Codex credits and spend control, and each limit reset the account holds with its expiry date, or "No resets right now" when there is none. A ⟳ button next to ★ counts the resets left and redeems one after a confirmation that shows the current usage and warns that resets are consumable and cannot be undone; the outcome is shown, and a refused reset uses nothing. Claude resets are redeemed the way the Claude Code CLI does (`reset_rate_limits`), Codex resets through `account/rateLimitResetCredit/consume`; both send one request per confirmation with an idempotency id and are never retried or polled (`providers/reset-provider-limits`). Covered by `tests/test-limit-resets.sh` and the widget runtime test.

### Security
- Credentials no longer appear on any process command line: every adapter passes its secret header (`Authorization`, `x-goog-api-key`, the Cursor session cookie) to `curl` through `--config` on a pipe written by a shell builtin, so other local users cannot read it with `ps` or `/proc/<pid>/cmdline`. `tests/test-secret-argv.sh` checks every API-key adapter, and the response fuzzer now fails on a credential in curl's arguments.
- Caches, usage history and alert state are created owner-only (`umask 077`), and a cache directory created by an older version is tightened to `0700` on the next refresh.

### Fixes
- A plugin hot reload (`dms ipc call plugins reload aiOverviewControl`) now shows edited dashboard, settings-window, analytics-reader and currency code without a shell restart: each widget instance loads those files under its own cache-busting URL, since the engine kept the previously compiled types.
- Claude: a truncated or corrupt `.credentials.json` no longer crashes the helper and hides the local analytics; it is reported as an authentication error. A credential field containing a line break can no longer inject extra `KEY=VALUE` lines into the helper output. Found by the new local-reader fuzzer; covered by `tests/test-cov-b-claude.sh`.
- Codex: the local telemetry panel now shows inference cost, as the Claude card does under a subscription. Each session row is priced at its model's list price from the LiteLLM table (uncached input, cached input and output at their own rates); a model with no list price stays `—`. Covered by `tests/test-local-analytics.sh`.
- Claude: after a reboot the card no longer reports "Claude OAuth credentials are invalid or expired" until Claude Code is started by hand. An expired or rejected access token is now renewed through the installed CLI (`claude auth status`, for the same profile) and the request is retried once; the plugin still never refreshes or writes the token itself, and tries the CLI at most once every five minutes per profile. Covered by `tests/test-claude-auth-renew.sh`.
- Claude: a usage response that carries only the canonical `limits[]` array (no flat `five_hour` object) is accepted and cached instead of being reported as a failed request with HTTP 200.
- pi: a malformed line in a session file no longer discards the tokens and cost recorded before it in that session.

### Project
- New local-reader fuzzer (`tests/fuzz/fuzz_local_readers.py`): arbitrary Claude transcripts and credentials, Codex and pi session logs, OpenCode SQLite rows and Grok/Cline CLI auth files, checked for crashes, unparseable output, leaked credentials and credentials on curl's command line. It runs in the **Fuzz provider responses** job and under ClusterFuzzLite.
- **Statement coverage** and **Fuzz provider responses** are now required checks on `main`.
- The shell adapters and scripts now have 80%+ statement coverage, enforced by the new **Statement coverage** CI job (`scripts/coverage`, kcov). `scripts/coverage-report` counts shell statements only, since kcov reports the bodies of embedded jq programs and heredocs as unexecuted lines. Over 40 new fixture suites cover every provider adapter's error and edge paths.
- The provider-response fuzzer also runs under [ClusterFuzzLite](https://google.github.io/clusterfuzzlite/) (`.clusterfuzzlite/`, **ClusterFuzzLite** workflow): 3 minutes on each pull request and a 20-minute weekly batch, packaged with the adapters and a checksum-verified static jq.
- Releases now require a signed tag: the Release workflow verifies `vX.Y.Z` against the maintainer key in [`.github/release-signing-keys.asc`](.github/release-signing-keys.asc) on `main` before publishing, and [SECURITY.md](.github/SECURITY.md#verifying-a-release) shows how to check it with `git verify-tag`.
- New **Fuzz provider responses** check: [atheris](https://github.com/google/atheris) feeds arbitrary HTTP statuses and bodies to every API-key adapter (2 minutes per PR, 15 minutes weekly) and fails if the JSON contract breaks or a credential appears in the output.
- `.github/CODEOWNERS` names the maintainer for every path.
- Contributions now require a [Developer Certificate of Origin](CONTRIBUTING.md#developer-certificate-of-origin) sign-off (`git commit -s`) on every commit; the new required **DCO sign-off** check rejects pull request commits without one.
- New project documents: [Code of Conduct](CODE_OF_CONDUCT.md) (Contributor Covenant 2.1), [governance, roles and continuity](GOVERNANCE.md), a twelve-month [roadmap](docs/roadmap.md), and the [security requirements and assurance case](docs/security.md). [SECURITY.md](.github/SECURITY.md) now spells out the vulnerability response process and reporter credit, and [CONTRIBUTING.md](CONTRIBUTING.md) the coding standards.
- The project holds the [OpenSSF Best Practices](https://www.bestpractices.dev/projects/15913) passing badge, now shown in both READMEs.

## 2.0.1 - 2026-10-22

A patch release for DMS 2.0. Every Claude profile now gets the full **Claude Code details** panel, and interrupted helpers stop leaving files in the plugin cache. Settings, profiles and history carry over unchanged; run `dms restart` once after upgrading so the updated `ClaudeProfiles.js` module loads.
Long-form notes: [docs/releases/2.0.1.md](docs/releases/2.0.1.md).

### Claude
- Every Claude profile gets its own **Claude Code details** panel, filled from its own `CLAUDE_CONFIG_DIR`, instead of only the default account; the default account no longer runs its helper twice per refresh, and local analytics stay visible when the OAuth usage request fails ([#60](https://github.com/bernardopg/AiOverviewControl/pull/60), thanks @ianptkcs).

### Fixes
- Interrupted helpers no longer leave files in the plugin cache: a Claude refresh killed mid-parse removes its partial transcript cache (several MB each), a quota alert ended by logout or shell restart removes its click waiter file, and leftovers from earlier versions, including the unscoped Claude caches replaced in 1.22.0, are cleaned up ([#61](https://github.com/bernardopg/AiOverviewControl/pull/61)).

### Project
- @ianptkcs joins the contributor grid.

## 2.0.0 - 2026-10-22

A major release for DMS 2.0: the plugin uses the DMS 2.0 widget library
directly, loads without deprecation warnings and declares `requires_dms:
">=2.0.0"`. DMS 1.6 users should stay on 1.22.0, the last release for DMS 1.6.
Providers, Claude profiles, settings and history carry over with no migration.
Long-form notes, including the DMS directory move: [docs/releases/2.0.0.md](docs/releases/2.0.0.md).

### DMS 2.0
- **Breaking:** requires DMS 2.0 or newer (`requires_dms` in `plugin.json`); DMS 1.6 reports the requirement instead of loading the plugin.
- Migrate every deprecated widget to its DMS 2.0 name: `DIcon`, `DToggle`, `DTextField`, `DButton`, `DActionButton`, `DRipple`, `DFilterChips` and `DDropdown` from `qs.DCommon.Widgets`, and `DTooltip` from `qs.Widgets`.
- Register the IPC target one event-loop tick after the widget is created, so a plugin reload never leaves a duplicate handler behind ([quickshell#898](https://github.com/quickshell-mirror/quickshell/issues/898)).
- Forward the popout close callback directly instead of through a `Binding`, which DMS 2.0 rejected.
- Upvote button and README links point to the Dux Labs plugin registry and directory; the button reads **Upvote on the DMS plugin registry** in all five languages.
- Installation and troubleshooting docs use the DMS 2.0 directories (`~/.config/dms`, with the old `DankMaterialShell` path kept as a symlink).

### Project
- README badges read live data: required DMS version from `plugin.json`, Security, OpenSSF Scorecard and downloads, plus provider and language counts from `docs/badges.json`, which `scripts/render-badges` derives from the code and the metadata gate keeps current (39 selectable providers).
- The contributor grid is append-only and always credits @SkippySteve, whom GitHub's API stopped listing; `tests/test-render-contributors.sh` enforces it.
- Releases attach the signed provenance bundle as `.intoto.jsonl` for offline verification (also added to 1.22.0).
- The native UI smoke builds against DMS v2.0.0 from `duxlabs-dev/dux-shell` and fails on any deprecation warning or deprecated type; `scripts/qmlls-setup` finds the DMS 2.x runtime tree.
- Bump `github/codeql-action/upload-sarif` to v4.39.0 for the Scorecard upload, once past the seven-day quarantine.

## 1.22.0 - 2026-10-22

A feature release: track several Claude subscriptions side by side, show
remaining instead of used quota, and a hardened build and release pipeline with
secret and workflow scans and signed build provenance. Upgrading needs one
`dms restart` for the new JavaScript module; existing settings keep working.
Thanks to [@mmoya](https://github.com/mmoya)
([#54](https://github.com/bernardopg/AiOverviewControl/issues/54)) and
[@trnqq-0](https://github.com/trnqq-0)
([#53](https://github.com/bernardopg/AiOverviewControl/issues/53)) for the
requests. Long-form notes and the two-account setup guide:
[docs/releases/1.22.0.md](docs/releases/1.22.0.md).

### Features
- Add named **Claude profiles** in settings ([#54](https://github.com/bernardopg/AiOverviewControl/issues/54)). Up to 16 accounts, each with its own `claude-<id>` provider ID and absolute `CLAUDE_CONFIG_DIR`, get their own card, quota windows, week-token/today-cost summary, readiness check, pin, DankBar window override, alert threshold, notifications and IPC focus target. The default `claude` provider is unchanged. Usage snapshots and transcript caches are scoped by the SHA-256 of the canonical config directory under `claude-profiles/`, so accounts never share data; the old unscoped snapshot is not trusted. Covered by `tests/test-claude-profiles.sh`.
- Add **Show remaining quota** (`showRemainingQuota`, off by default) ([#53](https://github.com/bernardopg/AiOverviewControl/issues/53)). The DankBar pill, its tooltip and the dashboard quota bars and rings show `100 − used`, labeled as remaining. Colors, alert thresholds, ranking, fleet load, history and notifications still use consumption.
- The dashboard and settings title is now **AiOverviewControl** in every language.

### Security and release
- Release archives carry signed SLSA build provenance (`gh attestation verify`), and the release is published by the runner's `gh release create --verify-tag` instead of a third-party action with write access.
- New required checks: **Secret scan** (gitleaks over the full history plus verified TruffleHog) and **Workflow security audit** (zizmor, medium and above). The optional pre-push hook runs gitleaks on outgoing commits. A weekly OpenSSF Scorecard publishes to code scanning.
- The release passes CI only `CROWDIN_API_TOKEN` instead of every secret; step outputs reach shell scripts through environment variables; no checkout persists its token.
- Dependabot and the checksum-pinned CI tools adopt new upstream releases only after a seven-day quarantine. The README contributor grid skips automation accounts.

### Maintenance
- `scripts/reload-plugin` validates manifest/locale JSON, qmldir types, JavaScript modules and conflict markers before unloading the live widget, and points to `dms restart` when a new module needs it.
- Provider retries keep the configured `AIOC_HISTORY_MAX`.
- The native UI smoke runs against DankMaterialShell v1.6.3 and installs `jq`, which the widget needs before it enables refreshes. `ClaudeProfiles.js` stays plain JavaScript so code scanning can parse it.

## 1.21.0 - 2026-10-13

A feature release: Neuralwatt joins as a provider, Cline shows live account
data, NVIDIA keys are really verified, and free tiers show the limits their
APIs expose (OpenRouter's daily `:free` allowance, an opt-in Groq probe). No
settings, credential or history migration is required. Thanks to
[@SlobCoder](https://github.com/SlobCoder) for the Neuralwatt request
([#50](https://github.com/bernardopg/AiOverviewControl/issues/50)). Long-form notes:
[docs/releases/1.21.0.md](docs/releases/1.21.0.md).

### Providers
- Add **Neuralwatt** ([#50](https://github.com/bernardopg/AiOverviewControl/issues/50)). One read-only `GET /v1/quota` call with `NEURALWATT_API_KEY` shows the subscription kWh allowance for the billing period (100% in overage, resetting at `current_period_end`), the prepaid USD balance as `remaining / total`, and the per-key spending allowance when budget control is on (100% when blocked). Prepaid-only accounts lead with the balance; a non-active subscription status is shown on the account line. Official logomark vectorized from neuralwatt.com. Covered by `tests/test-neuralwatt.sh`.
- **Cline** moves from an informational card to live account data. With `CLINE_API_KEY`, or the Cline CLI sign-in while its token is unexpired, the card reads the Cline account API: the credit balance of the personal account or the active organization (micro-USD, as the Cline CLI converts it) and the ClinePass plan with its renewal date. A **Today** line counts the day's requests and tokens from the usage log, including free-model requests (which cost no credits) and any billed credits; Cline publishes no number for the daily free-model limit, so it is a count, not a bar. An expired CLI sign-in is reported and never refreshed, because the plugin does not write into Cline's data directory. Covered by `tests/test-cline.sh`.
- **NVIDIA** keys are now really verified. The public models catalog answered 200 to any key; the adapter now asks NGC's caller-info endpoint (the one the official `ngc` CLI uses), which rejects an invalid or revoked `nvapi-` key with 401 and names the key type and owner for a valid one. The key travels in the request body, never in the command line. When the key service is unreachable the card degrades to an unverified note. Credits and rate limits remain dashboard-only. Covered by `tests/test-nvidia.sh`.
- **Groq** can show its rate limits. Groq has no usage or limits API; it reports requests per day and tokens per minute only in the headers of a served completion. Setting `GROQ_QUOTA_MODEL` turns on a probe: one 1-token completion to that model at most every 30 minutes (`GROQ_QUOTA_TTL`), cached, about 48 requests a day. Without the variable nothing changes. Covered by `tests/test-groq.sh`.
- **OpenRouter** shows the daily allowance for `:free` models (`free_model_daily_requests`, 50 or 1,000 requests a day, reset at 00:00 UTC) as the bar for keys without a spending cap. Capped keys keep the cap. Covered by `tests/test-openrouter.sh`.

## 1.20.1 - 2026-10-09

A compatibility and reliability patch for OpenCode v2, checkout installs,
provider health and desktop notifications. No settings, credential or history
migration is required. Thanks to [@ReillyBrogan](https://github.com/ReillyBrogan)
for the OpenCode report and both fixes ([#46](https://github.com/bernardopg/AiOverviewControl/issues/46), [#47](https://github.com/bernardopg/AiOverviewControl/pull/47), [#48](https://github.com/bernardopg/AiOverviewControl/pull/48)). Long-form notes:
[docs/releases/1.20.1.md](docs/releases/1.20.1.md).

### Fixes

- Support the OpenCode v2 (2026) local database alongside v1. v2 moves the `message`/`session` tables to `session_message`/`session_v2` and nests the model under `model.{id,providerID}`, which made the old query report "OpenCode local database could not be read" at the same database path. The local telemetry reader now detects the schema at runtime and reads either shape; a v1 install is unchanged, legacy-only v1 sessions remain visible after an upgrade, and sessions present in both generations are read from v2 alone rather than double-counted. Covered by `tests/test-local-analytics.sh`.
- Fix the checkout install instructions, which copied only four of the nine root QML files and omitted `scripts/`. `qmldir` resolves `HeaderAction`, `LocalAnalyticsReader`, `CurrencyFormatter`, `AiOverviewSettingsWindow` and `DashboardContent` by name, and `providers/get-local-analytics` reads `scripts/local-analytics.jq`, so a partial copy loaded but failed at runtime — the provider card stuck on "the local database could not be read" even though the database and adapter were fine. The command now copies every root `.qml` and `scripts/`, and `scripts/check-metadata` fails if the list drops one.
- Re-run the provider readiness check when the settings selection changes. `pluginService` (and with it the saved `providerSelection`) is injected after the settings component is built, so the check started in `Component.onCompleted` ran against the default set and never refreshed — the list showed `Checking…` until "Re-check health" was pressed. Covered by `tests/test-widget-runtime.sh`.
- Quota alerts fall back to `dms notify` when `notify-send` is not installed, so libnotify is now optional. The fallback keeps deduplication and cooldowns but cannot replace a popup in place, set urgency or focus the provider card on click. The Antigravity IDE session reader no longer needs `strings` from binutils. Covered by `tests/test-quota-alert.sh`.

### Maintenance and documentation

- Correct the MIT license copyright holder from the stale `zak` placeholder to `Bernardo Pinto Gomes`; the placeholder had been present since the initial project commit.
- Add [@ReillyBrogan](https://github.com/ReillyBrogan) to the README contributor grids.
- Add the [1.20.1 release guide](docs/releases/1.20.1.md) and point both READMEs at it.

## 1.20.0 - 2026-10-05

A feature release: real included usage for Cursor and a fixed OpenRouter
key-limit bar. No credential or settings migration is needed; Cursor stays
opt-in. Thanks to @SkippySteve and @gtheys for this release. Long-form notes:
[docs/releases/1.20.0.md](docs/releases/1.20.0.md).

### Providers

- **Cursor** reports the signed-in included usage instead of a placeholder card ([#39](https://github.com/bernardopg/AiOverviewControl/pull/39), thanks [@SkippySteve](https://github.com/SkippySteve)). The adapter reads the local Cursor IDE or `cursor-agent` session and calls the same `cursor.com/api/usage-summary` route the dashboard uses. The card shows Cursor Models (`autoPercentUsed`) and Other Models (`apiPercentUsed`), both resetting with the billing cycle, plus On-demand when that spend is enabled. The included `used / limit` ratio is not a bar: it can read 100% while those pools are still partly unused. Accounts still on request quotas fall back to `GET /api/usage`. Covered by `tests/test-cursor-usage.sh`.
- Fix the **OpenRouter** key-limit bar reading 100% forever once a key's lifetime spend passed a daily, weekly or monthly limit ([#40](https://github.com/bernardopg/AiOverviewControl/issues/40), [#41](https://github.com/bernardopg/AiOverviewControl/pull/41), thanks [@gtheys](https://github.com/gtheys) for the report and fix). `/api/v1/key` reports `usage` as lifetime spend, so the bar, its `$used / $limit` value and the remaining fallback now use the current window: `limit - limit_remaining`, else the `usage_*` counter matching `limit_reset`. Keys without a reset keep lifetime spend. Covered by `tests/test-openrouter.sh`.
- Cursor billing-cycle timestamps given as numbers are validated against the timestamp itself rather than the response body.

### Contributors

- Add [@SkippySteve](https://github.com/SkippySteve) to the README contributor grid.

### Documentation

- Add the [1.20.0 release guide](docs/releases/1.20.0.md) and point both READMEs at it.

## 1.19.0 - 2026-09-30

A feature release: a smaller DankBar pill, quota notifications that open the
provider's card when clicked, and real costs for Hermes. No credential or
settings migration is needed; every new setting defaults to the 1.18.0
behavior. Long-form notes: [docs/releases/1.19.0.md](docs/releases/1.19.0.md).

### DankBar pill

- Add `pillShowNames` and `pillCompact` settings under Interface ([#33](https://github.com/bernardopg/AiOverviewControl/issues/33)): hide provider names to keep only the logo and percentage, and tighten the spacing around the separator dot and inside each entry. Both only change the DankBar pill; the tooltip keeps naming providers. Localized in all five languages and covered by the widget runtime test.
- Fix the standalone settings window clipping the left edge of toggle rows on hover, so the highlight keeps its rounded corners.

### Notifications

- Clicking a quota notification (or its **Open dashboard** button) opens the popout on that provider's card. `send-quota-alert` keeps one `notify-send` waiter per alert, replaces it when the alert is updated and calls the new IPC function `dms ipc call aiOverviewControl focus <provider>`, which opens the popout without toggling an open one shut. See [usage](docs/usage.md#ipc-commands) and [troubleshooting](docs/troubleshooting.md#clicking-a-notification-does-nothing). Localized in all five languages; covered by `tests/test-quota-alert.sh` (click routing, lock release, stale-waiter kill, unsafe ids) and the native UI suite (real `qs ipc` call).

### Hermes

- Price Hermes usage per model: ledger rows with an unresolved cost (`cost_status = 'unknown'`, or zero costs in older ledgers) are priced at LiteLLM list price from a daily trimmed table (`litellm-prices.json`, same `AIOC_NO_LITELLM=1` opt-out as Claude). Included rows stay free and ledger costs are kept; a model with no price leaves the total unknown rather than partial. The card summary and analytics share the pricing, and the 7-day chart now plots cost when every day is priced and some of it is paid. Covered by `tests/test-local-analytics.sh` and `tests/test-network-opt-outs.sh`; the Hermes fixture test runs offline.

### Quality / CI

- Run the full native DMS UI suite (`tests/test-widget-runtime.sh`, including the pointer-drag pass) as a mandatory CI gate: the `qml-runtime` job checks out DankMaterialShell at a pinned tag, builds the import tree with `scripts/qmlls-setup` and starts headless sway. `AIOC_REQUIRE_NATIVE_UI=1` turns the local SKIP into a failure there.
- The metadata gate also accepts a test run as a bare line inside a multi-line `run: |` block (comments and step names still do not count), the Arch package install retries flaky mirrors, and the Hermes analytics test no longer fails on the first day of a month.
- Rewrite `AGENTS.md` with the current runtime contracts (IPC, notifications, cost semantics, caches, network opt-outs), gates and release flow, and state the no-attribution rule for commits, PRs and release notes in `CONTRIBUTING.md` and the release checklist.

### Limitations

- A notification click is routed only while the alert is on screen; clicking an expired entry in the DMS notification history does nothing.
- Hermes models without a LiteLLM entry (local Ollama tags, for example) keep their totals unknown. Prices are list prices and do not reflect negotiated or subscription rates.

## 1.18.0 - 2026-09-30

### Dashboard and interaction

- Fix pinned-provider drag handles: immediate internal drag captures the mouse instead of scrolling the dashboard; keep the drag proxy outside layout positioning. Add optional fast-pointer regression coverage that checks order and unchanged scroll position.
- Vertically center provider header handles, larger logos, percentage and actions; align the collapsed animated accent stripe with the same header axis.
- Extract dashboard hero/cards/manager into `DashboardContent.qml`, keeping focus/scrolling view-local and reducing the widget controller to about 2,450 lines. Exercise real DMS widget, bar pills, dashboard, settings persistence/reset and settings window with isolated runtime fixtures; report native-backend prerequisites explicitly when skipped.
- Fix the currency dropdown's actual values/labels interface, dynamically load the settings window body, and guard empty-provider dashboard bindings.

### Currency, quota and history

- Add configurable USD/EUR/BRL/GBP/CAD/CNY/JPY/AUD/CHF analytics cost display, locale-aware precision, daily exchange-rate caching, a network opt-out and honest USD fallback without altering balances or stored costs.
- Label Codex quota windows from actual durations, preserve zero credit balances, and record/export `credit_balance` without generating misleading percentage sparklines from credit-only history.
- Serialize usage-history writes and retention trimming atomically; tolerate malformed history lines and show snapshot/last-trim feedback in Settings.
- Verify Kimi Code quota schema with sanitized fixtures, prefer detailed limits over conflicting ratio pools, retain the official `.com` Code API, update the console link, and keep Code/Open Platform cards and billing independent.
- Localize selectable-provider descriptions and duration-based quota labels across all five languages; enforce 318-key and placeholder parity.

### Runtime, tooling and release safety

- Move 33 native provider fetchers into 31 source modules; share bounded JSON readers across five analytics providers while preserving transient-failure snapshots and testing setting changes during currency requests.

- Audit current workflow toolchain releases; migrate Crowdin CLI to checksum-verified native 5.3.0, pin the QML smoke checkout consistently, and enforce offline dependency contracts.
- Require substantive changelog entries in PRs and release sections through a dedicated `Changelog integrity` CI check; reject headings/comments/placeholders alone, duplicate version sections and version rollback. Packaging validates the archived changelog, and release publication extracts the exact version section with tag-pinned documentation links rather than relying on generated notes.
- Update the expanded-card CI contract to inspect the extracted dashboard and lint every root QML component, including the new formatter/view modules.
- Keep contributor-avatar automation read-only: report renderer diffs for normal PR delivery instead of granting a bot bypass or pushing directly to protected main.
- Document migration/privacy, runtime boundaries, complete validation and protected PR/tag delivery in the [1.18.0 release guide](./docs/releases/1.18.0.md), [currency guide](./docs/currency.md) and [repository rules](./docs/repository-rules.md).

- Discover the real running DMS instance for hot reload, and avoid cached-qmldir / Item.data collisions in the extracted reader.
- Verify Kimi Code against the live first-party `.com` quota endpoint; support independent balance/subscription cards when both keys are present.
- Localize all selectable provider descriptions in the five supported languages; gate QML lookup coverage and placeholder parity in CI.
- Add persisted drag-to-reorder for pinned cards and local snapshot/last-trim feedback in Settings.

- Localize Codex quota-window labels through `windowMinutes` instead of raw English adapter descriptions.
- Record Codex reset-credit balances alongside quota history, including zero balances; export an optional `credit_balance` CSV column without creating false percentage sparklines.
- Extract history persistence into a concurrency-safe, independently tested writer and local analytics fetches into `LocalAnalyticsReader.qml`.
- Add shared offline metadata gates, an opt-in pre-push hook, and headless Quickshell component smoke coverage in CI.

## 1.17.3 - 2026-09-29

### Claude analytics: incremental transcript cache

- **Active sessions no longer force a full rescan.** 1.17.2 reused aggregates only while no transcript changed, so with any Claude Code session running every refresh re-read the whole 31-day history (~4 s on a 270 MB `~/.claude/projects`). Transcripts are now parsed once per file (keyed by size + mtime) into `${XDG_CACHE_HOME:-~/.cache}/AiOverviewControl/claude-transcripts.tsv`; a refresh re-parses only the files that changed and aggregates the cached rows (~0.3 s with an active session). The weekly top-projects list comes from the same rows, removing the second 8-day scan. The 1.17.2 `claude-local-stats.json` cache is deleted on first run.
- A timezone or DST offset change rebuilds the cache, and a failed parse is retried on the next refresh instead of being cached as empty.

### Release and CI

- GitHub release pages now carry this changelog's section for the version. Generated notes were empty because changes land on `main` without pull requests; v1.17.0–v1.17.2 were backfilled.
- CI now runs five integration tests that existed but never ran there: `test-claude-cache`, `test-network-opt-outs`, `test-codex-usage`, `test-opencode`, and `test-local-analytics`.
- Dev-only `scripts/qmlls-setup` lets qmlls/qmllint resolve DMS `qs.*` imports in editors.

## 1.17.2 - 2026-09-29

### Registry review remediation ([dms-plugin-registry#358](https://github.com/AvengeMedia/dms-plugin-registry/issues/358))

- **Claude caches moved out of `~/.claude`.** `pricing-cache.json` and `usage-cache.json` now live under `${XDG_CACHE_HOME:-~/.cache}/AiOverviewControl/` (as `claude-pricing-cache.json` / `claude-usage-cache.json`) like every other adapter, with a one-time migration that moves and removes the legacy files. Claude Code's own `stats-cache.json` is still only read, never written.
- **Transcript analytics are content-addressed.** The 31-day and 8-day scans of `~/.claude/projects/**/*.jsonl` are gated by a fingerprint (jsonl count + newest mtime + date + pricing checksum); unchanged transcripts cost one `find -printf` instead of a full `cat | jq | awk` pipeline on every refresh. The `claude --version` probe is now cached for 24h instead of spawning the CLI per refresh.
- **Third-party calls documented and optional.** New [Network endpoints](./docs/usage.md#network-endpoints) docs cover the daily LiteLLM pricing fetch and the Copilot `dns.google` DoH fallback, with `AIOC_NO_LITELLM=1` and `AIOC_NO_DOH_FALLBACK=1` opt-outs.
- **Antigravity mechanism stated plainly.** Docs now spell out that the opt-in provider reads Google refresh tokens from local sessions (including the IDE `state.vscdb`), exchanges them with the public embedded Cloud Code OAuth client credentials, and calls Google's internal Cloud Code endpoints with the IDE User-Agent — tokens only ever travel to Google.
- **Ambient hero glow no longer animates off-screen.** The popout's `heroGlow` animation now runs only while the popout is visible.
- New integration tests: `tests/test-claude-cache.sh` (cache placement, migration, fingerprint invalidation, version TTL, LiteLLM opt-out) and `tests/test-network-opt-outs.sh` (both opt-outs plus the default-on paths).

## 1.17.1 - 2026-09-28

### Version pill follows updates

- The version pill in the popout and settings now follows `plugin.json` on disk, so an in-place update shows the new version without restarting the shell.

## 1.17.0 - 2026-09-28

### New brand header, hero, and charts

- The popout opens with a brand header: the new AiOverviewControl mascot (tinted with the theme accent), the title, the version, and an icon capsule with upvote, GitHub, refresh, settings, and close. Hovering a button names its action in the subtitle line.
- The hero shows the focused provider's logo inside its primary-window ring and merges the two stat strips into one: average load, hottest provider, active, attention, at risk, next reset, and last sync. Fleet-wide figures appear only with two or more live providers. It fades in on open, a soft glow drifts behind it, and figures pulse when they change.
- Every seven-day chart (Claude, 9Router, pi, Hermes) now uses one shared component: bars with a square base and rounded top, a common baseline, a staggered grow-in, and the day's value lifted above the bar on hover instead of covering it.
- Usage bars grow in with a gradient fill; the history sparkline draws in, adds guide lines, a hover cursor, and a gradient area.
- Card actions (pin, remove, expand) share the header's capsule style. "Open console" no longer wraps.

### Standalone settings and About windows

- The ⚙ button opens a dedicated settings window that hosts the same page as DMS Settings → Plugins, so both entry points write the same values. Its header links to upvote, the repository, the issue tracker, and a new About window with the developer and funding links.
- Provider selection is now a uniform grid with a logo, name, kind, and a health-coloured check per provider.
- Settings rows are aligned, and the scrollbar no longer overlaps the content.

### IPC commands

- `dms ipc call aiOverviewControl toggle | settings | about` open the popout, the settings window, and the About window, so the dashboard can be bound to a compositor shortcut.

### DankBar pill

- The circular gauge at the start of the pill is removed; the pill shows only the provider entries. The vertical pill now colours percentages by usage, like the horizontal one.

### Complete translations

- Labels emitted by provider adapters ("5 hour", "7 day", "Chat", "Key limit", "Prepaid credits", "Latest day …", and more) are translated everywhere they appear: hero, cards, pill tooltip, status, and notifications. Unknown text such as model names passes through.
- Time units, token/request abbreviations, and plan tiers are localized.
- Settings dropdowns show translated option names instead of raw stored values (`compact`, `primary`, `120000`).
- The Claude details section uses the same Session/Weekly vocabulary as the rest of the plugin.

### Tooling and docs

- `qmllint` must run with `QT_FORCE_STDERR_LOGGING=1`: without a terminal, Qt 6 sends its messages to journald, which hid a parse error on `: void` IPC annotations. IPC functions now return `string`, and CI lints the new QML files.
- The README is rewritten around the new UI, with a demo video, screenshots, a feature grid, and a documentation index. Detailed behaviour moves to the new `docs/usage.md`.

## 1.16.2 - 2026-09-27

### Codex adapter drops the broken daemon proxy and stops misreporting transport failures as logout

- `codex app-server proxy` is a raw byte relay to the daemon's **WebSocket** Unix socket — it does not translate the adapter's newline-delimited JSON-RPC, so polls forwarded through it silently received no replies. The daemon/proxy backend mode and the `CODEX_APP_SERVER_MODE` toggle are removed; every refresh now speaks JSON-RPC directly to a stdio `codex app-server`, with the existing 60s freshness cache and single-flight lock still keeping backend launches to one per refresh window (#25).
- A silent backend is no longer misreported as "Codex CLI is not authenticated". The adapter raises the login error only when the app-server explicitly answers `account/read` with a null account; a transport failure with no account response falls back to a recent cached snapshot or surfaces the underlying JSON-RPC error instead.

## 1.16.1 - 2026-09-21

### Antigravity `agy` sessions and complete quota windows (#30)

- Antigravity now discovers the file-backed OAuth session written by `agy` at `~/.gemini/antigravity-cli/antigravity-oauth-token` (plus its XDG-compatible path) when a desktop keyring session is unavailable. Health detection validates the saved refresh token and still requires `sqlite3` for IDE-state discovery.
- The preferred quota source is now `v1internal:retrieveUserQuotaSummary` on `daily-cloudcode-pa.googleapis.com`, the endpoint used by current Antigravity tooling. Expanded cards preserve all Gemini and Claude/OpenAI 5-hour and weekly windows; compact/history usage selects the most constrained reported window.
- Unknown window kinds and non-numeric quota buckets are omitted rather than converted into fabricated weekly or 100%-used limits. Empty or malformed summaries surface an account error, while deployments without quota-summary support fall back to the previous `fetchAvailableModels` family view.
- Live-path tests now exercise real summary groups, all four windows, endpoint fallback, malformed summaries, partial accounts, and the hermetic CLI token-file path. CI also carries a dedicated quota-summary fixture.

Contributed by [@Murat65536](https://github.com/Murat65536) ([#30](https://github.com/bernardopg/AiOverviewControl/pull/30)).

### Language `auto` follows the real desktop locale under systemd

- `auto` language detection no longer trusts `Qt.locale()` blindly. DMS runs as a systemd user service whose manager environment may still carry `LANG=C.UTF-8` (e.g. inherited from greetd), which made `Qt.locale().name` report `"C"` and silently pinned the plugin UI to English even on a fully localized desktop. Detection now resolves, in order: the DMS language setting (`SessionData.locale`), `Qt.locale()` when it names a real locale, the session environment (`LANGUAGE`/`LC_ALL`/`LC_MESSAGES`/`LANG`), and finally `/etc/locale.conf` / `~/.config/locale.conf`. `"C"`/`"POSIX"` values are treated as "no locale configured" instead of English, and locale strings are hardened against `LANGUAGE` colon lists, `.UTF-8` charsets and `@modifier` suffixes.

### Kimi Code shows each independent Coding Plan window as a percentage

- The Kimi Code card now renders each independent window the Coding Plan returns — the exact counted 5-hour burst, the optional weekly pool, and the combined monthly pool — as a percentage with its reset countdown, matching the Claude card. `limit_month_code` remains a breakdown of the combined monthly total, not a fabricated second allowance. Previously the 5-hour window emitted a raw `used / limit` `displayValue`, which made `formatUsageLine()` hide both the percentage and the reset time.
- Tertiary windows without an explicit description now fall back to the localized window label (e.g. "Monthly") instead of the generic "Tertiary" placeholder.

## 1.16.0 - 2026-09-15

### xAI (Grok) usage from grok login and the Management API (#28)

- The xAI card no longer requires `XAI_API_KEY` when Grok Build is already signed in. `grok login` credentials in `~/.grok/auth.json` (or `$GROK_HOME`) drive the CLI billing API (`GET …/billing?format=credits`) and show SuperGrok weekly or monthly usage, including the documented case where `creditUsagePercent` is omitted on a valid period (treated as 0%, not missing). An inference key still cannot read remaining credits.
- Grok OIDC access tokens expire after about six hours. When `auth.json` has a refresh token, the adapter now asks the installed Grok CLI to renew it and retries a rejected billing request once. Network and server failures remain service errors instead of being reported as expired logins.
- Prepaid API credits use the documented Management API (`GET /v1/billing/teams/{team_id}/prepaid/balance`) when `XAI_MANAGEMENT_KEY` (or `XAI_MANAGEMENT_API_KEY`) and `XAI_TEAM_ID` are set. `XAI_API_KEY` remains an auth-only fallback.
- A failed renewal is no longer retried on every poll: `XAI_REFRESH_COOLDOWN` seconds (default `300`) must pass before the card launches the Grok CLI again, so a broken session cannot spawn a process per refresh.
- Reset timestamps from the CLI proxy are normalized to whole seconds with a `Z` suffix, matching every other provider card.

Contributed by [@SkippySteve](https://github.com/SkippySteve) ([#28](https://github.com/bernardopg/AiOverviewControl/pull/28)).
### MiniMax Token Plan subscription quota (#29)

MiniMax now reports real 5-hour and weekly window usage when authenticated with a Token Plan Subscription Key (`sk-cp-…`), the same key shape the official MiniMax CLI uses for `/v1/token_plan/remains`. The dedicated env var is `MINIMAX_TOKEN_PLAN_KEY`; an existing `sk-cp-…` value in the legacy `MINIMAX_API_KEY` is still recognised, so older configs continue to report quota without any change. Pay-as-you-go `sk-api-…` keys stay on `/v1/models` (auth-only) — Token Plan keys are never used to make paid inference calls.

The mapping covers both `general` and additional buckets from `model_remains[]`, preferring `general` whenever it is readable. Availability is decided per window rather than per bucket: `status == 2` renders as 100% used, and a window with `status == 3` and no counted quota (not part of the plan) is omitted instead of fabricated as `Unlimited` or 0% — so a capped 5-hour interval no longer hides a real weekly figure. Buckets that report counts but no remaining percentage fall back to `(total - usage) / total`. Malformed, empty or numerically sparse `model_remains` arrays surface a clear provider error instead of an invented usage line.

When a Token Plan probe fails and a separate pay-as-you-go `sk-api-…` key is configured, the card degrades to the auth-only PAYG view instead of blanking the provider — the same honest-degradation ladder Z.ai, GLM and Command Code use. A `sk-cp-…` key is never replayed against `/v1/models`. The optional `MINIMAX_API_BASE` retargets both read-only endpoints at a gateway or mirror, matching `MOONSHOT_API_BASE` / `GLM_API_BASE`.

The settings row updates the requirement to `API key or Token Plan key`; the readiness helper recognises both env vars and the same key-prefix rule used by the adapter.

Contributed by [@UN-9BOT](https://github.com/UN-9BOT) ([#29](https://github.com/bernardopg/AiOverviewControl/pull/29)).

## 1.15.1 - 2026-09-08

### Codex usage polls no longer spawn overlapping app-servers (#25)

- Every `get-codex-usage` invocation used to launch a fresh `codex
  app-server` — and every such startup runs a Codex marketplace refresh whose
  leftover git temp directories accumulate on disk (issue #25). The adapter
  now single-flights launches with a lock, serves snapshots younger than 60s
  from cache without launching anything, and prefers the long-lived
  `codex app-server daemon` (via `app-server proxy`) on installs that have it,
  falling back to a direct spawn elsewhere. `CODEX_APP_SERVER_MODE=spawn`,
  `CODEX_FRESH_TTL` and `CODEX_LOCK_WAIT` tune the behavior.
- The adapter also lets the backend exit by itself on stdin close before
  escalating to SIGTERM/SIGKILL, so a marketplace refresh caught mid-clone is
  not orphaned by the poll that started it.

## 1.15.0 - 2026-09-08

### Local harness telemetry for Codex and OpenCode

- New `providers/get-local-analytics` reads usage metadata (never prompts or responses) from Codex rollout sessions and the OpenCode SQLite store, feeding the same expanded telemetry card that pi and Hermes use: 7-day token chart, top models, top projects, and per-window input/output/cache/reasoning/session breakdowns. Codex `token_count` events carry cumulative counters, so only positive deltas are summed and repeated snapshots are not double-counted; a counter reset restarts from zero rather than going negative.
- `opencode` now reports from the local database by default, so the card works for the free and third-party models used through OpenCode without an OpenCode Zen subscription. The previous Zen quota path is unchanged and still used when no local database exists or `OPENCODE_USAGE_SOURCE=api` is set; `get-provider-health` follows the same rule instead of always demanding an API key.
- Both scans are cached for 120s like the pi and Hermes adapters — a Codex scan spawns one `jq` per session file and took ~5s, far too much to repeat on every widget poll.

### Unknown costs are no longer displayed as $0

- Hermes rows with `cost_status = 'unknown'` were summed as if measured, mixing placeholder estimates (one row alone claimed ~$180k) into the displayed spend. Unknown rows now make the affected window unknown, `included` rows count as a true 0, and a window is only totalled when every row in it has a known cost. Ledgers predating `cost_status` fall back to positive values only, since a default 0 cannot establish that a request was free.
- pi sessions that report a 0 cost alongside non-zero tokens (unpriced or custom models) are treated as unknown rather than free.
- Weekday labels under the 7-day charts came from `jq`'s locale-dependent `strftime("%a")`, so two cards could disagree on the same day (`qua` next to `Wed`). The widget now derives the label from the row's ISO date, making every chart agree regardless of the locale each adapter ran under.
- `get-local-analytics` records the source path it scanned in its cache, so a snapshot is never replayed for a different `CODEX_HOME` / `OPENCODE_DATA_DIR`, and a source that has disappeared reports an error instead of stale telemetry.
- `formatCost` renders unknown as `—` and sub-cent amounts as `<$0.01` instead of `$0.00`, so "no data" and "no charge" are visually distinct. The telemetry cards carry a note stating that local costs may be estimates and that `$0` is not proof of free usage, and the 7-day chart now scales by tokens so it stays meaningful when costs are unknown.

## 1.14.0 - 2026-08-26

### OpenCode Go provider

- New **OpenCode Go** (opencode.ai) provider surfaces the live 5-hour, weekly, and monthly usage windows via OpenCode Zen's `/zen/go/v1/usage`, authenticated with `OPENCODE_API_KEY` or the CLI credential in `${XDG_DATA_HOME:-$HOME/.local/share}/opencode/auth.json`. The endpoint is young, so malformed or unavailable quota data degrades to the documented `/zen/go/v1/models` auth-only check — never a fabricated percentage. `useBalance: true` is shown as **balance fallback enabled**; the endpoint does not expose an amount, so none is claimed. `opencode` moves from the informational tier (no quota API) to a full telemetry provider, and `get-provider-health` gained a matching `opencode` case.

## 1.13.3 - 2026-08-26

### Hermetic test suites

- The Command Code, Kimi Code, and Antigravity suites drive the real `get-provider-usage` dispatcher against fixtures but did not sandbox `XDG_CACHE_HOME`, so every local run appended fixture snapshots to the real `~/.cache/AiOverviewControl/usage-history.jsonl` — a Command Code free account that never touched the service showed a constant 30% line (the fixture's 4.20/14), alongside Kimi 75.38% and Antigravity 80% fixture values. All three suites now export a sandboxed cache directory, matching the isolation `test-history-export.sh` and `test-quota-alert.sh` already had. CI runners were unaffected (clean `$HOME`); the pollution only hit local dev machines.
- Local-verification documentation (EN and pt-BR) now states the hermetic contract: fixture-backed dispatcher runs never write to the user's history store.
- Local agent-tool directories (`.commandcode/`, `.opencode/`) are ignored, matching `.codex` and `.claude`.

## 1.13.2 - 2026-08-26

### Command Code credential discovery

- Command Code now uses the API key saved by `cmd login` in the CLI-owned, protected `~/.commandcode/auth.json` when `COMMAND_CODE_API_KEY` is unavailable to DMS. An explicit DMS environment variable still takes precedence. This makes npm-installed Command Code work in graphical/systemd sessions that do not inherit shell startup files such as `~/.zshenv`.
- The readiness check recognizes both credential sources, and the provider, configuration, troubleshooting, and Brazilian Portuguese documentation explain the fallback and the correct graphical-session setup. The adapter continues to show only the monthly credit value when Command Code returns null 5-hour or weekly limits; it never fabricates a percentage.

### Documentation and history export

- Refreshed provider/operator guidance and clarified the usage-history export contract. CSV and JSONL exports now consistently reject a history file containing no readable snapshots rather than producing an empty export.

## 1.13.1 - 2026-08-25

### Command Code follow-ups

- The Settings readiness check now recognizes Command Code: `get-provider-health` gained a `commandcode|cmd|cmdcode` case, so the health chip reports **ready** with `COMMAND_CODE_API_KEY` set and **missing** with a pointed hint otherwise (previously "unknown provider"). Follow-up to [#21](https://github.com/bernardopg/AiOverviewControl/pull/21).
- `ProviderLogo.qml` fallback-icon map includes `commandcode` (terminal icon), shown if the SVG ever fails to load.
- CI provider-dispatch coverage now also asserts every selectable provider has a `get-provider-health` case, so a provider missing its readiness check fails the build instead of shipping as "unknown".

## 1.13.0 - 2026-08-25

### Command Code provider

- New **Command Code** (commandcode.ai) provider surfaces the live 5-hour and weekly usage windows plus the monthly USD credit balance via the same Provider API key used for the CLI (`COMMAND_CODE_API_KEY`). The `/alpha/billing/` endpoints are experimental, so the adapter degrades to the documented `/provider/v1/models` auth-only check on alpha failure — never a fabricated percentage. Contributed by [@Luna161](https://github.com/Luna161) ([#20](https://github.com/bernardopg/AiOverviewControl/issues/20), [#21](https://github.com/bernardopg/AiOverviewControl/pull/21)).

## 1.12.0 - 2026-08-22

### Claude provider config directory override

- The Claude adapter now honors `CLAUDE_CONFIG_DIR` when resolving where Claude Code keeps its local state, falling back to `$HOME/.claude` when the variable is unset — matching Claude Code's own resolution order. Both the adapter and the health check follow the same order, so a non-default config directory no longer reports the provider as missing. Contributed by [@goulartdev](https://github.com/goulartdev) ([#18](https://github.com/bernardopg/AiOverviewControl/pull/18)).

### Multi-window quota notifications

- Added `notifyWindowScope`. Until now `checkNotifications()` only ever evaluated the primary window, so a user watching Claude's 7 day window in the DankBar (`barWindowOverrides`, 1.11.0) still got alerts for the 5 hour one.
  - `displayed` (new default) alerts on whatever window the DankBar shows for each provider. With no override configured this is byte-for-byte the previous behaviour, so existing installs see no change until they opt in.
  - `all` alerts on every window the provider reports — Claude's 5 hour *and* 7 day, Codex's weekly, and so on.
  - `primary` pins the pre-1.12 behaviour.
- Each window keeps its own dedupe key (`provider:kind:minutes:bucket`), so two windows of the same provider alert independently instead of overwriting each other, and the disk-backed cooldown in `send-quota-alert` still applies per window. Windows that hash to the same identity — possible under `all` when a payload reports two windows with neither a duration nor a reset — are collapsed to the first, so one key can never be fought over inside a single pass.
- Sorting, the hero, the fleet rollup, history, and sparklines are untouched: they still read the primary window.

### DankBar pill tooltip

- Hovering the pill now reads, for example, `Claude · 7 day · 31% · resets in 2d`. With `barWindowOverrides` the bar percentage is not necessarily the primary window, so the number alone was ambiguous; the tooltip names the window it came from. With several providers in the pill each is listed without the reset, which would not fit on one line.
- Implemented by reading `BasePill.isMouseHovered` rather than layering another `MouseArea` over the pill, so the bar's own click, ripple, and hover highlight are untouched. The tooltip window is created lazily on first hover and positioned against the bar edge (top, bottom, left, or right). New `pillTooltip` setting, enabled by default.

### Usage history export

- New `providers/export-usage-history csv|jsonl [directory]` writes the local history store to a timestamped `0600` file and prints its path. CSV carries `timestamp_iso,timestamp_epoch,provider,percent` with the percentage rounded to two decimals; JSONL is the raw store with unparsable lines dropped. The destination defaults to the XDG download directory, then `~/Downloads`, then `$HOME`.
- Settings exposes it as **Export usage history** with CSV and JSONL buttons, reporting the written path or the script's own reason for failing (no history yet, unwritable destination).
- The store is trimmed to `historyRetention` snapshots, so this is the only way to keep long-term data.

### Settings

- **Per-provider threshold validation.** `notifyThresholds` entries that the widget silently discards are now reported while typing: malformed pairs, unknown provider IDs (aliases such as `z.ai` and `agy` are accepted, matching the runtime), duplicates, providers that are not tracked, and percentages outside 1–100. Previously the only symptom of a typo was an alert that never arrived.
- **Reset to defaults.** A two-step confirm restores every persisted key, including tracked providers, pins, thresholds, and DankBar overrides; recorded usage history is kept. A `settingsEpoch` counter forces every control to re-read its stored value, since settings widgets evaluate `loadValue()` once at construction.
- The provider-logo swatch now treats an empty stored color as "follow the theme accent", the same contract the widget already used, instead of assigning an invalid color.

### Fixes

- The Hermes "Session sources" label set `anchors.verticalCenter` while being a direct child of a `Flow`. Qt responds by disabling the whole `Flow` (`Flow will not function`), so the source badges were not being laid out. The label is now centred against the badge height instead.

### Quality

- New CI gate: a direct child of a `Flow` that sets `anchors.*` fails the QML job. `qmllint` cannot see this class of bug because the file stays syntactically valid; the check walks brace depth and only flags anchors exactly one level inside a `Flow`, so legitimate anchors on nested items still pass. Verified to catch the Hermes regression above.
- Three i18n keys with no call site (`card.provider`, `card.provider_description`, `settings.health.pending`) removed from all five locales.
- The v1.6.0 audit report is closed. Every P0/P1 finding was re-verified against the current tree — Codex `rateLimitResetCredits`, versions read from `plugin.json`, Cloudflare `String!`, Fireworks `/quotas`, AI21 auth probe, `pipefail` in `get-claude-usage`, 9Router cached tokens, `PillProgressRing` clamp, dispatch coverage as a CI hard gate, and the documentation rewrites are all in place. The report was never tracked by git, so nothing shipped with it.

### Documentation

- `configuration.md`, `architecture.md`, and both READMEs document `notifyWindowScope`, `pillTooltip`, the export script, and reset-to-defaults. The `barWindowOverrides` rows no longer claim that notifications always keep the primary window — they follow the bar's window by default as of this release.
- `troubleshooting.md` gains "A quota window never alerts" (the `displayed` vs `all` scope, and where discarded threshold entries are now reported) and "Exporting the usage history", including the export script's exit codes.

### Thanks

- Thanks to [@goulartdev](https://github.com/goulartdev) for his contribution to this release.

## 1.11.0 - 2026-08-17

### DankBar usage-window selection

- Added `barWindowOverrides` — a per-provider setting that chooses which quota window the DankBar pill displays ([#17](https://github.com/bernardopg/AiOverviewControl/issues/17)). Providers with more than one window (Claude's 5 hour and 7 day, Codex weekly) no longer force the primary window into the bar: `claude:secondary` shows the 7-day percentage instead, and `highest` follows the most-constrained window.
- The override changes only what the bar shows. Dashboard cards keep every window, and the hero, fleet rollup, sorting, history, sparklines, and notifications continue to use the primary window.
- `top` and `auto` pill modes rank and filter by the displayed number, so the most-critical provider in the bar is coherent with the percentage shown next to it.
- A chosen slot absent from the provider's payload (for example a weekly-only Codex account with no `secondary`) falls back to the primary window — an override can never blank the bar. Provider aliases (`z.ai` → `zai`, `agy` → `antigravity`, ...) normalize to the same canonical IDs used by notification thresholds.
- Settings exposes one dropdown per tracked provider under Pill mode; restoring `primary` removes the entry so the stored CSV stays minimal. Keys shipped in all five locales (`en`, `pt_BR`, `zh_CN`, `es_ES`, `de_DE`) with parity enforced by CI.

### Fixes

- The provider alias table used by notification thresholds (and now by the DankBar window override) learned `z.ai` → `zai`, matching the dispatcher's documented alias. Previously a `z.ai:90` entry in per-provider notification thresholds was silently ignored.

## 1.10.0 - 2026-08-14

### Hermes agent provider (dual-nature)

- Added `hermes` ([NousResearch/hermes-agent](https://github.com/NousResearch/hermes-agent)) as an Analytics-coverage provider — the first dual-nature entry: an agent harness that also fronts providers (Nous Portal, OpenRouter, ...). The collapsed card reads Today/Week tokens+cost straight from `~/.hermes/state.db` (indexed SQLite aggregates computed inline by `fetch_hermes_native`, milliseconds even on large state databases) and shows the active billing provider + default model from `~/.hermes/config.yaml` / `auth.json`.
- The expanded card renders a dedicated "Hermes telemetry" section fed by the new `providers/get-hermes-analytics` (TTL-cached 120s, mirrors the pi adapter): today/week/month cost+tokens, a 7-day token chart (hover shows cost), top models, top projects (repo root or cwd), session-source breakdown (CLI / Telegram / TUI / WhatsApp ...), session/message/API-call counters, and the installed Hermes version.
- Provider-side billing stays honestly linked to the [Nous Portal](https://portal.nousresearch.com) ("Open console"), since Hermes routes its own provider spend there.
- Covered across the stack: provider kind "Agent · Provider", health check (`hermes` CLI or `~/.hermes/state.db`), Settings entry + diagnostics command, fixture-database test (`tests/test-hermes-analytics.sh`, wired into CI) covering the envelope, analytics aggregation, TTL cache reuse, missing database, empty ledger, and absent `sqlite3`; an original caduceus logo mark; and docs (README EN/PT-BR, providers reference, architecture protocol section, verification evidence, troubleshooting, configuration — now 36 providers).
- All Hermes SQLite access is read-only, so the running gateway keeps its WAL database while the dashboard refreshes. `sqlite3` is required for this provider (documented alongside the existing Antigravity/9Router requirement). A locked, corrupt, or pre-ledger database surfaces as a provider error instead of a healthy-looking card full of zeros.

### Dashboard and popout polish

- Removed the hover scale effect on provider cards: the growth was clipped on the left by the scroll area's edge, so the card appeared cut. Hover feedback now relies on the background, border and gradient changes only.
- The animated accent bar on the left of each provider card now tracks the card's height animation directly, fixing the lag and misalignment seen while expanding or collapsing a provider's details, and the card content gained clearance so the title no longer hugs that bar.
- The popout header shows a version pill read from `plugin.json` at runtime (the Settings hero pill also became dynamic), so the displayed version always matches the installed manifest.

### Provider taxonomy

- Providers are now classified by kind: hosted model providers (the default), `agent` (pi — local coding-agent analytics, not a provider), `gateway` (9Router — a router that fronts other providers), and `local` (Ollama — self-hosted inference). Non-provider entries carry a kind badge on their dashboard card and in the hero, the add-provider picker shows a kind icon per row with local tooling grouped at the end of the list, and Settings chips tag agent/gateway/local entries. Dual-nature entries such as Hermes (agent manager that is also a provider) render as "Agent · Provider".

### Release tooling

- The release checklist no longer asks for a hardcoded version literal in `AiOverviewControlSettings.qml` — `plugin.json` is now the single place a release version is written, and the metadata CI check verifies the QML reads it dynamically instead.
- New CI guard: provider detail sections (Claude / 9Router / pi / Hermes telemetry) must stay nested inside the card's `visible: card.expanded` container. A misplaced brace keeps the file valid for `qmllint` but leaks the expanded statistics onto the collapsed card, so the nesting is now checked structurally.
- Every shipped locale (`pt_BR`, `zh_CN`, `es_ES`, `de_DE`) carries the new keys, keeping the enforced i18n key parity with `i18n/en.json` green.

## 1.9.1 - 2026-08-13

### Provider accuracy

- Corrected provider coverage and status text so Together is described as API-key validation rather than a balance API, NVIDIA and Kilo no longer claim conclusive authentication through public model catalogs, and Fireworks, GLM, and Z.ai accurately describe their quota-capable paths.
- Updated the Groq usage and Perplexity settings links used by the widget and provider dispatcher.

### Settings

- Fixed the diagnostic commands in Settings ("Test selected providers", "Test Codex app-server adapter", "Test pi session analytics adapter", "Check provider prerequisites", "Validate QML") hardcoding the `AiOverviewControl` display-name casing instead of the manifest id `aiOverviewControl` used by DMS plugin-store installs. Settings now resolves its own install directory the same way the widget already did (`PluginService.getPluginPath`, with a `Qt.resolvedUrl` fallback), so copied commands always match the actual on-disk path regardless of install method.

### CI and release safety

- Release tags now rerun the complete reusable CI gate before publication, must point to `main`, and produce checksum-verified ZIP and TAR archives through one tested packaging script.
- Expanded CI coverage across provider dispatch, local logos, manifest targets, shell scripts, Kimi Code, notification deduplication, Crowdin configuration, and release contents.

### Documentation

- Aligned the English and Brazilian Portuguese guides with all 35 providers, six coverage levels, current runtime dependencies, installation layout, settings, adapter contracts, and release workflow.

## 1.9.0 - 2026-08-06

### pi coding-agent local analytics provider

- Added `pi` as a new Analytics-coverage provider — local session cost/token telemetry from `~/.pi/agent/sessions/**/*.jsonl` (no quota API; pi has no rate limits). Mirrors the 9Router local-telemetry pattern: a cheap cached envelope for the collapsed card (`fetch_pi_native` in `get-provider-usage`) plus a standalone `providers/get-pi-analytics` for the expanded "pi telemetry" card (today/week/month cost+tokens, 7-day chart, top models, top projects). TTL-cached (120s) so the session-file scan runs at most once per refresh window. The official [pi.dev](https://pi.dev/) mark ships as `assets/provider-logos/pi.svg`. Contributed by [@gtheys](https://github.com/gtheys) (#10).

### Codex reliability

- The Codex adapter now completes the documented app-server initialization handshake, waits for responses instead of closing stdin after four seconds, and retries transient rate-limit transport failures once. A recent successful snapshot remains available for 15 minutes when both live attempts fail, preventing short ChatGPT usage-endpoint outages from incorrectly switching the widget to `ERR` or “Setup required.” Contributed by [@gouwazi](https://github.com/gouwazi) (#12, fixes #11).
- Follow-up: the adapter no longer leaks the `codex app-server` child process when a fetch is aborted or times out — it is now reaped on every exit path.

### Thanks

- Thanks to [@gtheys](https://github.com/gtheys) and [@gouwazi](https://github.com/gouwazi) for their contributions to this release.

## 1.8.1 - 2026-07-24

### Consistency and i18n hardening

- **Single source of truth for provider icons.** `ProviderLogo` now owns the Material fallback-icon map (keyed by canonical id), so the DankBar pill, dashboard cards, and settings chips always agree. Removes the diverging `iconForProvider()` map in the widget and the per-entry `fallbackIcon` overrides in settings (audit finding 2.16, ~20/34 providers previously mismatched).
- **Completed UI localization.** The Claude card's `5h` window label and the DankBar pill's `ERR` / `N/A` status codes now go through i18n (`card.five_hour`, `pill.error`, `pill.no_data`) and are translated in all five locales (audit 2.9, 2.11).
- **Removed dead i18n keys** `card.backend`, `status.check_settings`, `status.self_managed` from every bundle (audit 2.20). Parity preserved at 156 keys × 5 locales.

## 1.8.0 - 2026-07-24

### Kimi Code subscription tracking

- The Kimi card now tracks the **Kimi Code / Coding Plan** subscription quota, not only the Open Platform prepaid balance. These are two independent systems with non-interchangeable keys. The adapter routes automatically: a `KIMI_CODING_API_KEY`, or a `KIMI_API_KEY`/`MOONSHOT_API_KEY` carrying the `sk-kimi-` prefix, reads `GET https://api.kimi.com/coding/v1/usages` (fallback `/usage`) and maps the weekly window to `primary` and the 5-hour window to `secondary` (`source: kimi-code`); an Open Platform `sk-xxx` key keeps reading the currency balance (`source: kimi-api`). Override the coding host with `KIMI_BASE_URL`.
- `get-provider-health` now recognizes `KIMI_CODING_API_KEY` as a valid Kimi credential. Added `tests/test-kimi-code.sh` covering key routing and the weekly/5h window mapping.
- Documented the two Kimi quota surfaces, the musical-tempo subscription tiers (Adagio → Vivace), the `kimi-k2.5`/`moonshot-v1` retirement on 2026-08-31, and the `kimi-k2.7-code` / `kimi-k3` successors across `docs/providers.md`, `docs/configuration.md`, and `docs/provider-verification.md`.

### Codex documentation

- Clarified that Codex rate-limit windows are model-agnostic: the GPT-5.6 tier rename (Sol / Terra / Luna, 2026-07-09) and the 2026-04 move to token-based metering do not change the `app-server` schema the adapter reads.

## 1.7.1 - 2026-07-14

### Notification experience

- Reworked quota-alert deduplication around a stable provider/window identity. Timestamp jitter, locale changes, and threshold edits no longer re-arm alerts or flood the DankMaterialShell notification popup.
- High-usage alerts now escalate in place to a critical “quota reached” notification at 100%; reminders reuse the same DMS notification instead of stacking cards, and a critical alert is never downgraded back to a warning.
- Notification popups now use a padded monochrome rendering of each provider's bundled logo and concise localized text for the quota window, usage percentage, and reset time.
- Clarified the notification settings, re-alert behavior, and documentation in every supported locale.

### Provider logo presentation

- All provider marks in the DankBar pill, dashboard, settings, and new desktop alerts now use one configurable monochrome color while preserving the vector silhouette and transparent canvas.
- Provider-card logo surfaces now share that same color instead of individual brand accents, and Copilot uses the GitHub Copilot mark.

## 1.7.0 - 2026-07-13

### DankBar and provider identity

- Added a visual custom-provider picker that separates providers tracked by the plugin from the compact subset rendered in the DankBar pill.
- Custom pill mode is now strict and no longer falls back to every successful provider when a chosen provider has no current data.
- Provider readiness checks now queue selection changes made during an in-flight check, replacing misleading persistent “not checked” states with a transient “Checking…” state and a distinct informational status.
- Added normalized local provider logos with transparent canvases, preserved brand colors, theme-aware monochrome rendering, offline assets, and documented sources/licenses.

### Quota accuracy and connector diagnostics

- Codex window labels now come from `windowDurationMins`, not the `primary`/`secondary` field position. A weekly-only response is therefore shown as **Weekly** instead of **Session**. OpenAI's current pricing documentation still describes a shared five-hour window plus possible weekly limits, so the adapter treats the observed weekly-only payload as a valid server shape, not proof that the five-hour policy was formally removed.
- Antigravity now requires a valid `cloudaicompanionProject` before requesting quota, preventing the generic empty-project entitlement response from being reported as a false 0% reading.
- Antigravity captures transport, 401/403, 429, and schema failures per local account. Healthy accounts remain visible during a partial failure, with the affected account and reason shown as a warning; if every account fails, the most precise error is returned.
- Google refresh tokens are form-encoded from stdin and never placed in `curl` arguments. Placeholder models are ignored, known Gemini/Claude/OpenAI families are classified explicitly, and unknown real model families are labelled **Other Models**.
- Added live-path regression coverage for project discovery, HTTP/schema errors, partial accounts, secret handling, model classification, and weekly-only Codex quota responses.

## 1.6.1 - 2026-07-10

### Antigravity UX and quota accuracy

- **Concise quota families by default.** Antigravity cards now show the same actionable groups as the Models screen: **Gemini Models** and **Claude & OpenAI Models**. A family uses the tightest model's percentage and reset, so it remains safe when individual model entries differ.
- **Clean multi-account layout.** One local account uses the ordinary provider-card view. With two or more detected sessions, the expanded card creates one compact, labelled group per installation and email instead of repeating every model as a placeholder-like list.
- **Advanced model diagnostics are opt-in.** The new Settings toggle **Show individual Antigravity models** restores the raw model rows only when troubleshooting is needed. It is off by default for every user.
- **Documentation and tests.** Updated configuration, architecture, provider matrix, troubleshooting, English and Brazilian Portuguese README guidance, and the `fetchAvailableModels` fixture coverage.

## 1.6.0 - 2026-07-02

> Note: there is no **1.5.0** entry — that version was never released. Its
> content (the Antigravity provider, [#7](https://github.com/bernardopg/AiOverviewControl/pull/7)
> by [@arqueon](https://github.com/arqueon), with an auth-header interpolation
> fix and model-family alignment landed during review) shipped as part of this
> 1.6.0 release under "Earlier provider additions" and "Antigravity UX and
> quota accuracy".

### Earlier provider additions
- **Claude: model-scoped weekly limits (Claude 5 rollout).** `get-claude-usage` now parses the canonical `limits[]` array from the OAuth usage endpoint (`session`, `weekly_all`, `weekly_scoped`) and surfaces the per-model weekly window (e.g. the weekly Fable allowance) as the card's tertiary window and as a dedicated "Week · Model" bar in the Claude details panel, with fallback to the legacy flat `five_hour`/`seven_day` objects. Extra-usage credit state (`monthly_limit`, `used_credits`, currency, utilization) is exported too.
- **Copilot: plan-aware account label.** The adapter decodes `access_type_sku` (e.g. `free_educational_quota` → "Education") and `copilot_plan`, showing "login · Plan" on the card, and labels the primary window "Premium requests · AI credits" on accounts migrated to GitHub's usage-based billing (`token_based_billing`, effective 2026-06-01).
- **Z.ai: MCP pool labelled and plan tier surfaced.** The monthly window backed by `usageDetails` (shared Search/Reader/Zread pool) is now labelled "MCP" with call counts (e.g. "6 / 100"), and the account label shows the detected plan tier ("GLM Coding Lite/Pro/Max") instead of a generic "Z.ai account".
- **Antigravity: multiple accounts / IDEs, side by side.** Each install keeps its own `state.vscdb` under a distinct config dir, so two IDEs or two Google accounts are discovered independently, refreshed separately, deduped by email, and rendered as one `AccountBlock` per account in the expanded card (install label, email, per-model quota bars, pool description). The compact card mirrors the most-constrained account. Quota comes from `v1internal:retrieveUserQuotaSummary` — the exact IDE statusline endpoint (per-week + per-5-hour pools, human "Quota resets in …" strings). Refresh-token recovery handles both `antigravityUnifiedStateSync.oauthToken` and the older `jetskiStateSync.agentManagerInitState` layouts.

### Earlier fixes
- **Antigravity: session always 401 on current desktop builds.** The adapter read the wrong state DB (`~/.config/Antigravity/…`, the pre-rename path) and expected the old `antigravityAuthStatus.apiKey` key holding a raw, short-lived `ya29.*` access token — which is expired by the time a background widget reads it. It now reads the signed-in build's `~/.config/Antigravity IDE/…` (with legacy fallback), extracts the long-lived **refresh token** from the OAuth blob, and mints a fresh access token via Google's public OAuth token endpoint (Cloud Code client credentials from the IDE bundle) before querying the quota endpoint. The account label now comes from the refreshed `id_token` email. Health probe checks both state-DB paths. Secrets never touch the command line, stdout, or a temp file.

### Audit fixes
- Codex now reads reset credits from `rateLimitResetCredits.availableCount`; the helper initializes with the installed plugin version.
- Cloudflare Workers AI GraphQL now uses the valid `String!` scalar and deterministic date ordering.
- Together AI uses its documented models endpoint for read-only authentication instead of reporting an unverified credits balance.
- Fireworks exposes account quotas when `FIREWORKS_ACCOUNT_ID` is configured; AI21 validates its API key through the models endpoint.
- Claude bridge analytics and 9Router cached tokens are retained in normalized usage data.

### Historical provider notes
- **Antigravity provider added (Quota coverage).** Surfaces real per-model quota and reset windows from the Google Cloud Code Assist endpoint (`v1internal:retrieveUserQuotaSummary` on `cloudcode-pa.googleapis.com`) — the same protocol used by Antigravity IDE and the official `gemini-cli`. Quotas are grouped into current model families: Claude Opus 4.6, Claude Sonnet 4.6, Gemini 3.5 Flash, Gemini 3.1 Pro, and GPT-OSS 120B.
- **Dual credential discovery.** Authentication prefers the signed-in `agy` CLI profile via Linux Secret Service (`secret-tool`), then falls back to the IDE's `globalStorage/state.vscdb` (`antigravityAuthStatus`) for desktop builds. The OAuth bearer token is supplied to `curl` via stdin and never appears in process arguments, stdout, or logs.
- **Health probe.** `get-provider-health` now recognizes `antigravity` and reports ready/missing based on the keyring or SQLite state availability.

### Historical fixes
- **Antigravity Authorization header.** The bearer token was not interpolated into the `curl` config line (missing `%s`), so the live path always failed authentication while fixture tests passed. Token interpolation now works and the live path returns real quota data.

### Notes
- Provider count: 33 → 34.
- Antigravity additionally requires `sqlite3` on the system for the IDE-state fallback path.

## 1.4.12 - 2026-06-26

### Providers
- **Z.ai / GLM window mapping fixed.** The quota endpoint's period units are now decoded against the live Usage page: `unit=4` = 5-hour session window, `unit=6` = weekly quota, `unit=5` = monthly web/search/reader quota, and `unit=3` = total token allotment. This fixes the bug where a real 20% weekly Z.ai subscription window was labeled as daily. `ZAI_API_KEY` is also honored as a GLM fallback credential, matching the documented shared Z.ai/Zhipu key family.
- **OpenRouter / 9Router labels are explicit.** When OpenRouter falls back to local 9Router telemetry, the card now says `openrouter via 9router (local)` and labels the metric as local-routed data rather than OpenRouter quota.
- **Codex subscription credits are clearer.** A subscription account with zero add-on credit balance now shows `not available` instead of a misleading bare `0`, while real positive balances remain visible.

### Telemetry
- **History only records real quota/spend pressure.** `usage-history.jsonl` no longer stores flat `0%` snapshots for balance, analytics, local-runtime, and informational cards. This keeps sparklines meaningful and prevents non-quota providers from polluting trends.
- **Fleet average load is quota-only.** The hero rollup's average now uses only measurable quota windows in the denominator, so balance/analytics/informational providers with intentional `0%` placeholders no longer dilute the fleet average toward zero. Peak, at-risk count, and next reset still scan all live cards.

### UI / Data Quality
- **Currency formatting is stable.** OpenRouter/9Router money values now render with two decimals everywhere (`$0.00`, `$0.50`, `$2293.31`) instead of dropping trailing zeros through `jq tostring`.

### Documentation / CI
- Updated provider verification docs, architecture notes, README behavior, release notes, and the usage-history integration contract to match the new quota-only history policy.

## 1.4.11 - 2026-06-24

### Features
- **Navigable hero overview.** The hero is no longer read-only: clicking the fleet rollup's peak provider, or the focused provider's usage bars, now expands that provider's dashboard card and smoothly scrolls the popout to it. This turns the v1.4.9 cross-provider rollup into a jump table for a 33-provider dashboard — go from "which provider is hottest?" to its card in one click. `focusProvider(id)` sets the focus, clears any active list filter so the target is visible, and (after the card's expand animation settles) animates `contentY` to the card's position. The peak chip and the usage bars get a pointer cursor and a subtle hover fade to signal they are interactive. New `fleetRollup.peakId` carries the provider id.

## 1.4.10 - 2026-06-24

### Quality / CI
- **QML lint is now a hard gate.** The CI `qml` job installs Qt5 `qmllint` and runs it as a required step against all three QML files, failing the build on any malformed file. Qt5's `qmllint` is a pure syntax verifier — it does not try to resolve the DankMaterialShell `qs.*` modules, so there is no import-resolution noise to filter and the gate stays clean and deterministic (Qt6's `qmllint` would drown the run in unavoidable `qs.*`/unqualified warnings). Previously the job skipped silently when `qmllint` was absent.
- **New `CONTRIBUTING.md`** documenting the dev loop and the gotchas that have cost real debugging time: the `modelData` requirement for custom `Repeater` delegates (which broke the v1.4.5 hero bars), the `pragma Singleton` i18n freeze across hot-reloads, the contained-rounded-indicator pattern, the local `qmllint` import-noise filter, and the full CI gate checklist.

### UI
- **Guided empty/error state in the hero.** When no provider resolves, the hero's window-bar slot used to go blank. It now shows a contextual hint that adapts to the situation: a syncing message while loading, an "all providers need attention" prompt (with a credentials/CLI hint) when every provider errored, and a "no usage data yet" prompt otherwise — so the hero never reads as a broken panel. New `hero.*` i18n keys across all five bundles.

## 1.4.9 - 2026-06-24

### Features
- **Cross-provider fleet overview**: the hero now shows an aggregate rollup whenever two or more providers resolve, complementing the single focused-provider view. It surfaces the fleet's average primary-window load (with a progress ring), the hottest provider and its load, how many providers sit at or above 80%, and the soonest reset across all live providers. Percent load is the only unit comparable across heterogeneous providers, so the rollup summarizes quota pressure rather than fabricating a cross-provider monetary total. The `fleetNextResetLabel` countdown re-evaluates on the same stale-tick cadence as the rest of the hero. New i18n keys `rollup.*` added across all five bundles.

### UI
- **Refined popout scrollbar**: the vertical scrollbar is now a slim (6px), fully-rounded handle that brightens on hover/drag and fades out when idle, with a subtle hover track. The reserved gutter shrank from the default chunky bar to ~12px, so the provider cards no longer get pushed left into an asymmetric inset and their left accent indicators line up with the hero.

### Fixes
- **i18n hot-reload staleness**: the `AiOverviewControlI18n` singleton caches each locale bundle and survives plugin reloads, so keys added during a running shell session previously fell back to English until a full restart. Added `refresh()` (clears the bundle cache and re-reads the JSON) invoked from the widget's `Component.onCompleted`, guarded with a `typeof` check for sessions whose singleton predates the function. Fresh installs were never affected — the bundles are read at process start. Translations themselves (`card.resets_in`, `rollup.*`) were already correct in all five bundles.

## 1.4.8 - 2026-06-24

### UI
- `MetricTile` left accent bar is now a contained, fully-rounded indicator (vertically centered, inset from the edges) instead of a sharp full-height stripe — matching the v1.4.5 provider-card treatment and eliminating the rounded-clip corner bleed.

### i18n
- Dropped the orphan `card.engine` key from all five bundles (unused since the v1.4.5 hero rework replaced the Engine label).
- Added the missing `card.resets_in` key (referenced by the widget but absent from every bundle, so it had been falling back to the English string) across `en`, `pt_BR`, `es_ES`, `de_DE`, `zh_CN`. Key parity preserved (131 keys each).

### Internal
- Removed dead `barText` and `providerEngineLabel` properties from the widget — both were left unreferenced after the v1.4.5 hero rework (ring → per-window bars, Engine → Resets).
- Provider dispatch-coverage CI check no longer emits spurious warnings: the case parser now accepts dotted aliases (e.g. `z.ai`, which previously broke the regex and made `zai` look unrouted), distinguishes canonical providers from documented aliases, and ignores the dedicated non-stub adapters (claude/copilot/codex). Coverage now reports clean: 0 missing dispatch, 0 missing stub.

## 1.4.7 - 2026-06-24

### Providers
- **GitHub Copilot — quota field fixes**: the API now returns `unlimited: true` with `remaining: 0, entitlement: 0` for Chat and Completions when there is no cap. The old display function was rendering "0 / 0 remaining" for those windows. Chat and Completions are now suppressed when `unlimited == true` and `entitlement == 0` — they carry no signal and only cluttered the UI.
- **`resetsAt` now populated**: the adapter was reading `$q.reset_date` from per-snapshot fields, but that field does not exist. The actual reset date is `quota_reset_date_utc` at the top level of the response. All three windows now use it.
- **Overage count surfaced**: `premium_interactions.overage_count > 0` is appended to the display value as `(+N overage)`.
- **`has_quota: false` handling**: when the API signals the quota is exhausted via `has_quota: false`, `usedPercent` is forced to 100.
- **`unlimited` guard on `used_percent`**: unlimited windows always return `usedPercent: 0` regardless of the `percent_remaining` value.

## 1.4.6 - 2026-06-24

### Providers
- **Z.ai / GLM — real quota tracking**: both `zai` and `glm` adapters now call `GET /api/monitor/usage/quota/limit` instead of the auth-only `/models` endpoint. The response exposes `data.limits[]` — each limit carries `type` (`TIME_LIMIT` / `TOKENS_LIMIT`), `percentage` (0–100), `nextResetTime` (epoch ms), `remaining`, `unit`, and `number`. Limits are sorted by urgency (highest % among timed windows first) and mapped to primary / secondary / tertiary. `data.level` (e.g. `lite`) is surfaced as the credits field. Falls back to auth-only `/models` check when the quota endpoint is unavailable.
- Coverage level for `zai` and `glm` promoted from **Auth** → **Quota** in the provider matrix.

### Fixes
- `providerSubtitle` in the QML widget showed "reinicia" (without a reset time) when a provider returned `resetsAt: null`. `formatTimeUntil(null)` returns `""`, not `"—"`, so the `!== "—"` guard passed; the reset label was then rendered with an empty time. Fixed by checking `reset && reset !== "—"` so providers with no reset window correctly show "sem janela de reset".

## 1.4.5 - 2026-06-19

### Fixes
- Popout scrollbar no longer overlaps the content: the bar is now anchored full-height to the right edge with a reserved gutter, so cards never render underneath it (was a floating bar with a negative margin sitting on top of the content).

### UI
- Provider cards calmed: inactive cards now recede (lower accent overlay, border, and side indicator) so the hovered/focused/expanded card stands out — usage hierarchy reads by state instead of every card competing at once.
- The left accent stripe was replaced with a contained, rounded active indicator that grows when the card is expanded — no more sharp corners bleeding past the card's rounded edges.
- Account / Login / Credits moved from large metric boxes to compact inline pills (`InfoPill`), reclaiming vertical space and reducing visual clutter; Credits hides when unavailable.
- Hero overview reworked: removed the decorative background blobs, the title now names the focused provider (no longer duplicating the popout header), and the single decorative usage ring was replaced with per-window usage bars (label · value · reset, colored by usage level) — surfacing windows like Premium requests / Chat / Completions at a glance. Window labels now prefer the provider's `resetDescription`.

## 1.4.4 - 2026-06-18

### Features
- New **xAI (Grok)** provider (`xai`): validates `XAI_API_KEY` via the documented `GET /v1/api-key` endpoint (zero token consumption), surfacing the key name and blocked/disabled state. xAI signals invalid keys as HTTP 400 (`invalid-argument`), which is now handled. Falls back to `/v1/models`. Aliases: `xai`, `grok`.
- **Kilo** upgraded from informational to telemetry: validates `KILO_API_KEY` against the Kilo Gateway `GET /api/gateway/models` (best-effort — the endpoint is documented as no-auth, so only a `401` reliably rejects a key).
- **GLM** upgraded to live key validation: `GLM_API_KEY`/`ZHIPU_API_KEY` is now probed against `open.bigmodel.cn/api/paas/v4/models` (was a configured-status note).
- **MiniMax** upgraded to live key validation: `MINIMAX_API_KEY` is now probed against `api.minimax.io/v1/models` (was a configured-status note).
- **Kimi** host-probing comments updated for the platform rebrand (`platform.moonshot.ai` → `platform.kimi.ai` global, `platform.moonshot.cn` → `platform.kimi.com` China; API hosts unchanged).
- `providers/get-provider-health` now recognizes `xai` (`XAI_API_KEY`) and `kilo` (`KILO_API_KEY`).

### Fixes
- **Z.ai (`zai`) registered in the UI**: the provider was added in 1.4.3 (backend adapter, wrapper, dispatcher) but was never listed in the QML provider selectors, name/icon/accent/console-URL maps, so it was invisible to users. Now selectable in Settings and the dashboard, with its own icon, accent, and `z.ai/manage-apikey/billing` console link.
- Stale dashboard URLs refreshed: `kimi`/`moonshot` → `platform.kimi.ai/console` (rebrand), `minimax` → balance page, `kilo` → `app.kilo.ai/credits`, `kiro` → `app.kiro.dev/settings/account`.

### Documentation
- `docs/providers.md` rewritten: HTML coverage matrix with checkmarks (read-only key check, quota/balance API, subscription plan, PAYG, env var, dashboard, docs source) for all 33 providers, plus detailed per-provider reference sections for the 11 focus providers (Gemini, Cloudflare, Mistral, GLM/Z.ai, NVIDIA, MiniMax, Kimi, Qwen, xAI, Kilo, Kiro) covering base URL, auth, key-check endpoint, quota API, plans, billing/flagship pricing, dashboard, and 2025–2026 changelog highlights.
- `docs/provider-verification.md` reviewed 2026-06-18: added xAI, MiniMax, Kilo, Cloudflare GraphQL analytics surfaces; split quota-vs-auth surfaces; refreshed Kimi/Z.ai/Zhipu entries.
- `README.md` coverage model expanded and provider count badge bumped to 33.

## 1.4.3 - 2026-06-18

### Features
- New **Z.ai** provider (`zai`): validates API key via the OpenAI-compatible `GET /models` endpoint (no token consumption). Supports both subscription (GLM Coding Plan) and pay-as-you-go billing modes. Set `ZAI_API_KEY` to enable; falls back to `GLM_API_KEY` / `ZHIPU_API_KEY`. Billing visible at z.ai/manage-apikey/billing.

## 1.4.2 - 2026-06-12

### Fixes
- Vertical bar pill no longer overflows: entries show only the percentage, colored by provider accent, while the usage-severity color moves to the new progress-ring pill icon (#4, thanks @arqueon).
- `providers/get-codex-usage` now reports the real plugin version in the app-server `clientInfo` payload (was stuck at 1.4.0).

### UI
- Bar pill icon replaced with a live progress ring reflecting the hero provider's usage; pinned providers now take priority as the hero provider (#4, thanks @arqueon).
- The duplicated pill ring canvas was extracted into a shared `PillProgressRing` component.

### Documentation
- README redesigned: project banner, animated demo (GIF + MP4), refreshed dashboard/expanded-card/telemetry screenshots, DankBar pill capture, feature grid, screenshot gallery, and collapsible validation section (`docs/assets/`).
- `docs/README.pt-BR.md` rewritten as a full mirror of the English README (was stuck describing 1.3).
- `screenshot.png` updated to the current 1.4.1 dashboard (previous capture showed a pre-1.4 layout).

## 1.4.1 - 2026-06-11

### Fixes
- Quota alerts no longer fire repeatedly: notification state is persisted on disk (flock-guarded), so duplicate widget instances (multi-monitor bars), plugin reloads, and shell restarts cannot re-send the same alert inside its quota window (`providers/send-quota-alert`).
- Fixed `ReferenceError: cardMouse is not defined` — the provider card hover state referenced a MouseArea that had lost its id.

### Features
- Richer quota notifications: provider-aware title ("quota exhausted" at 100%), body with window label, remaining quota (`displayValue`) and reset countdown, `critical` urgency at 100%, and daemon-side replacement (`notify-send -r` + synchronous hint) so repeats update the existing bubble instead of stacking.
- New "Re-alert interval" setting (`notifyCooldownMinutes`): 0 alerts once per quota window (default); 60/360/1440 re-alert after that many minutes while usage stays above the threshold.
- 9Router telemetry section on the dashboard card: calendar-aligned 7-day cost chart with per-day hover (cost + requests), today/week/month totals, week token in/out, top models by 7-day cost, and routed-provider breakdown (`providers/get-9router-analytics`, reads `~/.9router/db/data.sqlite` with `usage.json` fallback).

### Localization
- Crowdin project synced with the repository: Spanish (`es-ES`) and German (`de`) added as target languages (previously only `pt-BR` and `zh-CN`), source `en.json` re-uploaded, and all four local translation bundles pushed.

## 1.4.0 - 2026-06-11

### Features
- Sparkline history points now carry timestamps; hovering shows percent and time per snapshot.
- Burn-rate forecast extended to the Claude 7-day window (warns only when on track to exhaust before reset).
- Per-model cost split: weekly model bars show tokens and estimated cost per family (`WEEK_MODEL_COSTS`).
- Keyboard navigation on provider cards: Tab focus with ring, Enter/Space expand, Delete remove, P pin, R retry; accessible names/descriptions.

### Quality
- CI integration test for the usage-history pipeline: empty-cache contract, sort/group aggregation, and dispatcher snapshot append.

### Providers
- Cloudflare: documented Workers AI GraphQL analytics (`aiInferenceAdaptiveGroups`) showing 7-day and latest-day requests/neurons when `CLOUDFLARE_ACCOUNT_ID` is set, with graceful fallback to the token-verified note card.
- OpenRouter: top-models breakdown (30 days, `/api/v1/activity`) in the tertiary window, falling back to monthly spend when unavailable.

### Settings & i18n
- Configurable usage-history retention (500/2000/10000 snapshots) passed to the dispatcher via `AIOC_HISTORY_MAX`.
- Per-provider notification threshold overrides (`claude:90,codex:75`).
- Pin/unpin providers directly from the settings provider rows.
- New Spanish (es_ES) and German (de_DE) locales with full key parity; CI and release workflows now validate all four non-English locales.
- Release checklist added at `docs/release-checklist.md`.

## 1.3.0 - 2026-06-11

### Architecture
- Removed the external aggregation executable and its settings, detection, dispatcher arguments, documentation, and diagnostics.
- Added a native Codex adapter using the official `codex app-server` protocol and `account/rateLimits/read`.
- Preserved Copilot quota collection through the authenticated GitHub session without an external aggregator.
- Added provider prerequisite health checks and a truthful coverage model: quota, local analytics, authentication, or informational.

### Providers
- Replaced undocumented Cloudflare, Cohere, Fireworks, MiniMax, GLM, and AI21 quota claims with documented authentication checks or explicit informational states.
- Added Ollama `/api/ps` running-model status alongside `/api/tags`.
- Added upstream verification policy and source links in `docs/provider-verification.md`.

### UI and settings
- Added compact and comfortable dashboard density modes.
- Added provider filtering when more than eight cards are visible.
- Rebuilt settings around provider health, telemetry coverage, informational coverage, and plugin-managed diagnostics.
- Removed obsolete source mode and external-binary path controls.
- Redesigned the popout hero: animated circular progress gauge, status eyebrow with live pulse, badge row, and a stat band (active/attention/engine/last sync) replacing the metric tiles.
- Added status filter chips (All/Live/Issues) with counts above the provider list; the name filter now appears from six providers.
- Provider cards gained an animated expand/collapse, a usage ring around the provider icon, and a rotating chevron.
- Added an indeterminate loading bar at the top of the popout while fetching.
- Redesigned settings: gradient hero with icon tile, version pill, health summary chips, and a re-check health action; section headers with icons and dividers; provider chips animate on hover; selected providers show colored health status pills; diagnostics commands render in monospace.
- Provider cards sort by usage (highest first) with failed providers at the end.
- Claude daily bars show per-day tokens and cost on hover, with animated bar heights.
- Added expand-all/collapse-all toggle next to the provider list header.
- Bar pill entries gained a usage-colored status dot and percent, replacing flat text.
- Diagnostics commands gained a one-click copy button (wl-copy) with confirmation feedback.

### Features
- Desktop notifications when a provider crosses a configurable usage threshold (75/85/95%), de-duplicated per reset window.
- Claude 5h burn-rate forecast: warns "At this pace: 100% in Xm" when the window will be exhausted before reset.
- Claude projected month cost tile based on average daily spend; turns red when projecting 1.5× current spend.
- Usage history: the dispatcher records snapshots to `~/.cache/AiOverviewControl/usage-history.jsonl`; expanded cards render a sparkline via the new `get-usage-history` helper.
- Trend arrows on cards (up/down vs the previous snapshot).
- Pin providers (star) to keep them at the top of the list, persisted in settings.
- "Open console" button on expanded cards deep-links to each provider's usage page.
- Per-provider retry badge on failed cards re-fetches only that provider.
- New "top" pill mode shows only the most critical provider in the bar.
- Top Claude projects of the week (by real session `cwd`) with token bars, toggleable via the restored `showClaudeProjects` setting.

### Quality
- Updated CI for the new dispatcher contract, health schema, and a regression check preventing the removed dependency from returning.
- Rebuilt English, Brazilian Portuguese, and Simplified Chinese locale bundles with key parity.

### Fixes
- Claude analytics now bucket session timestamps by local day instead of UTC, fixing shifted daily bars and undercounted today cost/tokens in non-UTC timezones.
- Claude pricing now matches single-number model versions (e.g. `claude-fable-5`), which previously priced whole families at $0; pricing cache is invalidated via a schema marker.
- Claude quota falls back to the last good snapshot on transient API failures (429, 5xx, network) instead of erroring the card; auth failures still surface.
- Claude card shows 5h/7d reset countdowns and an "Extra usage on" badge.
- Provider health checks now recognize dispatcher aliases (`moonshot`, `zhipu`, `nim`, `vertex`, `ark`, `modelark`, `dashscope`, `alibaba`).
- Gemini API key moved from the URL query string to the `x-goog-api-key` header so it no longer leaks via process listings.
- DeepSeek balance fields are stringified defensively so numeric API responses cannot break JSON output.
- `MOONSHOT_API_BASE` override is now exclusive: no silent fallback to the China host when an explicit base is set.
- Messages without a timestamp are excluded from Claude weekly aggregation instead of being miscounted.
- Removed the unused USD→EUR exchange-rate fetch and dead `costCurrency`/`showClaudeProjects` settings references.

## 1.2.4 - 2026-05-26

### Dashboard — UX
- Added stale-data indicator per provider card: a warning badge appears when the last refresh is older than 2× the configured refresh interval.
- Added `updatedAt` timestamp footer on each expanded provider card, with a warning tint when data is stale.
- Stale state is detected via a lightweight 10 s tick timer (`staleClock`) so cards update reactively without polling every frame.
- Stale indicator also surfaces in the popout header detail line ("Stale since {time} · {source}").

### Claude Analytics
- Split the "Today" metric tile into two separate tiles: **Today tokens** and **Today cost**, so both figures are visible at a glance without truncation.
- Claude card grid now uses a 4-column layout at ≥ 760 px and a 2-column layout at 520–759 px (was: 1 or 3).

### Providers — New
- **Together AI** (`together`): `GET https://api.together.xyz/v1/credits` with `TOGETHER_API_KEY` — shows credit balance.
- **Groq** (`groq`): key validation via models endpoint; note-card directing to console.groq.com/usage (no public quota API).
- **Cohere** (`cohere`): `GET https://api.cohere.ai/v1/users/me` with `COHERE_API_KEY` — surfaces `trial_credits` balance.
- **Replicate** (`replicate`): `GET https://api.replicate.com/v1/account` with `REPLICATE_API_TOKEN` — confirms auth and surfaces username.
- **Fireworks AI** (`fireworks`): `GET https://api.fireworks.ai/v1/account/billing` with `FIREWORKS_API_KEY` — shows credit balance.
- **AI21** (`ai21`): `GET https://api.ai21.com/studio/v1/usage` with `AI21_API_KEY` — shows monthly tokens used/quota window.
- Added all 6 providers to `availableProviderOptions`, `providerName()`, `iconForProvider()`, `providerAccent()`, and `allProviders` in Settings.
- Added 6 new stub scripts (`get-together-usage`, `get-groq-usage`, `get-cohere-usage`, `get-replicate-usage`, `get-fireworks-usage`, `get-ai21-usage`).

### Quality
- Expanded `shellcheck` CI step to cover all `providers/get-*` scripts (previously only the 3 main helpers were checked).

## 1.2.3 - 2026-05-22

### Dashboard — UX
- Multi-provider pill: DankBar indicator now shows up to 3 provider accents when multiple providers are near their limit.
- UI layout fixes: resolved card overflow and misaligned progress bars in narrow popout widths.
- Pill settings: added pill display options (single/multi accent, label visibility) to the Settings panel.

### Providers — New
- **Warp** (`warp`): provider note-card.
- **Qwen / DashScope** (`qwen`): key validation via DashScope compatible-mode models endpoint; note-card (no public balance API).
- **Vertex AI** (`vertexai`): `gcloud auth print-access-token` check; note-card (no programmatic quota endpoint).
- Added all 3 providers to `availableProviderOptions`, `providerName()`, `iconForProvider()`, `providerAccent()`, and `allProviders` in Settings.

## 1.2.2 - 2026-05-20

### UI/UX
- Translated all user-visible widget strings to Portuguese (status titles, subtitles, metric labels, error messages, button labels, empty states).
- Day-of-week labels in Claude daily bars now use Portuguese abbreviations (Seg/Ter/Qua/Qui/Sex/Sáb/Dom).
- Provider count chip now pluralizes correctly ("1 exibido" vs "2 exibidos").
- "Refresh" button relabeled "Atualizar"; "CLI" button (detect binary) relabeled "Detectar" for clarity.
- "Provider control" section renamed "Gerenciar provedores"; "Add provider" button → "Adicionar".
- Metric tiles renamed: Active→Ativos, Attention→Atenção, Engine→Motor, Account→Conta, Credits→Créditos.
- Claude Code details section: Week→Semana, 5h window label unchanged, Today→Hoje, Month→Mês, "Models this week"→"Modelos esta semana".
- `pendingProviderId` default now binds to first entry of `availableProviderOptions` instead of hardcoded `"gemini"`.
- `removeProvider` fallback when list empties now uses first `availableProviderOptions` entry instead of hardcoded `"9router"`.
- Fixed dynamic path resolution in widget (`getPluginPath(pluginId)` with lowercase fallback) so scripts resolve correctly on case-sensitive filesystems regardless of install path.
- Redesigned Settings panel: interactive provider chips, live env-var reference table, collapsible sections, diagnostic commands, auth reference, source mode hints, and DankToggle for error visibility.

### Providers
- Fixed 9Router displaying as "OpenRouter" in the dashboard (`providerName()` mapping corrected to `"9router": "9Router"`).
- Gave 9Router a distinct icon (`"share"`) and accent color to visually separate it from OpenRouter.
- Added `fetch_openrouter_native` → 9Router local DB as silent fallback when `OPENROUTER_API_KEY` is unset.
- Added 12 new provider adapters in `get-provider-usage`:
  - **DeepSeek** — balance endpoint (`api.deepseek.com/user/balance`), CNY fields.
  - **Kimi (Moonshot)** — balance endpoint (`api.moonshot.cn/v1/users/me/balance`), CNY fields.
  - **MiniMax** — token-plan endpoint (`www.minimax.io/v1/token_plan/remains`).
  - **GLM / Zhipu AI** — quota endpoint (`bigmodel.cn/api/monitor/usage/quota/limit`); `GLM_API_BASE` override.
  - **Mistral** — key validation via models endpoint; note-card (no quota API).
  - **Ollama** — local `/api/tags` model list; `OLLAMA_HOST` override.
  - **NVIDIA NIM** — key validation via models endpoint; note-card (no quota API).
  - **Cloudflare AI** — neurons usage endpoint; requires `CLOUDFLARE_ACCOUNT_ID`.
  - **Vertex AI** — `gcloud` auth check; note-card (no quota API).
  - **BytePlus ModelArk** — key validation via models endpoint; note-card (no quota API).
  - **Qwen / DashScope / Alibaba** — key validation via models endpoint; note-card (no quota API).
- Added 12 new provider entries to `availableProviderOptions` in the QML widget.
- Added `providerName`, `iconForProvider`, and `providerAccent` mappings for all new providers.
- Rewrote `docs/providers.md` with full 25-provider matrix, auth methods, env vars, and test commands.
- Rewrote `docs/architecture.md` to document all fetch functions and updated data flow diagram.
- Rewrote `docs/configuration.md` with env var reference table and per-provider source recommendations.
- Rewrote `docs/troubleshooting.md` with per-provider debugging sections for all new providers.
- Rewrote `TODO.md` with organized categories and current state reflecting v1.2.x.

## 1.2.1 - 2026-05-08

- Added `9router`/OpenRouter-compatible provider handling in the dashboard and provider helper.
- Improved provider refresh behavior when provider selection changes.
- Polished provider cards, metric tiles, overview styling, hover states, and displayed provider counts.
- Fixed Claude daily totals to use the current weekday instead of a hard-coded weekday index.
- Fixed the plugin author metadata.
- Added external-helper timeout handling and safer shell interpolation in usage helpers.
- CI: restored `actions/checkout@v6.0.2` and `softprops/action-gh-release@v3.0.0` (versões corretas, não existentes antes de 2026).
- Release: corrigido `zip -r "$ZIP" -@` → `zip "$ZIP" -@` (flags `-r` e `-@` são mutuamente exclusivos).
- Release: substituídas duas etapas separadas `shogo82148/actions-upload-release-asset` pelo parâmetro `files:` nativo do `softprops/action-gh-release@v3.0.0`.
- Release: `release_name:` corrigido para `name:` (parâmetro correto da action).
- Release: adicionado `generate_release_notes: true` para notas automáticas a partir do histórico de commits.
- CI/Release: adicionados blocos `permissions` mínimos (`contents: read` e `contents: write`).

## 1.2.0 - 2026-04-30

- Added a local `get-provider-usage` backend so AiOverviewControl no longer depends on another DMS plugin for provider aggregation.
- Made the provider aggregator optional instead of a hard plugin requirement.
- Added native/fallback provider handling for Claude, Copilot, Gemini, and OpenRouter with structured per-provider errors.
- Improved dashboard responsiveness with adaptive cards, grids, provider controls, and long-text handling.
- Made **Show Provider Errors** actually filter provider cards when disabled.
- Updated settings copy to describe local helpers, fallback source mode, and optional fallback binary behavior.
- Reworked the user documentation in Portuguese with a shorter README and focused guides under `docs/`.
- Added practical installation, configuration, provider, troubleshooting, and architecture references.
- Clarified that the plugin is self-contained in `AiOverviewControl`.

## 1.1.3 - 2026-04-29

- Fixed Copilot on Linux by using the authenticated GitHub session directly.
- Added `get-copilot-usage`, which uses the authenticated GitHub session to read real Copilot subscription quota data.
- Mapped Copilot Premium, Chat, and Completions windows into the same provider-card data model used by the other providers.
- Updated provider-card labels so named quota windows such as Premium and Chat are shown consistently.

## 1.1.2 - 2026-04-29

- Normalized provider display logic so cards use the same current window, weekly window, account, login, credits, source, and error helpers.
- Fixed inconsistent current-vs-weekly percentage rendering in collapsed provider cards.
- Simplified aggregator error output so unsupported providers show the real provider error instead of raw JSON.
- Added a dashboard provider manager with an **Add provider** button.
- Added per-card remove controls and a custom provider list field in settings.

## 1.1.1 - 2026-04-29

- Increased dashboard scale from a compact utility panel to a larger floating control surface.
- Enlarged provider cards, icons, metric tiles, progress bars, and dashboard summary typography.
- Added collapsed-card progress previews so each provider card has useful status at rest.
- Tightened runtime guards for providers that return errors without usage data.
- Removed AiOverviewControl QML warnings caused by rendering account metrics for unsupported providers.

## 1.1.0 - 2026-04-29

- Reworked the popout into a larger provider dashboard.
- Added foldable provider cards with provider-specific accents.
- Integrated Claude Code usage analytics into AiOverviewControl.
- Added daily activity, model mix, token consumption, and Claude subscription limit details.
- Disabled the separate `claudeCodeUsage` widget locally.
- Added project documentation, changelog, and TODO tracking.

## 1.0.0 - 2026-04-29

- Created AiOverviewControl as a renamed and expanded AI usage widget.
- Added configurable provider sets and source modes.
- Added Linux-friendly `cli` default.
- Added partial provider failure handling.
