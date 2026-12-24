# Troubleshooting

The `PLUGIN=` path below matches a manual checkout or release-archive install
(see [installation](./installation.md)), which uses the `AiOverviewControl`
display-name casing. A Dux Shell plugin-store install instead uses the manifest id
and lands at `~/.config/dms/plugins/aiOverviewControl`
(lowercase leading `a`) — Linux paths are case-sensitive, so adjust the
`PLUGIN=` line below to match whichever directory `ls
~/.config/dms/plugins` actually shows. The commands shown in the
plugin's own Settings panel always use the correct path for your install
automatically.

## No cards appear

```bash
PLUGIN=~/.config/dms/plugins/AiOverviewControl
$PLUGIN/providers/get-provider-health "codex,claude,copilot" | jq .
$PLUGIN/providers/get-provider-usage "codex,claude,copilot" $PLUGIN/providers/get-copilot-usage | jq .
```

If terminal output is valid, run `qmllint` and restart Dux Shell.

## The plugin cannot be enabled after an update

If **Settings → Plugins** shows the plugin switched off with an error such as:

```text
Script file:///…/plugins/aiOverviewControl/BarWindows.js unavailable
file:///…/plugins/aiOverviewControl/BarWindows.js: File name case mismatch
```

the running shell still holds the plugin directory as it looked before the
update. The QML engine caches each directory's file list the first time it
loads a plugin and keeps it until the shell exits, so a file that an update adds
to that directory reads as missing (Qt reports it as a case mismatch). 2.2.1 and
2.2.2 added `BarWindows.js` to the plugin root, so updating to them without a
restart left the plugin unable to load ([#92](https://github.com/bernardopg/AiOverviewControl/issues/92)).

2.2.3 moved the module into `lib/`, which a running shell has never listed, so
it loads straight after the update:

- Update through **Settings → Plugins → Check for updates**. Dux Shell rescans the
  plugin after the update and loads it.
- After a manual `git pull`, ask Dux Shell to rescan it:
  `dms ipc call plugin-scan rescan aiOverviewControl`. Toggling the plugin on
  is not enough while the failed load is still cached, because Dux Shell retries the
  same component URL.
- `dms restart` always clears the cache.

### A new option is missing from the settings window

Up to 2.11.1, the window opened from the dashboard's gear button could keep the
settings page of the version the shell started with. **Settings → Plugins →
AiOverviewControl** shows the updated page. Run `dms restart` to refresh the
window too.

## Codex

```bash
codex --version
codex login
$PLUGIN/providers/get-codex-usage | jq .
```

The adapter requires a Codex CLI version with `app-server` and `account/rateLimits/read`. It uses the direct stdio `codex app-server` protocol: `codex app-server proxy` forwards bytes to a WebSocket socket and cannot accept the adapter's newline-delimited JSON-RPC. It retries a transient rate-limit transport failure once and may reuse a successful snapshot for up to 15 minutes; the original `updatedAt` timestamp is preserved so the card can become visibly stale. Explicit authentication failures never use this cache. Persistent app-server failures surface the underlying JSON-RPC message when one is available. A silent daemon proxy is not evidence of missing Codex authentication.

The app-server may temporarily return only a `10080`-minute weekly window in `rateLimits.primary` with `secondary: null`. The plugin labels that window **Weekly** from its duration. OpenAI's current pricing documentation still describes a shared five-hour window plus possible weekly limits, so a missing five-hour row should be treated as a server/account response change or incident, not automatically as a formally announced quota-policy change.

## Claude

Claude Code's OAuth access token lasts about eight hours, and the CLI renews it whenever it starts. After a reboot nothing has started it yet, so the plugin asks the installed CLI to renew an expired or rejected token with `claude auth status` (for the same `CLAUDE_CONFIG_DIR`) and retries once. The plugin never refreshes or writes the token itself, and it tries the CLI at most once every five minutes per profile.

If the local analytics are present but the 5-hour window still shows an authentication error, the refresh token itself was rejected. Renew the Claude subscription session:

```bash
claude auth login --claudeai
```

The plugin only reuses a successful quota response for two minutes. Expired credentials and older cache files are reported as errors instead of being displayed as `0%` usage.

```bash
claude auth status
./providers/get-claude-usage
```

Claude analytics require readable JSONL files under `~/.claude/projects` (or `$CLAUDE_CONFIG_DIR/projects` when `CLAUDE_CONFIG_DIR` is set). Quota windows are best-effort and may be absent when Claude Code changes its private OAuth behavior.

If the Claude card shows **Stale** and an older **Updated** time than the last refresh, the usage endpoint is failing transiently, most often with HTTP 429 (it is rate-limited per account and shares that limit with Claude Code itself). The card keeps the last good snapshot with the time it was fetched, so its percentages can trail the numbers Claude Code shows until a request succeeds again; a window whose reset passed in the meantime reads 0%. Check the endpoint directly with `./providers/get-claude-usage | grep -E '^(SEVEN_DAY_UTIL|USAGE_UPDATED_AT)='`: a `USAGE_UPDATED_AT` epoch well behind `date +%s` confirms it.

After a 429 or 5xx the adapter stops asking until a backoff ends (120 s, doubling per consecutive failure up to 30 minutes, or the server's `Retry-After` when longer), and the card's **Updated** line shows **Rate limited · next try HH:MM**. A manual refresh honours that backoff too, since asking again only extends the limit. The limit is per account and shared with Claude Code and with any other tool polling the same endpoint (another quota widget, a status line script): if the backoff keeps returning, raise **Refresh interval** and stop the other pollers. `./providers/get-claude-usage | grep -E '^USAGE_RETRY_(AT|REASON)='` shows the current backoff, and `claude-usage-backoff.json` under `~/.cache/AiOverviewControl/claude-profiles/<hash>/` holds it; deleting that file ends it early.

Usage credits come from a separate organization endpoint that shares the same rate limit. A Team plan member, or a plan without usage credits, gets HTTP 403 there; the card then shows no credits and the adapter does not ask again for 24 hours (`claude-prepaid-cache.json` in the same folder records the answer; deleting it re-checks at the next refresh). A 429 on that endpoint starts the same backoff as the usage endpoint.

## Copilot

```bash
gh auth status
gh api user --jq .login
./providers/get-copilot-usage | jq .
```

The adapter uses the GitHub-authenticated Copilot quota snapshot. If the regional `api.github.com` route fails before returning HTTP, it retries through another GitHub edge with normal TLS hostname verification. The last valid response may be reused for up to one hour and is labeled `github-copilot-cache`.

## Environment variable is present in a terminal but missing in settings

The same applies to **Detect providers**, which reads the shell's environment: a provider whose key only a terminal exports is not offered.

Dux Shell may have been started before the variable was exported. A shell-only export — including one in `~/.zshenv` — is not inherited by an existing systemd-managed graphical session. Import it from a terminal where it is already set, restart Dux Shell, and run the health helper again:

```bash
systemctl --user import-environment COMMAND_CODE_API_KEY
systemctl --user restart dms.service
```

For OpenRouter, Z.ai, GLM and OpenCode Go the key can stay in the desktop keyring instead: set the provider's `AIOC_VAULT_*` lookup spec (not the key) in the user-service environment and the adapter reads the key at the moment of use. See [Keys from the keyring](configuration.md#keys-from-the-keyring). A card that reports `found no unlocked keyring entry` means the entry does not exist under those attributes or sits in a locked collection; `secret-tool lookup <the same words>` in a terminal shows which.

For Command Code specifically, `cmd login` is usually preferable: the plugin reads the CLI's protected `~/.commandcode/auth.json` credential when `COMMAND_CODE_API_KEY` is absent from Dux Shell. The helper reports credential source names only, never secret values.

## Grok Bot says its session key is in the desktop keyring

Grok Bot is an Electron app, and on a desktop with a Secret Service (GNOME Keyring, KWallet) Electron encrypts the session with a key kept in that keyring (safeStorage `v11`). The adapter reads only the basic text store (`v10`), so the card shows the app's last saved reading, or this message when there is none, and readiness reports it instead of **Ready**. Start Grok Bot once with Chromium's `--password-store=basic` flag (add it to the command the launcher runs, such as the `Exec` line of the app's `.desktop` file) and sign in again; the app then keeps its session in the basic store.

Without a Grok Bot install the card reports **No Grok Bot sign-in**; `GROKBOT_CONFIG_DIR` points the adapter at a non-default app data directory.

## xAI / Grok shows "XAI_API_KEY is not set"

You do not need an inference API key to see SuperGrok / Grok Build usage. Sign in with `grok login` so `~/.grok/auth.json` exists; the card reads that file (or `$GROK_HOME/auth.json`) the same way the CLI does. Graphical Dux Shell sessions do not inherit shell exports, so `export XAI_API_KEY=…` in a terminal will not reach the widget until you import it into the user systemd environment — `grok login` avoids that.

An `XAI_API_KEY` from [console.x.ai](https://console.x.ai/team/default/api-keys) only proves the key works. It cannot return remaining credits. Prepaid API balance needs a **Management** key (Settings → Management Keys), not an inference key:

```bash
export XAI_MANAGEMENT_KEY="xai-mgmt-..."
export XAI_TEAM_ID="your-team-uuid"
```

The Management ledger settles behind the console, so a balance read mid-cycle can lag what console.x.ai shows.

The team ID is in the console URL and in the Grok CLI login (`team_id` in `auth.json`). Grok OIDC access tokens currently expire after about six hours. If `auth.json` has a refresh token, the card runs the installed `grok models` command to renew the session silently, then retries billing once. It checks `PATH`, `$GROK_HOME/bin/grok`, `~/.grok/bin/grok`, and `~/.local/bin/grok`. If automatic renewal fails, run `grok login` again. A failed renewal is not retried on every poll: the card waits `XAI_REFRESH_COOLDOWN` seconds (default `300`) before launching the CLI again, so a broken session does not spawn a Grok process every refresh.

A temporary billing timeout or server failure does not trigger token renewal. The card reports that failure separately so an xAI outage is not mistaken for a bad login.

## Provider shows zero percent

Zero can mean one of three things:

- the provider reports a real unused quota;
- the provider exposes balance/status but no total from which a percentage can be calculated;
- the card is informational because no public quota API exists.

Read the card's source and display value rather than assuming every provider has a percentage quota.

## Antigravity quota or account layout

The normal Antigravity view shows separate 5-hour and weekly windows for **Gemini Models** and **Claude & OpenAI Models**. The compact percentage is the most constrained real window; expand the card to see all windows, or each account email and install when multiple sessions are present. Deployments that do not support quota-summary automatically fall back to the older family view built from available models.

Percentages come from Google's cloud endpoint. While the Antigravity app is open, its own language server is asked too. The app keeps its answer cached and can lag behind real use, so it only adds pools the cloud endpoint leaves out, or stands in for an account the cloud cannot answer for; that account then shows **Antigravity app (local language server)** as its sign-in method. The server is found through the hub daemon descriptors Antigravity 2.34+ writes to `~/.gemini/antigravity/daemon/hub_*.json` (HTTPS, or plain HTTP on builds that offer nothing else, such as 2.42; older builds: by its executable, `…/resources/bin/language_server`, and the `--csrf_token` on its command line), contacted only on loopback ports that process itself listens on, and its answer is used only for the account whose email it reports, so another signed-in account keeps its own cloud numbers. An account that only the app can answer for, because its stored sign-in cannot be found or refreshed, is listed too while the app is open. Set `ANTIGRAVITY_NO_LOCAL_RPC=1` in the shell's environment to skip it.

If one pool is missing from the card although the app shows it (only **Claude & OpenAI Models**, or only **Gemini Models**), check that `ANTIGRAVITY_USER_AGENT` is not set in the shell's environment. Google gives each account its pools per client identity, and the adapter only merges the IDE and `agy` CLI answers while that variable is unset.

If the result looks inconsistent with the Antigravity Models screen, refresh the plugin and check the raw response without exposing credentials:

```bash
PLUGIN=~/.config/dms/plugins/AiOverviewControl
$PLUGIN/providers/get-provider-usage antigravity | jq .
```

For a temporary model-by-model diagnosis of the available-models fallback, enable **Show individual Antigravity models** in the plugin settings, then expand the Antigravity card. Turn it off again to return to the concise view. A **Partial** badge means at least one account succeeded and another failed; the expanded warning identifies the account, request stage, and cause. If every account fails, the card reports the actual OAuth, HTTP, rate-limit, or schema error. **Google did not accept the Antigravity sign-in for any known OAuth client** means Antigravity changed its sign-in again: keep the app open to read the quota from it, and report the Antigravity version. **cloudaicompanionProject is missing** means Google named no project for the account, so no quota was read: open Antigravity, finish its setup and refresh. **Pools at 0% with a reset that moves on each refresh** on a used account was a fault of version 2.11.3 with the unified sign-in: update the plugin. If the helper reports no session at all, run `agy login`, open the affected Antigravity installation and sign in, or ensure `sqlite3` is installed for IDE-state discovery.

## OpenRouter account balance

With **OpenRouter main bar** set to **Account credits**, the card asks `GET /api/v1/credits` and shows the balance from openrouter.ai/credits.

- **Credits line reads "Account balance needs a management key (OPENROUTER_MANAGEMENT_KEY)"** — OpenRouter refused the route for the inference key (HTTP 403). Create a management key at openrouter.ai/settings/management-keys and export it as `OPENROUTER_MANAGEMENT_KEY`, or store it in the keyring and set `AIOC_VAULT_OPENROUTER_MANAGEMENT`. The management key is used only for this route and the per-model rollup; the card still needs `OPENROUTER_API_KEY` for the key check.
- **Credits line reads "Account balance unavailable (HTTP …)"** — the route answered with that status or with a body that is not the documented JSON. The main bar falls back to the key limit until the next refresh succeeds.
- **The balance differs from openrouter.ai by a few cents** — the website rounds the same `total_credits - total_usage`; generations still being billed land a few seconds later.
- **The third window never lists top models** — the 30-day per-model rollup (`/api/v1/activity`) is management-key only. Without `OPENROUTER_MANAGEMENT_KEY` the window shows week and month spend instead.

## Ori telemetry

The Ori card sums `~/.ori/global/.ori/logs/sessions/*/metadata.json`, which `ori` writes for every session it runs.

- **Card reports "No Ori sessions recorded yet"** — `ori` is installed but has not finished a session. Run one (`ori -p "…"` or `ori`) and refresh.
- **A session's whole cost lands on one day** — Ori records cumulative usage per session, so a session resumed on a later day counts entirely on the day it last ran.
- **Cost shows `—`** — a session in that window recorded no cost, so the total stays unknown instead of undercounting.
- **The OpenRouter card does not use Ori's sign-in** — Ori keeps its OAuth or API key encrypted under `~/.ori/auth`, and the plugin never reads it. Give the OpenRouter card its own `OPENROUTER_API_KEY` or keyring entry.

## Hermes telemetry

Hermes reads `$HERMES_HOME/state.db` (default `~/.hermes/state.db`) read-only, so the gateway can keep running while the card refreshes.

- **Card reports "state database not found"** — Hermes has not created its state database yet, or it lives elsewhere. Start Hermes once (`hermes`), or export `HERMES_HOME` for a custom install (native Windows installs live under `%LOCALAPPDATA%\hermes`).
- **Card reports "sqlite3 is required"** — install the `sqlite3` command-line binary; the adapter uses it instead of linking a SQLite library.
- **Cost shows `—` or the chart plots tokens** — a model has no LiteLLM price (a local Ollama tag, or a name LiteLLM does not list), so the total stays unknown instead of undercounting. Rows Hermes left unpriced are otherwise priced at LiteLLM list price; the price table needs one successful download (`AIOC_NO_LITELLM=1` blocks it). Subscription (`included`) usage is free, so an all-included week also charts tokens.
- **"Top projects" is empty** — only sessions that recorded a working directory appear there. Gateway sessions (Telegram, WhatsApp, Discord) have no `cwd`, so a week of chat-only usage legitimately shows no projects; the session-source badges still break the traffic down.
- **Numbers look stale right after a conversation** — the expanded telemetry is cached for 120s (matching the default refresh interval). Press **Refresh** twice, or wait one cycle.

## Slow refresh or timeout

The widget has a 45-second total timeout. Each network adapter also has a shorter curl timeout. Reduce the selected provider count, increase the refresh interval, and test providers individually.

## Notifications do not appear

Quota alerts require `flock`, plus `notify-send` or `dms`, in the environment that starts
Dux Shell:

```bash
command -v flock notify-send dms
```

The helper stores deduplication state under
`${XDG_CACHE_HOME:-$HOME/.cache}/AiOverviewControl/notify-state.json`. Test a
notification without exposing provider credentials:

```bash
PLUGIN=~/.config/dms/plugins/AiOverviewControl
bash "$PLUGIN/providers/send-quota-alert" \
  manual-test 0 normal dialog-warning '#6750A4' \
  'AiOverviewControl test' 'Notification helper is working.'
```

Adjust `PLUGIN` for a plugin-store install as described at the top of this page.

<a id="the-dankdash-card-is-missing-or-empty"></a>

## The Dashboard card is missing or empty

The **AI quotas** card needs Dux Shell 2.0 or later. If it is not listed under
**Add widget** after upgrading from 2.0.x, run `dms restart` once: the plugin
became a composite plugin in 2.1.0 and Dux Shell reads that manifest only at start.

The card never queries providers itself; it shows the snapshot the bar widget
writes after each refresh. "Open the AiOverviewControl widget once to load
providers." means that snapshot does not exist yet: keep the bar widget on a
bar and let it refresh once. Check the file directly:

```bash
jq '.items | length' "${XDG_CACHE_HOME:-$HOME/.cache}/AiOverviewControl/dash-snapshot.json"
```

## A limit reset was refused

A reset is redeemed only after the confirmation in the expanded Claude or
Codex card, with one request and no retry. Every message that ends in
"Nothing was used." (no limit to reset, or the provider asked to wait) leaves
the reset in place; try again once a limit is actually reached. "No reset
left" and "already used" mean the account holds no usable reset. To see what
the helper returns without opening the dashboard, run the same command the
card runs; it redeems a reset when one applies, so only run it when you mean
to use one:

```bash
PLUGIN=~/.config/dms/plugins/AiOverviewControl
$PLUGIN/providers/reset-provider-limits codex | jq .
```

## Clicking a notification does nothing

The click runs `dms ipc call aiOverviewControl focus <provider>`, so `dms` must
be on the `PATH` of the shell process. Check the IPC target directly:

```bash
dms ipc call aiOverviewControl focus claude   # expect PROVIDER_FOCUSED
```

While an alert is on screen the helper keeps one `notify-send` process per
alert waiting for the click (its pid is stored as `waiter` in
`notify-state.json`). It exits when the notification is closed, expires or is
replaced. A click on an entry in the Dux Shell notification history after that
process exited is not routed back. Each waiter writes to a
`.notify-waiter.*` file in the plugin cache; the helper removes it when it
exits or is terminated, and widget start-up sweeps files left by a helper
that was killed outright.

## A quota window never alerts

By default only the window the bar shows for that provider raises alerts
(`notifyWindowScope` = `displayed`, which until a `barWindowOverrides` slot is
set is the primary window, or a later window once that one is used up). To be alerted on Claude's 5 hour *and*
7 day windows, or Codex's weekly alongside its session window, either show both
in the bar (**Bar pill** → **Bar usage window** → **Primary + secondary**) or
set **Notifications** → **Windows that raise alerts** to `all` in Settings.

If a per-provider threshold seems ignored, check the inline validation under
**Per-provider threshold overrides** — entries with an unknown provider ID, a
provider that is not tracked, or a percentage outside 1–100 are discarded at
runtime and are now reported there as you type.

## Exporting the usage history

The local store is trimmed to the configured retention, so keep a copy before
it rotates:

```bash
PLUGIN=~/.config/dms/plugins/AiOverviewControl
"$PLUGIN/providers/export-usage-history" csv     # spreadsheet-friendly
"$PLUGIN/providers/export-usage-history" jsonl   # raw store
```

The script prints the file it wrote. Exit code `3` means no snapshot has been
recorded yet (or none is readable), and `4` means the destination directory
could not be written. Settings exposes the same two formats as buttons.

## QML validation

```bash
qmllint AiOverviewControlWidget.qml AiOverviewControlSettings.qml AiOverviewControlI18n.qml ProviderLogo.qml
for file in i18n/*.json; do jq . "$file"; done
```
