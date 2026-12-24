#!/usr/bin/env bash
# Full DMS types need a Wayland PanelWindow backend; offscreen reader CI is separate.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMPORTS="${AIOC_DMS_IMPORTS:-${XDG_CACHE_HOME:-$HOME/.cache}/dms-qmlls}"
if [[ -z "${WAYLAND_DISPLAY:-}" || ! -f "$IMPORTS/qs/Modules/Plugins/PluginComponent.qml" ]]; then
    echo 'SKIP: full widget runtime requires Wayland and DMS imports (scripts/qmlls-setup)'
    # CI provisions both; a missing prerequisite there is a failure, not a skip.
    [[ "${AIOC_REQUIRE_NATIVE_UI:-0}" == 1 ]] && exit 1
    exit 0
fi
# DMS 2.0 keeps renamed widgets (DankToggle -> DToggle, …) as wrappers that
# log a deprecation when instantiated. Lazily loaded ones (tooltips, dialogs)
# may never instantiate here, so also reject any type whose DMS file is a
# deprecation wrapper.
deprecated=()
while IFS= read -r type; do
    for dir in Widgets Common Modules/Plugins Services DCommon/Widgets; do
        file="$IMPORTS/qs/$dir/$type.qml"
        if [[ -f "$file" ]] && grep -q 'Deprecation\.' "$file"; then
            deprecated+=("$type ($dir)")
        fi
    done
done < <(grep -ohE '\b[A-Z][A-Za-z0-9]+\b' "$ROOT"/*.qml | sort -u)
if (( ${#deprecated[@]} )); then
    printf 'FAIL: deprecated DMS types in plugin QML: %s\n' "${deprecated[*]}" >&2
    exit 1
fi
TMP="$(mktemp -d)"
pid=""
trap 'if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi; rm -rf "$TMP"' EXIT
mkdir -p "$TMP/plugin/providers" "$TMP/home" "$TMP/bin"
cp "$ROOT"/*.qml "$ROOT"/*.js "$ROOT/plugin.json" "$ROOT/qmldir" "$TMP/plugin/"
cp -R "$ROOT/lib" "$ROOT/detect" "$ROOT/accounts" "$ROOT/pill" "$ROOT/presentation" "$TMP/plugin/"
cp -R "$ROOT/i18n" "$ROOT/assets" "$TMP/plugin/"
for name in get-provider-usage get-provider-health get-local-analytics get-claude-usage get-9router-analytics get-pi-analytics get-hermes-analytics get-usage-history get-history-stats get-exchange-rates record-usage-history; do
    printf '#!/bin/bash\nprintf '\''{"providers":[],"error":"fixture"}\\n'\''\n' > "$TMP/plugin/providers/$name"
    chmod +x "$TMP/plugin/providers/$name"
done
cat > "$TMP/plugin/providers/get-exchange-rates" <<'SH'
#!/usr/bin/env bash
printf '{"base":"USD","currency":"%s","rate":5,"date":"2026-09-29","stale":false}\n' "$1"
SH
cat > "$TMP/plugin/providers/get-provider-usage" <<'SH'
#!/usr/bin/env bash
if [[ "${AIOC_WINDOW_FIXTURE:-}" == 1 ]]; then
    [[ "$1" == codex,claude,deepseek,t3code && "$AIOC_HISTORY_MAX" == 10000
       && "$AIOC_OPENROUTER_VIEW" == account && "$AIOC_CLAUDE_PROFILES" == '{}' && "$AIOC_ANTIGRAVITY_ACCOUNTS" == '{}' ]] || exit 2
    printf '[{"provider":"codex","usage":{"primary":{"usedPercent":15}}}]\n'
    exit
fi
if [[ "${1:-}" == claude-work* ]]; then
    # The widget must transmit literal profile definitions and retention through
    # both refresh and retry processes, not only through direct adapter tests.
    jq -n --arg selection "$1" --arg retention "${AIOC_HISTORY_MAX:-}" \
        --argjson profiles "${AIOC_CLAUDE_PROFILES:-null}" '
      if $retention != "321" or $profiles["claude-work"].configDir != "/tmp/work account"
          or $profiles["claude-personal"].configDir != "/tmp/personal" then
        [{provider:"claude-work",error:{message:"Missing fixture environment"}}]
      else $selection | split(",") | map(. as $id | {
        provider:$id, source:"claude-local",
        usage:{identity:{providerID:$id},
          primary:{usedPercent:(if $id == "claude-work" then 73 else 12 end),windowMinutes:300,resetsAt:((now+10500)|todateiso8601)},
          secondary:{usedPercent:(if $id == "claude-work" then 81 else 22 end),windowMinutes:10080,resetsAt:((now+597600)|todateiso8601)}},
        analytics:(if $id == "claude-work" then
            {weekTokens:900,weekModels:"opus:900",weekProjects:"/work/app:900",rateLimitTier:"default_claude_max_20x"}
          else
            {weekTokens:100,weekModels:"sonnet:100",weekProjects:"/home/me:100",rateLimitTier:"default_claude_pro"}
          end) + {todayCost:1.25,dailyTokens:[0,0,0,0,0,0,0]}
      }) end'
    exit
fi
printf '[{"provider":"codex","name":"Codex","usage":{"provider":"codex","identity":{"providerID":"codex"},"primary":{"usedPercent":25,"windowMinutes":300},"secondary":{"usedPercent":15,"windowMinutes":10080}}}]\n'
SH
chmod +x "$TMP/plugin/providers/get-provider-usage"
# Stand-in for the consumable redemption: the real script is never run here.
cat > "$TMP/plugin/providers/reset-provider-limits" <<'SH'
#!/usr/bin/env bash
printf '{"provider":"%s","result":"reset","resetsLeft":1,"message":"fixture"}\n' "$1"
SH
chmod +x "$TMP/plugin/providers/reset-provider-limits"
# Ready for whichever provider is checked first, so the settings health status
# can be asserted after a selection change. A catalog-wide check is provider
# detection: Codex signed in, a DeepSeek key, a bare gcloud CLI, Mistral
# without a key.
cat > "$TMP/plugin/providers/get-provider-health" <<'SH'
#!/usr/bin/env bash
commas="${1//[^,]/}"
if (( ${#commas} > 20 )); then
    printf '%s\n' '[{"provider":"codex","status":"ready","detail":"Configured","evidence":{"kind":"login","label":"~/.codex/auth.json"}},{"provider":"deepseek","status":"ready","detail":"Configured","evidence":{"kind":"key","label":"DEEPSEEK_API_KEY"}},{"provider":"vertexai","status":"ready","detail":"Configured","evidence":{"kind":"cli","label":"gcloud"}},{"provider":"mistral","status":"missing","detail":"MISTRAL_API_KEY","evidence":null},{"provider":"perplexity","status":"info","detail":"No public read-only quota API","evidence":null}]'
    exit
fi
printf '[{"provider":"%s","status":"ready","detail":"Ready"}]\n' "${1%%,*}"
SH
chmod +x "$TMP/plugin/providers/get-provider-health"
printf '#!/bin/bash\nexit 1\n' > "$TMP/bin/curl"
chmod +x "$TMP/bin/curl" "$TMP/plugin/providers/get-exchange-rates"
if [[ "${AIOC_TEST_POINTER:-0}" == 1 ]]; then
    cat > "$TMP/plugin/providers/get-codex-usage" <<'SH'
#!/usr/bin/env bash
echo '{"error":"private-fixture-message"}'
SH
    chmod +x "$TMP/plugin/providers/get-codex-usage"
    XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" bash "$ROOT/tests/dash-card.sh" "$IMPORTS"
    XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" bash "$ROOT/tests/provider-e2e.sh" "$IMPORTS"
    XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" bash "$ROOT/tests/settings-reload.sh" "$IMPORTS"
    cp "$ROOT/tests/settings-window.qml" "$TMP/window.qml"
    captures="${AIOC_CAPTURE_DIR:-$TMP/captures}"
    mkdir -p "$captures"
    mkdir -p "$TMP/home/.config/dms"
    cat > "$TMP/home/.config/dms/plugin_settings.json" <<'JSON'
{"aiOverviewControl":{"providerLogoColor":"#112233", "pillProviders":"codex,claude", "openrouterView":"account", "historyRetention":"10000", "providerSelection":"codex,claude,deepseek,t3code", "barWindowOverrides":"codex:all,claude:all"}}
JSON
    for restart in 0 1; do
        marker=SETTINGS_E2E_OK
        if [[ "$restart" == 1 ]]; then marker=SETTINGS_RESTART_OK; fi
        env -i AIOC_RESTART="$restart" HOME="$TMP/home" PATH="$TMP/bin:$PATH" LANG=en_US.UTF-8 AIOC_TEST_PLUGIN_DIR="$TMP/plugin" \
            XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
            QT_QPA_PLATFORM=wayland QML_XHR_ALLOW_FILE_READ=1 QML_IMPORT_PATH="$IMPORTS" AIOC_CAPTURE_DIR="$captures" AIOC_WINDOW_FIXTURE=1 \
            timeout 90 qs --no-color -p "$TMP/window.qml" >"$TMP/window-$restart.log" 2>&1 || {
                tail -40 "$TMP/window-$restart.log" >&2
                exit 1
            }
        if ! grep -q "$marker" "$TMP/window-$restart.log" || grep -Ei 'private-fixture-message|E2E FAIL|TypeError|ReferenceError|binding loop|Unable to assign|Cannot assign|will not function' "$TMP/window-$restart.log"; then
            tail -40 "$TMP/window-$restart.log" >&2
            exit 1
        fi
        grep "$marker" "$TMP/window-$restart.log"
    done
    python3 "$ROOT/tests/check-settings-render.py" "$captures"
    if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
        grep -hE "SETTINGS_(E2E|RESTART)_OK" "$TMP"/window-*.log >> "$GITHUB_STEP_SUMMARY"
    fi
fi
cat > "$TMP/shell.qml" <<'QML'
import QtQuick
import Quickshell
import QtTest
import "plugin" as Plugin
ShellRoot {
    id: root
    property int step: 0
    property int chartPaints: 0
    NumberAnimation { id: replay; property: "reveal"; from: 0; to: 1; duration: 700 }
    property bool pointerTest: Quickshell.env("AIOC_TEST_POINTER") === "1"
    property real dragScrollY: 0
    property bool paceHeroShown: false
    property real pillWidth: 0
    property real pillHeight: 0
    // Positioners lay out on polish, which never runs in the hidden scene.
    function pillSize() {
        const entries = input.findChild(hPill.item, "pill-entry-codex").parent;
        for (const entry of entries.children)
            if (entry.forceLayout) entry.forceLayout();
        entries.forceLayout();
        hPill.item.forceLayout();
        vPill.item.forceLayout();
        return {width: hPill.item.implicitWidth, height: vPill.item.implicitHeight};
    }
    QtObject { id: fakePopout; property bool shouldBeVisible: true }
    QtObject {
        id: service
        property var data: ({providerSelection: "codex", costCurrency: "USD"})
        property var availablePlugins: ({})
        signal pluginDataChanged(string pluginId)
        function getPluginPath(id) { return Quickshell.env("AIOC_TEST_PLUGIN_DIR"); }
        function getPluginVariants(id) { return []; }
        function loadPluginData(id, key, fallback) { return data[key] === undefined ? fallback : data[key]; }
        function savePluginData(id, key, value) { const next = Object.assign({}, data); next[key] = value; data = next; }
    }
    Plugin.AiOverviewControlWidget { id: widget; pluginId: "fixture"; pluginService: service }
    // Real DMS controls and all visual components, but no visible desktop windows.
    TestCase { id: input; when: false; parent: scene.contentItem }
    FloatingWindow {
        id: scene
        visible: false; implicitWidth: 1000; implicitHeight: 900
        // Stands in for DMS's PluginPopout so openProvider() sees an open
        // popout and never opens a real one.
        Loader {
            id: dashboard
            sourceComponent: widget.popoutContent; width: parent.width; height: parent.height
            onLoaded: item.parentPopout = fakePopout
        }
        Loader { id: hPill; sourceComponent: widget.horizontalBarPill }
        Loader { id: vPill; sourceComponent: widget.verticalBarPill }
        Plugin.AiOverviewControlSettings { id: settings; visible: false; pluginService: service }
        Plugin.AiOverviewDashCard { id: dashCard; live: true; width: 300; height: 300 }
    }
    Plugin.AiOverviewSettingsWindow { visible: false }
    // DMS injects pluginService after the component is built; this instance
    // starts without it to mirror that first-load path.
    Plugin.AiOverviewControlSettings { id: lateSettings; visible: false }
    Component.onCompleted: {
        // DMS uses cache-busted file URLs, not the directory import above.
        // Compile the real entry point through that same public Qt interface.
        for (let attempt = 0; attempt < 3; attempt++) {
            const url = "file://" + Quickshell.env("AIOC_TEST_PLUGIN_DIR") + "/AiOverviewControlWidget.qml?t=" + attempt;
            const component = Qt.createComponent(url, Component.PreferSynchronous);
            if (component.status !== Component.Ready) {
                console.error("SMOKE FAIL: cache-busted widget: " + component.errorString());
                return;
            }
        }
    }
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            if (root.step === 0) {
                // Empty-provider construction catches bindings that visibility cannot guard.
                // Real DMS injects a physical plugin path; qs directory imports use a VFS URL.
                widget._pluginDir = Quickshell.env("AIOC_TEST_PLUGIN_DIR");
                lateSettings.pluginService = service;
                const choice = input.findChild(settings, "setting-costCurrency");
                if (!choice) { console.error("SMOKE FAIL: missing currency control"); return; }
                choice.picked("BRL");
                if (settings.loadValue("costCurrency", "USD") !== "BRL") {
                    console.error("SMOKE FAIL: currency setting did not persist"); return;
                }
                // OpenRouter main bar: the dropdown stores the view and the
                // widget hands it to the adapter environment.
                const orView = input.findChild(settings, "setting-openrouterView");
                if (!orView || orView.selected !== "key") { console.error("SMOKE FAIL: openrouterView control/default"); return; }
                orView.picked("account");
                if (settings.loadValue("openrouterView", "key") !== "account") {
                    console.error("SMOKE FAIL: openrouterView did not persist"); return;
                }
                widget.pluginData = service.data;
                widget.providers = [];
                root.step = 1;
            } else if (root.step === 1 && widget.formatCost(2).indexOf("BRL 10") === 0) {
                if (widget.openrouterView !== "account" || widget.adapterEnvironment().AIOC_OPENROUTER_VIEW !== "account"
                    || settings.previewUsage("openrouter").primary.isBalance !== true) {
                    console.error("SMOKE FAIL: openrouterView not applied: " + widget.openrouterView); return;
                }
                // A balance with nothing to compare with reads neutral and draws
                // no bar; used up it is an error; against a cap it keeps the scale.
                const plain = {usedPercent: 0, isBalance: true, displayValue: "$9.78"};
                const spent = {usedPercent: 100, isBalance: true, displayValue: "-$0.50"};
                const capped = {usedPercent: 85, isBalance: true, hasLimit: true, displayValue: "$1.00"};
                if (!widget.isPlainBalance(plain) || widget.isPlainBalance(capped) || widget.isPlainBalance({usedPercent: 40})
                    || [0, 60, 100].some(p => Qt.colorEqual(widget.usageWindowColor(plain), widget.getUsageColor(p)))
                    || !Qt.colorEqual(widget.usageWindowColor(spent), widget.getUsageColor(100))
                    || !Qt.colorEqual(widget.usageWindowColor(capped), widget.getUsageColor(85))
                    || !Qt.colorEqual(widget.usageWindowColor({usedPercent: 10}), widget.getUsageColor(10))
                    || !Qt.colorEqual(settings.previewWindowColor(plain), widget.usageWindowColor(plain))) {
                    console.error("SMOKE FAIL: balance window colours"); return;
                }
                // A spend or telemetry reading the adapter marks hasLimit:false
                // is plain too: its amount, neutral, no fleet load; a quota
                // window without the flag keeps its percentage.
                const reading = {usedPercent: 0, windowMinutes: 1440, hasLimit: false, displayValue: "$0.42 · 12K tok"};
                const budget = {usedPercent: 30, windowMinutes: null, hasLimit: true, displayValue: "$3.00 / $10.00"};
                if (!widget.isPlainReading(reading) || !widget.isPlainReading(plain) || widget.isPlainReading(capped)
                    || widget.isPlainReading(budget) || widget.isPlainReading({usedPercent: 0, windowMinutes: 300})
                    || widget.pillWindowText(reading) !== "$0.42 · 12K tok"
                    || widget.pillWindowText({usedPercent: 0, hasLimit: false}) !== "—"
                    || [0, 60, 100].some(p => Qt.colorEqual(widget.usageWindowColor(reading), widget.getUsageColor(p)))
                    || !Qt.colorEqual(widget.usageWindowColor(budget), widget.getUsageColor(30))
                    || !Qt.colorEqual(settings.previewWindowColor(reading), widget.usageWindowColor(reading))
                    || settings.previewUsage("ori").primary.hasLimit !== false) {
                    console.error("SMOKE FAIL: plain reading windows"); return;
                }
                // The amount and the usage scale are independent. Exercise the
                // actual snapshot writer and the same reader used by both sizes.
                widget.providers = [
                    {provider: "openrouter", usage: {primary: capped}},
                    {provider: "opencode-console", usage: {primary: Object.assign({}, capped, {usedPercent: 62, displayValue: "$19.00"})}},
                    {provider: "deepseek", usage: {primary: plain}},
                    {provider: "t3code", usage: {primary: reading}},
                    {provider: "codex", usage: {primary: budget}}
                ];
                const snapshot = widget.dashSnapshot();
                for (const provider of widget.providers) {
                    const item = snapshot.items.find(i => i.id === provider.provider);
                    const window = provider.usage.primary;
                    if (!item || dashCard.itemValue(item) !== widget.pillText(provider)
                        || dashCard.isPlainReading(item) !== widget.isPlainReading(window)
                        || item.percent !== window.usedPercent
                        || (!widget.isPlainReading(window) && !Qt.colorEqual(dashCard.itemColor(item), dashCard.usageColor(item.percent)))) {
                        console.error("SMOKE FAIL: Dash balance mismatch", provider.provider); return;
                    }
                }
                if (!dashCard.isPlainReading({balance: "$2.00", percent: 0})) {
                    console.error("SMOKE FAIL: legacy Dash snapshot"); return;
                }
                // Pace: 2 h into a 5 h window, 25% used is under the 40%
                // even line (tick, no flame); a 60% tertiary window is
                // heading for exhaustion before its reset (tick and flame).
                const inThreeHours = new Date(Date.now() + 180 * 60000).toISOString();
                widget.providers = [{provider: "codex", name: "Codex", usage: {
                    provider: "codex",
                    identity: {providerID: "codex"},
                    primary: {usedPercent: 25, windowMinutes: 300, resetsAt: inThreeHours},
                    secondary: {usedPercent: 15, windowMinutes: 10080},
                    tertiary: {usedPercent: 60, windowMinutes: 300, resetsAt: inThreeHours}
                }}];
                settings.resetToDefaults();
                if (settings.loadValue("costCurrency", "BRL") !== "USD") {
                    console.error("SMOKE FAIL: reset did not restore USD"); return;
                }
                widget.pluginData = service.data;
                root.step = 2;
            } else if (root.step === 2 && widget.formatCost(2).indexOf("$2") === 0) {
                if (widget.openrouterView !== "key" || widget.adapterEnvironment().AIOC_OPENROUTER_VIEW !== "key"
                    || settings.previewUsage("openrouter").primary.isBalance === true) {
                    console.error("SMOKE FAIL: reset did not restore the OpenRouter key view"); return;
                }
                if (!widget.dashboardView) { console.error("SMOKE FAIL: view not attached"); return; }
                const remaining = input.findChild(settings, "setting-showRemainingQuota");
                if (!remaining || remaining.checked) { console.error("SMOKE FAIL: remaining quota default/control"); return; }
                remaining.toggled(true);
                widget.pluginData = service.data;
                if (service.data.showRemainingQuota !== "true" || widget.quotaDisplayPercent(25) !== 75
                    || widget.quotaDisplayPercent(0) !== 100 || widget.quotaDisplayPercent(100) !== 0
                    || widget.quotaDisplayPercent(150) !== 0 || widget.quotaDisplayPercent(-10) !== 100
                    || widget.pillPercentFor(widget.providers[0]) !== 25 || widget.providerPercent(widget.providers[0]) !== 25) {
                    console.error("SMOKE FAIL: remaining quota persistence or raw-consumption invariant"); return;
                }
                widget.focusProvider("codex");
                root.step = 3;
            } else if (root.step === 3) {
                const cardPercent = input.findChild(widget.dashboardView, "provider-percent-codex");
                const horizontal = input.findChild(hPill.item, "pill-entry-codex");
                if (!cardPercent || cardPercent.children.find(item => item.text === widget.quotaPercentText(25)) === undefined
                    || !horizontal || horizontal.children.find(item => item.text === "75%") === undefined
                    || widget.formatUsageLine({usedPercent: 25}).indexOf(widget.quotaPercentText(25)) !== 0
                    || widget.pillTooltipText().indexOf(widget.quotaPercentText(25)) < 0) {
                    console.error("SMOKE FAIL: remaining quota pill, dashboard or tooltip"); return;
                }
                const resetControl = input.findChild(settings, "setting-pillResetMode");
                const number = input.findChild(horizontal, "pill-percent-codex");
                const verticalNumber = input.findChild(vPill.item, "pill-vertical-entry-codex").children.find(c => c.text === "75%");
                if (!resetControl || resetControl.selected !== "off" || number.rightPadding || number.bottomPadding) {
                    console.error("SMOKE FAIL: reset display default"); return;
                }
                resetControl.picked("compact");
                widget.pluginData = service.data;
                if (number.countdown !== "3h0m" || number.rightPadding <= 0 || verticalNumber.bottomPadding <= 0
                    || verticalNumber.rightPadding || verticalNumber.countdown !== number.countdown) {
                    console.error("SMOKE FAIL: countdown geometry " + number.countdown); return;
                }
                resetControl.picked("progress");
                widget.pluginData = service.data;
                if (!number.tracked || Math.abs(number.elapsed - 0.4) > 0.01 || !verticalNumber.tracked
                    || number.rightPadding || number.bottomPadding || verticalNumber.bottomPadding <= 0
                    || number.lead || verticalNumber.lead || number.text !== "75%") {
                    console.error("SMOKE FAIL: elapsed time must be independent of consumption"); return;
                }
                resetControl.picked("off");
                widget.pluginData = service.data;
                // The hero and the expanded card both pace the two timed
                // windows: a tick on each, a flame on the tertiary only, and
                // the numbers only on hover.
                const visibleNamed = (item, name, out) => {
                    if (item.objectName === name && item.visible) out.push(item);
                    for (let i = 0; i < item.children.length; i++) visibleNamed(item.children[i], name, out);
                    return out;
                };
                const usage = widget.providers[0].usage;
                const hot = widget.paceFor(usage.tertiary);
                const ticks = visibleNamed(widget.dashboardView, "pace-tick", []);
                const flames = visibleNamed(widget.dashboardView, "pace-flame", []);
                if (ticks.length !== 4 || flames.length !== 2 || !hot || !hot.runsOut
                    || widget.paceFor(usage.secondary) !== null || widget.paceFor(usage.primary).runsOut
                    || widget.paceTooltipText(hot).split("\n").length !== 2
                    || widget.paceTooltipText(widget.paceFor(usage.primary)).split("\n").length !== 2
                    || widget.paceTooltipText(null) !== ""
                    || widget.pillTooltipText().indexOf(widget.t("pace.pill_runs_out", "", {time: ""}).trim()) >= 0) {
                    console.error("SMOKE FAIL: quota window pace ticks " + ticks.length + ", flames " + flames.length); return;
                }
                // Every paced bar must be able to show its numbers on hover:
                // no hover-enabled MouseArea may sit above it (the hero's jump
                // link once did). Checked from the item tree, since a headless
                // compositor without input devices delivers no synthetic hover.
                const covers = (above, bar) => {
                    const centre = bar.mapToItem(above, bar.width / 2, bar.height / 2);
                    return centre.x >= 0 && centre.x <= above.width && centre.y >= 0 && centre.y <= above.height;
                };
                const hoverBlocked = bar => {
                    for (let item = bar; item.parent; item = item.parent) {
                        const siblings = Array.from(item.parent.children);
                        const own = siblings.indexOf(item);
                        for (let i = 0; i < siblings.length; i++) {
                            const other = siblings[i];
                            const onTop = other.z > item.z || (other.z === item.z && i > own);
                            if (other !== item && onTop && other.visible && other.enabled && other.hoverEnabled === true
                                && String(other).indexOf("MouseArea") >= 0 && covers(other, bar))
                                return true;
                        }
                    }
                    return false;
                };
                const pacedBars = ticks.map(tick => tick.parent.parent);
                if (pacedBars.some(hoverBlocked) || pacedBars.some(bar => bar.paceText.length === 0)) {
                    console.error("SMOKE FAIL: a paced bar cannot receive hover"); return;
                }
                // Pointer pass: a click on the hero bars still opens the card.
                // The scene is shown one tick before the click, as the drag
                // pass does, so a headless compositor has exposed it.
                if (root.pointerTest && !root.paceHeroShown) {
                    scene.visible = true;
                    root.paceHeroShown = true;
                    return;
                }
                if (root.pointerTest) {
                    widget.focusedProviderId = "";
                    input.mouseClick(pacedBars[0], 4, 4); // the hero's first bar
                    if (widget.focusedProviderId !== "codex") {
                        console.error("SMOKE FAIL: hero bars no longer open the card"); return;
                    }
                    scene.visible = false;
                }
                settings.resetToDefaults();
                widget.pluginData = service.data;
                if (service.data.showRemainingQuota !== "false" || widget.quotaDisplayPercent(25) !== 25) {
                    console.error("SMOKE FAIL: remaining quota reset"); return;
                }
                widget.focusedProviderId = "";
                widget.allExpanded = false;
                widget.pinnedProvidersCsv = "codex,opencode";
                widget.providers = ["codex", "opencode", "copilot", "claude", "deepseek", "groq", "nvidia"].map(id => ({
                    provider: id, name: id, usage: {provider: id, primary: {usedPercent: 25, windowMinutes: 300}}
                }));
                scene.visible = root.pointerTest;
                root.step = 4;
            } else if (root.step === 4) {
                const view = widget.dashboardView;
                const handle = input.findChild(view, "provider-drag-opencode");
                const target = input.findChild(view, "provider-drag-codex");
                if (!handle || !target) { console.error("SMOKE FAIL: reorder handles missing"); return; }
                const end = target.mapToItem(handle, target.width / 2, target.height / 2);
                const scroll = input.findChild(view, "provider-dashboard-scroll");
                if (root.pointerTest && (!scroll || scroll.contentHeight <= scroll.height)) {
                    console.error("SMOKE FAIL: drag fixture must have scrollable content"); return;
                }
                root.dragScrollY = scroll.contentY;
                if (root.pointerTest) {
                    root.step = -1;
                    input.mousePress(handle, handle.width / 2, handle.height / 2, Qt.LeftButton, Qt.NoModifier, 1);
                    input.mouseMove(handle, handle.width / 2, handle.height / 2 - 20, 1);
                    input.mouseMove(handle, end.x, end.y, 1);
                    input.mouseRelease(handle, end.x, end.y, Qt.LeftButton, Qt.NoModifier, 1);
                }
                root.step = 5;
            } else if (root.step === 5) {
                scene.visible = false;
                if (root.pointerTest && widget.pinnedProvidersCsv !== "opencode,codex")
                    console.error("SMOKE FAIL: dragging handle did not reorder pins: " + widget.pinnedProvidersCsv);
                const view = widget.dashboardView;
                const scroll = input.findChild(view, "provider-dashboard-scroll");
                if (root.pointerTest && Math.abs(scroll.contentY - root.dragScrollY) > 1)
                    console.error("SMOKE FAIL: reorder gesture scrolled the page");
                const header = input.findChild(view, "provider-header-codex");
                const center = header.mapToItem(view, 0, header.height / 2).y;
                for (const role of ["drag", "logo", "percent", "actions", "accent"]) {
                    const item = input.findChild(view, "provider-" + role + "-codex");
                    if (!item || Math.abs(item.mapToItem(view, 0, item.height / 2).y - center) > 1)
                        console.error("SMOKE FAIL: provider header misaligned: " + role);
                }
                // Issue #33: names on by default, then flip both pill toggles
                // through Settings so persistence and the widget binding run.
                const name = input.findChild(hPill.item, "pill-name-codex");
                if (!name || !name.visible) { console.error("SMOKE FAIL: pill name hidden by default"); return; }
                const before = root.pillSize();
                root.pillWidth = before.width;
                root.pillHeight = before.height;
                for (const key of ["pillShowNames", "pillCompact"]) {
                    const toggle = input.findChild(settings, "setting-" + key);
                    if (!toggle || !toggle.toggled) { console.error("SMOKE FAIL: missing toggle " + key); return; }
                    toggle.toggled(key === "pillCompact");
                }
                if (service.data.pillShowNames !== "false" || service.data.pillCompact !== "true") {
                    console.error("SMOKE FAIL: pill toggles did not persist"); return;
                }
                widget.pluginData = service.data;
                root.step = 6;
            } else if (root.step === 6) {
                const name = input.findChild(hPill.item, "pill-name-codex");
                const entry = input.findChild(hPill.item, "pill-entry-codex");
                if (!name || name.visible) console.error("SMOKE FAIL: pillShowNames=false still renders the name");
                if (!entry || entry.spacing !== 2) console.error("SMOKE FAIL: pillCompact did not tighten entry spacing");
                const after = root.pillSize();
                if (!(after.width < root.pillWidth))
                    console.error(`SMOKE FAIL: compact pill not narrower (${after.width} >= ${root.pillWidth})`);
                if (!(after.height < root.pillHeight))
                    console.error("SMOKE FAIL: compact vertical pill not shorter");
                // Notification click target: unknown ids are rejected, a known
                // id expands its card on the already-open popout.
                widget.focusedProviderId = "";
                if (widget.openProvider("nope") !== "UNKNOWN_PROVIDER" || widget.focusedProviderId !== "")
                    console.error("SMOKE FAIL: openProvider accepted an unknown provider");
                if (widget.openProvider("claude") !== "PROVIDER_FOCUSED" || widget.focusedProviderId !== "claude")
                    console.error("SMOKE FAIL: openProvider did not focus the provider");
                if (!fakePopout.shouldBeVisible || widget.dashboardView.parentPopout !== fakePopout)
                    console.error("SMOKE FAIL: openProvider toggled an open popout");
                widget.focusedProviderId = "";
                // Changing the selection must re-run the readiness check even
                // though the initial check already completed (regression: the
                // status stuck on "Checking…" until a manual re-check).
                settings.selectedIds = ["claude"];
                root.step = 7;
            } else if (root.step === 7) {
                const health = settings.providerHealth["claude"];
                if (!health || health.status !== "ready")
                    console.error("SMOKE FAIL: selection change did not re-run health: " + JSON.stringify(settings.providerHealth));
                if (lateSettings.selectedIds.join(",") !== "codex" || !lateSettings.providerHealth["codex"])
                    console.error("SMOKE FAIL: late pluginService did not load selection and health: "
                        + JSON.stringify({ids: lateSettings.selectedIds, health: lateSettings.providerHealth}));
                for (const values of [["codex", "Bad", "/tmp/config"], ["claude-relative", "Bad", "relative"]]) {
                    if (settings.addClaudeProfile(values[0], values[1], values[2])) {
                        console.error("SMOKE FAIL: accepted invalid Claude profile"); return;
                    }
                }
                input.findChild(settings, "claude-profile-id").text = "claude-work";
                input.findChild(settings, "claude-profile-name").text = "Claude Work";
                input.findChild(settings, "claude-profile-dir").text = "/tmp/work account";
                input.findChild(settings, "claude-profile-add").clicked();
                widget.pluginData = service.data;
                if (!settings.isSelected("claude-work") || widget.providerName("claude-work") !== "Claude Work"
                    || widget.availableProviderOptions.indexOf("claude-work") < 0
                    || settings.allProviders.find(p => p.id === "claude-work") === undefined
                    || settings.addClaudeProfile("claude-work", "Duplicate", "/tmp/other")
                    || widget.notificationWindowKey("claude-work", {windowMinutes: 300}) === widget.notificationWindowKey("claude", {windowMinutes: 300})
                    || widget.providerConsoleUrl("claude-work", "") !== widget.providerConsoleUrl("claude", "")) {
                    console.error("SMOKE FAIL: Claude profile creation, identity or catalog"); return;
                }
                settings.addClaudeProfile("claude-personal", "Personal", "/tmp/personal");
                // Tracked Antigravity accounts: validation, the form, identity
                // and removal from every saved list.
                for (const values of [["antigravity-x", "Bad", "not-an-email"], ["claude-x", "Bad", "a@example.com"]]) {
                    if (settings.addAntigravityAccount(values[0], values[1], values[2])) {
                        console.error("SMOKE FAIL: accepted invalid Antigravity account"); return;
                    }
                }
                input.findChild(settings, "antigravity-account-email").text = "Work.Me@Example.com";
                input.findChild(settings, "antigravity-account-add").clicked();
                widget.pluginData = service.data;
                const agId = "antigravity-work-me";
                if (!settings.isSelected(agId) || widget.providerName(agId) !== "work.me@example.com"
                    || widget.availableProviderOptions.indexOf(agId) < 0
                    || widget.detectCatalog.find(entry => entry.id === agId) !== undefined
                    || settings.allProviders.find(p => p.id === agId) === undefined
                    || !widget.isAntigravityProvider(agId) || widget.isAntigravityProvider("agy")
                    || widget.providerConsoleUrl(agId, "") !== widget.providerConsoleUrl("antigravity", "")
                    || widget.notificationIconPath(agId) !== widget.notificationIconPath("antigravity")
                    || widget.providerPlan({usage: {identity: {plan: "Google AI Pro"}}}) !== "Google AI Pro"
                    || widget.providerPlan({usage: {}}) !== "—"
                    || widget.accountEmailFor({email: "a@b.c", plan: "Pro"}) !== "a@b.c  ·  Pro"
                    || settings.addAntigravityAccount("", "Duplicate", "work.me@example.com")
                    || input.findChild(settings, "antigravity-account-email").text !== "") {
                    console.error("SMOKE FAIL: Antigravity account creation, identity or catalog"); return;
                }
                settings.removeAntigravityAccount(agId);
                widget.pluginData = service.data;
                if (settings.isSelected(agId) || widget.availableProviderOptions.indexOf(agId) >= 0
                    || Object.keys(settings.antigravityAccounts).length !== 0) {
                    console.error("SMOKE FAIL: Antigravity account removal"); return;
                }
                input.findChild(settings, "setting-showRemainingQuota").toggled(true);
                settings.saveValue("historyRetention", "321");
                widget.pluginData = service.data;
                widget.providerSelection = "claude-work,claude-personal";
                widget.allExpanded = true;
                root.step = 8;
            } else if (root.step === 8 && !widget.isLoading) {
                // refresh() is dropped while an earlier fetch is in flight; on a
                // slow runner that fetch still carries the old selection.
                if (!widget.binaryReady) {
                    console.error("SMOKE FAIL: provider runtime unavailable (bash, jq or curl missing)"); return;
                }
                const requestId = widget.usageRequestId;
                widget.refresh();
                if (widget.usageRequestId === requestId) return;
                root.step = 9;
            } else if (root.step === 9 && !widget.isLoading) {
                if (widget.successfulProviders.length !== 2 || widget.errorProviders.length !== 0
                    || widget.providers[0].analytics.weekTokens !== 900 || widget.providers[1].analytics.weekTokens !== 100
                    || widget.pillPercentFor(widget.providers[0]) !== 73 || widget.quotaDisplayPercent(73) !== 27) {
                    console.error("SMOKE FAIL: simultaneous profile refresh, analytics or remaining quota: "
                        + JSON.stringify(widget.providers.map(p => p.provider))); return;
                }
                for (const pair of [["claude-work", 73], ["claude-personal", 12]]) {
                    const percent = input.findChild(widget.dashboardView, "provider-percent-" + pair[0]);
                    const pill = input.findChild(hPill.item, "pill-entry-" + pair[0]);
                    if (!percent || !percent.children.find(item => item.text === widget.quotaPercentText(pair[1]))
                        || !pill || !pill.children.find(item => item.text === (100 - pair[1]) + "%")) {
                        console.error("SMOKE FAIL: independent profile card/pill remaining display: " + pair[0]); return;
                    }
                }
                // Each profile renders its own details panel from its own item.
                for (const expected of [["claude-work", 900, "Opus"], ["claude-personal", 100, "Sonnet"]]) {
                    const panel = input.findChild(widget.dashboardView, "claude-details-" + expected[0]);
                    if (!panel || !panel.visible || !panel.details || panel.details.weekTokens !== expected[1]
                        || panel.details.models.length === 0 || panel.details.models[0].name !== expected[2]) {
                        console.error("SMOKE FAIL: per-profile Claude details panel: " + expected[0]); return;
                    }
                }
                const component = Qt.createComponent("file://" + Quickshell.env("AIOC_TEST_PLUGIN_DIR") + "/AiOverviewControlSettings.qml?t=reopen", Component.PreferSynchronous);
                const reopened = component.createObject(scene.contentItem, {visible: false, pluginService: service});
                if (!reopened || Object.keys(reopened.claudeProfiles).length !== 2 || !reopened.isSelected("claude-work")) {
                    console.error("SMOKE FAIL: persisted profiles do not survive settings reconstruction"); return;
                }
                reopened.destroy();
                widget.openProvider("claude-work");
                widget.retryProvider("claude-work");
                root.step = 10;
            } else if (root.step === 10 && widget.retryingProviderId === "") {
                if (!input.findChild(widget.dashboardView, "provider-header-claude-work") || widget.focusedProviderId !== "claude-work"
                    || widget.providers[0].error || widget.providers[0].usage.primary.usedPercent !== 73
                    || widget.providers[1].usage.primary.usedPercent !== 12) {
                    console.error("SMOKE FAIL: Claude profile retry isolation or focus"); return;
                }
                widget.barWindowOverrides = "claude-work:secondary";
                widget.pinnedProvidersCsv = "claude-work,claude-personal";
                root.step = 11;
            } else if (root.step === 11) {
                const pill = input.findChild(hPill.item, "pill-entry-claude-work");
                if (widget.pillPercentFor(widget.providers[0]) !== 81 || widget.providerPercent(widget.providers[0]) !== 73
                    || !pill.children.find(item => item.text === "19%")) {
                    console.error("SMOKE FAIL: remaining profile secondary window changed primary data"); return;
                }
                // Issue #86: both windows side by side, each with its length tag
                // and its own percentage; the bar ranks by the higher one.
                widget.barWindowOverrides = "claude-work:primary+secondary";
                const windows = [0, 1].map(i => input.findChild(hPill.item, `pill-window-claude-work-${i}`));
                const texts = windows.map(row => row ? row.children.filter(item => item.visible && item.text).map(item => item.text).join(" ") : "");
                const vertical = input.findChild(vPill.item, "pill-vertical-entry-claude-work");
                const single = input.findChild(hPill.item, "pill-entry-claude-personal");
                const tooltip = widget.pillTooltipText();
                if (texts[0] !== "5h 27%" || texts[1] !== "/ 7d 19%" || widget.pillPercentFor(widget.providers[0]) !== 81
                    || widget.notifyWindowsFor(widget.providers[0]).length !== 2
                    || tooltip.indexOf(widget.quotaPercentText(73)) < 0 || tooltip.indexOf(widget.quotaPercentText(81)) < 0
                    || !vertical || vertical.children.filter(item => item.visible && item.children.length === 2)
                        .map(item => item.children.map(text => text.text).join(" ")).join(",") !== "5h 27%,7d 19%"
                    || input.findChild(hPill.item, "pill-window-claude-personal-0")
                    || !single.children.find(item => item.visible && item.text === "88%")) {
                    console.error("SMOKE FAIL: multi-window pill " + JSON.stringify(texts)); return;
                }
                widget.pillResetMode = "compact";
                const labels = windows.map(row => input.findChild(row, "pill-window-percent"));
                const stacked = vertical.children.filter(c => c.visible && c.children.length === 2).map(c => c.children[1]);
                if ([labels, stacked].some(items => items.map(item => item.countdown).join() !== "2h55m,6d22h")) {
                    console.error("SMOKE FAIL: independent reset labels"); return;
                }
                // Change only the timestamp behind the binding, then advance the shared clock.
                const sample = { windowMinutes: 300, resetsAt: new Date(Date.now() + 30000).toISOString() };
                labels[0].quota = sample;
                if (labels[0].countdown !== "1m") { console.error("SMOKE FAIL: last minute"); return; }
                for (const date of [new Date(Date.now() - 1).toISOString(), "invalid", null]) {
                    sample.resetsAt = date;
                    widget.staleTickMs++;
                    if (labels[0].timed || labels[0].rightPadding) { console.error("SMOKE FAIL: expired reset"); return; }
                }
                for (const extra of [{isBalance:true}, {hasLimit:false}]) {
                    labels[0].quota = Object.assign({resetsAt: labels[1].quota.resetsAt}, extra);
                    if (labels[0].timed) { console.error("SMOKE FAIL: non-quota countdown"); return; }
                }
                widget.pillResetMode = "progress";
                labels[0].quota = {resetsAt: labels[1].quota.resetsAt};
                if (labels[0].tracked || !labels[1].tracked) { console.error("SMOKE FAIL: unknown duration"); return; }
                // The line starts under the length tag and ends under the percentage.
                windows[1].forceLayout();
                const tag = input.findChild(windows[1], "pill-window-tag");
                const line = input.findChild(labels[1], "time-progress");
                const start = line.mapToItem(windows[1], 0, 0);
                if (tag.width <= 0 || start.x !== tag.x || line.width !== labels[1].x + labels[1].width - tag.x
                    || start.y < labels[1].y + labels[1].height || labels[1].y !== tag.y) {
                    console.error("SMOKE FAIL: progress line under tag " + [start.x, tag.x, line.width, labels[1].y, tag.y]); return;
                }
                widget.pillResetMode = "off";
                settings.saveValue("barWindowOverrides", "claude-work:secondary+primary");
                if (settings.barChoiceFor("claude-work") !== "primary+secondary") {
                    console.error("SMOKE FAIL: settings multi-window slot"); return;
                }
                settings.setBarChoice("claude-work", "tertiary+secondary+primary");
                if (settings.loadValue("barWindowOverrides", "") !== "claude-work:all") {
                    console.error("SMOKE FAIL: settings did not store the canonical multi-window slot"); return;
                }
                // "Primary" is an explicit choice now that the default promotes
                // an exhausted window; "Automatic" removes the pair.
                settings.setBarChoice("claude-work", "primary");
                if (settings.loadValue("barWindowOverrides", "") !== "claude-work:primary" || settings.barChoiceFor("claude-work") !== "primary") {
                    console.error("SMOKE FAIL: settings must store an explicit primary slot"); return;
                }
                settings.setBarChoice("claude-work", "auto");
                if (settings.loadValue("barWindowOverrides", "") !== "" || settings.barChoiceFor("claude-work") !== "auto") {
                    console.error("SMOKE FAIL: settings automatic slot must remove the pair"); return;
                }
                settings.setBarChoice("claude-work", "all");
                // Readiness details go through health.detail.<slug>; a bare
                // variable name has no key and is shown unchanged.
                if (settings.healthDetailText("OPENROUTER_API_KEY, a keyring entry, or 9Router data") !== settings.t("health.detail.openrouter_api_key_a_keyring_entry_or_9router_data", "?")
                    || settings.healthDetailText("DEEPSEEK_API_KEY") !== "DEEPSEEK_API_KEY"
                    || settings.healthDetailText("") !== "") {
                    console.error("SMOKE FAIL: readiness detail localization"); return;
                }
                settings.selectedIds = ["claude-work"];
                settings.pinnedIds = ["claude-work"];
                settings.pillIds = ["claude-work"];
                settings.saveValue("barWindowOverrides", "claude-work:secondary");
                settings.saveValue("notifyThresholds", "claude-work:80");
                settings.removeClaudeProfile("claude-work");
                widget.pluginData = service.data;
                if (settings.claudeProfiles["claude-work"] || settings.isSelected("claude-work")
                    || settings.pinnedIds.length !== 0 || settings.pillIds.indexOf("claude-work") >= 0
                    || settings.loadValue("barWindowOverrides", "bad") !== "" || settings.loadValue("notifyThresholds", "bad") !== ""
                    || widget.availableProviderOptions.indexOf("claude-work") >= 0 || settings.selectedIds.length === 0) {
                    console.error("SMOKE FAIL: Claude profile removal/override cleanup"); return;
                }
                settings.resetToDefaults();
                if (Object.keys(settings.claudeProfiles).length !== 0 || settings.loadValue("showRemainingQuota", "true") !== "false") {
                    console.error("SMOKE FAIL: simultaneous profile/remaining reset"); return;
                }
                // Credits, extra usage and a consumable reset on two cards.
                widget.providers = [
                    {provider: "codex", usage: {primary: {usedPercent: 25}, secondary: {usedPercent: 10}},
                     billing: {credits: {hasCredits: true, unlimited: false, balance: 40}, spendControl: null},
                     limitResets: {supported: true, available: 2, usableNow: true, eligible: true,
                        items: [{id: "r1", title: "Full reset", resetsLeft: 1, usableNow: true, expiresAt: "2099-01-02T00:00:00Z"}]}},
                    {provider: "claude", usage: {primary: {usedPercent: 50}},
                     billing: {extraUsage: {enabled: true, used: 0.5, limit: 1, currency: "BRL", limitReached: false},
                        credits: {balance: 55, currency: "BRL", promo: 55, expiresAt: "2099-10-22T00:00:00Z"}},
                     limitResets: {supported: true, available: 0, usableNow: false, eligible: false, reason: "no_grant", items: []}}];
                widget.allExpanded = true;
                root.step = 12;
            } else if (root.step === 12) {
                const codexReset = input.findChild(widget.dashboardView, "provider-reset-codex");
                const claudeReset = input.findChild(widget.dashboardView, "provider-reset-claude");
                const extras = input.findChild(widget.dashboardView, "account-extras-claude");
                if (!codexReset || !codexReset.actionEnabled || !claudeReset || claudeReset.actionEnabled
                    || !extras || !extras.visible || !extras.showSpend || !extras.showCredits
                    || widget.formatMoney(55, "BRL").indexOf("R$") !== 0
                    || String(widget.freshUrl("DashboardContent.qml")).indexOf("DashboardContent.qml?v=" + widget._loadToken) < 0
                    || widget.resetBlockedText(widget.providerResets(widget.providers[1])).length === 0) {
                    console.error("SMOKE FAIL: credits panel or reset button state"); return;
                }
                codexReset.triggered();
                root.step = 13;
            } else if (root.step === 13) {
                const dialog = input.findChild(widget.dashboardView, "reset-confirm-dialog");
                const confirm = input.findChild(widget.dashboardView, "reset-confirm-button");
                if (widget.confirmResetProviderId !== "codex" || !dialog || !dialog.visible || !confirm || !confirm.actionEnabled) {
                    console.error("SMOKE FAIL: reset confirmation did not open"); return;
                }
                confirm.triggered();
                root.step = 14;
            } else if (root.step === 14 && widget.resettingProviderId === "" && dashCard.items.length > 0) {
                if (!widget.lastResetResult || widget.lastResetResult.result !== "reset"
                    || widget.resetResultText(widget.lastResetResult).length === 0) {
                    console.error("SMOKE FAIL: reset result " + JSON.stringify(widget.lastResetResult)); return;
                }
                // The bar widget publishes a snapshot that the DankDash card reads.
                if (dashCard.items.length === 0 || dashCard.items[0].id !== "claude" || dashCard.rows < 2) {
                    console.error("SMOKE FAIL: dash card did not read the widget snapshot " + JSON.stringify(dashCard.snapshot)); return;
                }
                // Shrink the card to the smallest height that still lists every
                // provider; the next tick checks the rows once they are laid out.
                const listed = dashCard.snapshot.items.length;
                let h = dashCard.height;
                while (h > 1 && dashCard.rows >= listed)
                    dashCard.height = --h;
                dashCard.height = h + 1;
                root.step = 15;
            } else if (root.step === 15) {
                // With the theme's bar height and spacing, every row still fits.
                // The offscreen window never polishes, so lay the columns out first.
                const layout = item => { for (const c of item.children) layout(c); if (typeof item.forceLayout === "function") item.forceLayout(); };
                layout(dashCard);
                // Content leaves (not the full-size card background) must keep the
                // same margin at the bottom as the card's padding at the top.
                const leaves = [];
                const collect = item => {
                    if (!item.visible) return;
                    const shown = Array.from(item.children).filter(c => c.visible);
                    if (shown.length === 0 && item.height > 0 && item.height < dashCard.height) leaves.push(item);
                    shown.forEach(collect);
                };
                collect(dashCard);
                const top = Math.min(...leaves.map(l => l.mapToItem(dashCard, 0, 0).y));
                const bottom = Math.max(...leaves.map(l => l.mapToItem(dashCard, 0, l.height).y));
                if (dashCard.items.length !== dashCard.snapshot.items.length || bottom > dashCard.height - top + 0.5) {
                    console.error("SMOKE FAIL: dash card rows overflow at height " + dashCard.height + ": " + bottom + " > " + (dashCard.height - top)); return;
                }
                dashCard.height = 300;
                widget.confirmResetProviderId = "";
                // Issue #96: a snapshot older than two refresh intervals fades
                // its pill and says so in the tooltip, and a backoff names the
                // next request on the card.
                const old = new Date(Date.now() - widget.refreshIntervalMs * 3).toISOString();
                const retry = new Date(Date.now() + 600000).toISOString();
                widget.pillProviders = "claude,codex";
                widget.barWindowOverrides = "";
                widget.providers = [
                    {provider: "claude", usage: {primary: {usedPercent: 50}, updatedAt: old, retryAt: retry, retryReason: "rate_limited"}},
                    {provider: "codex", usage: {primary: {usedPercent: 50}, updatedAt: new Date().toISOString()}}];
                root.step = 16;
            } else if (root.step === 16) {
                const stale = input.findChild(hPill.item, "pill-percent-claude");
                const live = input.findChild(hPill.item, "pill-percent-codex");
                const backoff = input.findChild(widget.dashboardView, "provider-backoff-claude");
                const quiet = input.findChild(widget.dashboardView, "provider-backoff-codex");
                const tooltip = widget.pillTooltipText();
                const retry = widget.providers[0].usage.retryAt;
                const time = Qt.formatDateTime(new Date(widget.providerRetryAtMs(widget.providers[0])), "hh:mm");
                if (!stale || !live || !(stale.color.a < 0.5) || live.color.a !== 1
                    || !widget.providerIsStale(widget.providers[0]) || widget.providerIsStale(widget.providers[1])
                    || tooltip.indexOf("stale since " + widget.providerUpdatedLabel(widget.providers[0])) < 0
                    || tooltip.indexOf("Rate limited · next try " + time) < 0
                    || tooltip.split("stale since").length !== 2
                    || !backoff || !backoff.visible || backoff.text !== "· Rate limited · next try " + time
                    || !quiet || quiet.visible
                    || widget.providerBackoffText({usage: {retryAt: new Date(Date.now() - 1000).toISOString()}}) !== ""
                    || widget.providerBackoffText({usage: {retryAt: retry, retryReason: "server_error"}}) !== "Endpoint failing · next try " + time) {
                    console.error("SMOKE FAIL: stale pill or backoff notice: " + tooltip + " / " + (backoff ? backoff.text : "none")); return;
                }
                // A weekly window that ran out headlines the bar and the card
                // while the idle 5 hour window still has room; the primary
                // window keeps driving sorting and history.
                widget.providers = [{provider: "codex", usage: {
                    primary: {usedPercent: 0, windowMinutes: 300},
                    secondary: {usedPercent: 100, windowMinutes: 10080}}}];
                root.step = 17;
            } else if (root.step === 17) {
                const blocked = widget.providers[0];
                const pillText = input.findChild(hPill.item, "pill-percent-codex");
                const header = input.findChild(widget.dashboardView, "provider-percent-codex");
                const headerText = header ? header.children.filter(item => item.visible && item.text !== undefined).map(item => item.text).join("") : "";
                if (widget.pillPercentFor(blocked) !== 100 || widget.headlinePercent(blocked) !== 100
                    || widget.providerPercent(blocked) !== 0 || widget.primaryUsageWindow(blocked) !== blocked.usage.primary
                    || !pillText || pillText.text !== `${Math.round(widget.quotaDisplayPercent(100))}%`
                    || headerText !== widget.quotaPercentText(100)
                    || widget.notifyWindowsFor(blocked).length !== 1 || widget.notifyWindowsFor(blocked)[0] !== blocked.usage.secondary) {
                    console.error("SMOKE FAIL: exhausted window headline: " + (pillText ? pillText.text : "none") + " / " + headerText); return;
                }
                widget.barWindowOverrides = "codex:primary";
                if (widget.pillPercentFor(blocked) !== 0 || widget.headlinePercent(blocked) !== 100) {
                    console.error("SMOKE FAIL: explicit primary override must keep the primary window"); return;
                }
                widget.barWindowOverrides = "";
                // A prepaid balance shows its amount in the bar, the tooltip and
                // the card header instead of a 0%/100% stand-in.
                widget.providers = [{provider: "codex", usage: {
                    primary: {usedPercent: 0, isBalance: true, windowMinutes: null, resetsAt: null, resetDescription: "Balance", displayValue: "¥9.34"},
                    secondary: {usedPercent: 0, windowMinutes: null, resetsAt: null, resetDescription: "Today", displayValue: "3 requests"}}}];
                root.step = 18;
            } else if (root.step === 18) {
                const wallet = widget.providers[0];
                const pillText = input.findChild(hPill.item, "pill-percent-codex");
                const header = input.findChild(widget.dashboardView, "provider-percent-codex");
                const headerText = header ? header.children.filter(item => item.visible && item.text !== undefined).map(item => item.text).join("") : "";
                const note = {usedPercent: 0, windowMinutes: null, resetsAt: null, resetDescription: "Balance", displayValue: "Unlimited"};
                if (!pillText || pillText.text !== "¥9.34" || headerText !== "¥9.34"
                    || widget.pillTooltipText().indexOf("¥9.34") < 0
                    || widget.isBalanceWindow(note) || widget.pillWindowText(note) !== `${Math.round(widget.quotaDisplayPercent(0))}%`
                    || widget.isBalanceWindow({isBalance: true, displayValue: ""}) || widget.isBalanceWindow(null)
                    || widget.pillWindowText(wallet.usage.primary) !== "¥9.34") {
                    console.error("SMOKE FAIL: balance pill: " + (pillText ? pillText.text : "none") + " / " + headerText); return;
                }
                widget.barWindowOverrides = "codex:primary+secondary";
                const balanceRow = input.findChild(hPill.item, "pill-window-codex-0");
                const balanceText = balanceRow ? balanceRow.children.filter(item => item.visible && item.text).map(item => item.text).join(" ") : "";
                widget.barWindowOverrides = "";
                if (balanceText.indexOf("¥9.34") < 0) {
                    console.error("SMOKE FAIL: multi-window balance pill: " + balanceText); return;
                }
                // Antigravity account windows: every row shows the percentage and
                // the reset countdown, never the server's English sentence.
                const soon = new Date(Date.now() + 3 * 3600000 + 120000).toISOString();
                widget.showRemainingQuota = false;
                widget.allExpanded = true;
                widget.providers = [{provider: "antigravity", usage: {primary: {usedPercent: 60, windowMinutes: 10080, resetsAt: soon}},
                    accounts: [
                        {install: "AppA", email: "a@example.com", windows: [
                            {name: "Gemini Models (Weekly)", usedPercent: 60, windowMinutes: 10080, resetsAt: soon, description: null},
                            {name: "Claude & OpenAI Models (Weekly)", usedPercent: 10, windowMinutes: 10080, resetsAt: soon, description: "You have used some of your weekly limit, it will fully refresh in 3 hours."}]},
                        {install: "AppB", email: "b@example.com", windows: [
                            {name: "Gemini Models", usedPercent: 5, windowMinutes: null, resetsAt: null, description: null}]}]}];
                root.step = 19;
            } else if (root.step === 19) {
                const timed = input.findChild(widget.dashboardView, "account-window-AppA-0");
                const described = input.findChild(widget.dashboardView, "account-window-AppA-1");
                const untimed = input.findChild(widget.dashboardView, "account-window-AppB-0");
                const reset = widget.formatTimeUntil(widget.providers[0].accounts[0].windows[0].resetsAt);
                if (!timed || !described || !untimed || reset.length === 0
                    || timed.aside !== widget.quotaPercentText(60) + " · " + reset
                    || described.aside !== widget.quotaPercentText(10) + " · " + reset
                    || untimed.aside !== widget.quotaPercentText(5)) {
                    console.error("SMOKE FAIL: Antigravity account window aside: " + [timed, described, untimed].map(item => item ? item.aside : "none").join(" | ")); return;
                }
                widget.allExpanded = false;
                widget.providers = [{provider: "codex", usage: {primary: {usedPercent: 25}}}];
                // Settings page: every stored key has a control in a foldable
                // group, folded groups summarise their state, and the live
                // preview follows the bar settings.
                settings.resetToDefaults();
                settings.selectedIds = ["codex", "claude", "deepseek"];
                settings.saveValue("providerSelection", "codex,claude,deepseek");
                settings.pillIds = ["codex", "claude", "deepseek"];
                settings.saveValue("pillProviders", "codex,claude,deepseek");
                settings.saveValue("pillMode", "custom");
                settings.setAllGroupsExpanded(true);
                root.step = 20;
            } else if (root.step === 20) {
                const unreachable = Object.keys(settings.settingDefaults)
                    .filter(key => ["pinnedProviders", "pillProviders", "claudeProfiles", "antigravityAccounts"].indexOf(key) < 0)
                    .filter(key => !input.findChild(settings, "setting-" + key));
                const groups = settings.groupIds.filter(id => !input.findChild(settings, "settings-group-" + id));
                if (unreachable.length > 0 || groups.length > 0 || !settings.allGroupsExpanded) {
                    console.error("SMOKE FAIL: settings controls or groups missing: " + unreachable.concat(groups).join(",")); return;
                }
                const preview = input.findChild(settings, "settings-preview");
                const claudeEntry = input.findChild(preview, "preview-entry-claude");
                const deepseekEntry = input.findChild(preview, "preview-entry-deepseek");
                // QML child lists are not JS arrays; copy before walking them.
                const numbers = item => item ? Array.from(item.children).reduce((all, row) => all.concat(Array.from(row.children || [])), [])
                    .filter(t => t.objectName === "preview-number").map(t => t.text) : [];
                if (!preview || preview.entries.join(",") !== "codex,claude,deepseek" || !claudeEntry
                    || numbers(deepseekEntry).join() !== "¥9.34" || numbers(claudeEntry).join() !== "67%") {
                    console.error("SMOKE FAIL: preview entries: " + (preview ? preview.entries : "none") + " " + numbers(claudeEntry) + " " + numbers(deepseekEntry)); return;
                }
                settings.setBarChoice("claude", "primary+secondary");
                input.findChild(settings, "setting-pillResetMode").picked("compact");
                input.findChild(settings, "setting-showRemainingQuota").toggled(true);
                input.findChild(settings, "setting-pillShowNames").toggled(false);
                root.step = 21;
            } else if (root.step === 21) {
                const preview = input.findChild(settings, "settings-preview");
                const claudeEntry = input.findChild(preview, "preview-entry-claude");
                const previewValues = Array.from(claudeEntry.children).reduce((all, row) => all.concat(Array.from(row.children || [])), [])
                    .filter(t => t.objectName === "preview-number");
                const numbers = previewValues.map(t => t.text);
                const tooltip = input.findChild(preview, "preview-tooltip");
                // The page itself is hidden in this scene, so visibility is checked
                // through the conditions the items bind to.
                if (previewValues.map(v => v.countdown).join() !== "2h55m,6d22h") {
                    console.error("SMOKE FAIL: countdown preview"); return;
                }
                if (numbers.join(",") !== "33%,19%" || preview.names || preview.tooltip !== true || !tooltip
                    || settings.previewTooltipText().indexOf("Claude · " + settings.t("window.session", "Session")) < 0) {
                    console.error("SMOKE FAIL: preview did not follow the bar settings: " + numbers + " / " + settings.previewTooltipText()); return;
                }
                // Folded groups summarise their state; the search narrows the grid.
                settings.setAllGroupsExpanded(false);
                const summary = input.findChild(settings, "settings-group-summary-bar");
                const notify = input.findChild(settings, "settings-group-summary-notifications");
                settings.providerQuery = "deeps";
                const matches = settings.allProviders.filter(p => settings.providerMatches(p)).map(p => p.id);
                settings.providerQuery = "";
                if (settings.allGroupsExpanded || settings.isGroupExpanded("bar") || !summary
                    || summary.text.indexOf(settings.t("settings.option.custom", "Custom")) !== 0
                    || summary.text.indexOf(settings.t("settings.summary.in_bar", "", {count: 3})) < 0
                    || !notify || notify.text.indexOf("85%") < 0 || matches.join(",") !== "deepseek") {
                    console.error("SMOKE FAIL: group summaries or provider search: " + (summary ? summary.text : "none") + " / " + matches); return;
                }
                settings.resetToDefaults();
                // Provider detection, from the header magnifier and from the
                // settings Providers group.
                widget.detectProvidersOpen = true;
                input.findChild(settings, "settings-detect-panel").scan();
                root.step = 22;
            } else if (root.step === 22) {
                const dialog = input.findChild(widget.dashboardView, "detect-providers-dialog");
                const panel = input.findChild(widget.dashboardView, "dashboard-detect-panel");
                const header = input.findChild(widget.dashboardView, "header-detect-providers");
                const own = input.findChild(settings, "settings-detect-panel");
                const ids = rows => rows.map(row => row.id).join(",");
                if (!dialog || !dialog.visible || !header || !header.active || !panel || panel.phase !== "results"
                    || panel.picked.indexOf("deepseek") < 0 || panel.picked.indexOf("vertexai") >= 0
                    || ids(panel.result.possible) !== "vertexai"
                    || !input.findChild(dialog, "detect-row-deepseek") || !input.findChild(dialog, "detect-row-vertexai")
                    || panel.evidenceText(panel.result.possible[0]).indexOf("gcloud") !== 0
                    || !own || own.phase !== "results" || own.picked.join(",") !== "deepseek" || ids(own.result.tracked) !== "codex") {
                    console.error("SMOKE FAIL: provider detection results: " + (panel ? panel.phase + " " + panel.picked : "none")
                        + " / " + (own ? own.phase + " " + own.picked : "none")); return;
                }
                panel.apply();
                own.toggle("vertexai");
                own.apply();
                root.step = 23;
            } else if (root.step === 23) {
                // Two ticks after tracking: the selection is saved and the sheet,
                // which closes itself shortly after tracking, is gone.
                root.step = 24;
            } else if (root.step === 24 && !widget.isLoading) {
                const panel = input.findChild(widget.dashboardView, "dashboard-detect-panel");
                if (widget.selectedProviders.indexOf("deepseek") < 0 || panel.phase !== "applied" || widget.detectProvidersOpen
                    || settings.selectedIds.join(",") !== "codex,claude,copilot,deepseek,vertexai"
                    || service.data.providerSelection.split(",").indexOf("vertexai") < 0) {
                    console.error("SMOKE FAIL: detected providers were not tracked: " + widget.selectedProviders + " / "
                        + settings.selectedIds + " / open " + widget.detectProvidersOpen); return;
                }
                // The status line bridge command points at this install, quoted.
                const bridge = input.findChild(settings, "claude-statusline-command");
                if (!bridge || bridge.text !== "'" + Quickshell.env("AIOC_TEST_PLUGIN_DIR") + "/providers/claude-statusline-bridge'"
                    || !input.findChild(settings, "claude-statusline-copy")) {
                    console.error("SMOKE FAIL: status line bridge command: " + (bridge ? bridge.text : "none")); return;
                }
                // Herdr counts agents: its windows are plain readings with
                // translated labels, and its expanded card lists the agents
                // the adapter carries in `.herdr`, most urgent first.
                const window = (label, value) => ({usedPercent: 0, hasLimit: false, windowMinutes: null, resetsAt: null, resetDescription: label, displayValue: value});
                widget.providers = [{provider: "herdr", source: "herdr-local",
                    usage: {identity: {providerID: "herdr"}, primary: window("Working agents", "1/2"),
                        secondary: window("Needs you", "1"), tertiary: window("Live terminals", "3")},
                    herdr: {running: true, cores: ["default"], counts: {working: 1, blocked: 1, error: 0, done: 0, idle: 0, agents: 2, live: 3},
                        agents: [{address: "t2", core: "default", name: null, app: "codex", state: "blocked", kind: "permission",
                                  where: null, cwd: "/work/a", parent: "t1", since: Date.now() - 120000, turn: 0},
                                 {address: "t1", core: "default", name: "impl", app: "claude-code", state: "working", kind: null,
                                  where: "a / Claude Code", cwd: "/work/a", parent: null, since: Date.now(), turn: 1}]}}];
                widget.allExpanded = true;
                root.step = 25;
            } else if (root.step === 25) {
                const herdrPanel = input.findChild(widget.dashboardView, "herdr-details-herdr");
                const blocked = input.findChild(widget.dashboardView, "herdr-agent-t2");
                const working = input.findChild(widget.dashboardView, "herdr-agent-t1");
                if (!herdrPanel || !herdrPanel.visible || herdrPanel.agents.length !== 2 || !blocked || !working
                    || herdrPanel.stateLabel(herdrPanel.agents[0]) !== "Needs you · permission"
                    || herdrPanel.stateLabel({state: "thinking"}) !== "Idle"
                    || !blocked.children.find(item => item.text === "sub-agent of t1 · " + widget.compactPath("/work/a"))
                    || !working.children.find(item => item.text === "a / Claude Code")
                    || widget.pillText(widget.providers[0]) !== "1/2"
                    || widget.windowLabel(widget.providers[0].usage.secondary) !== "Needs you"
                    || widget.windowLabel({resetDescription: "Core stopped"}) !== "Core stopped"
                    || widget.providerName("herdr") !== "Herdr" || widget.providerName("t3code") !== "T3 Code"
                    || widget.providerKinds("t3").join(",") !== "agent" || widget.providerKinds("herdr-app").join(",") !== "agent"
                    || widget.notificationProviderId("t3-code") !== "t3code" || widget.notificationProviderId("herdr-core") !== "herdr"
                    || widget.availableProviderOptions.indexOf("t3code") < 0 || widget.availableProviderOptions.indexOf("herdr") < 0
                    || settings.allProviders.find(p => p.id === "t3code") === undefined
                    || settings.allProviders.find(p => p.id === "herdr") === undefined
                    || settings.previewUsage("herdr").primary.displayValue !== "2/3") {
                    console.error("SMOKE FAIL: Herdr agents panel, T3 Code and Herdr identity: "
                        + JSON.stringify({panel: !!herdrPanel, visible: herdrPanel && herdrPanel.visible, blocked: !!blocked, working: !!working})); return;
                }
                // Goose and Factory Droid: local agent analytics with their
                // aliases, kinds, picker entries, preview readings and the
                // usage page Droid itself links to.
                if (widget.providerName("goose") !== "Goose" || widget.providerName("droid") !== "Factory Droid"
                    || widget.providerKinds("goose-cli").join(",") !== "agent" || widget.providerKinds("factory").join(",") !== "agent"
                    || widget.notificationProviderId("goose-cli") !== "goose" || widget.notificationProviderId("factory-droid") !== "droid"
                    || widget.availableProviderOptions.indexOf("goose") < 0 || widget.availableProviderOptions.indexOf("droid") < 0
                    || widget.providerConsoleUrl("droid", "") !== "https://app.factory.ai/settings/usage"
                    || widget.providerConsoleUrl("goose", "") !== ""
                    || settings.allProviders.find(p => p.id === "goose") === undefined
                    || settings.allProviders.find(p => p.id === "droid") === undefined
                    || settings.providerKind("droid") !== "agent"
                    || settings.previewUsage("goose").primary.displayValue !== "$0.96"
                    || settings.previewUsage("droid").primary.displayValue !== "$2.75") {
                    console.error("SMOKE FAIL: Goose and Factory Droid identity"); return;
                }
                // Tracking refreshed with the fixture's profile environment gone;
                // put a Codex card back for the IPC focus check below.
                widget.providers = [{provider: "codex", usage: {primary: {usedPercent: 25, windowMinutes: 300}}}];
                settings.resetToDefaults();
                if (root.pointerTest) {
                    widget.usageHistory = {codex: [1, 12, 8, 14, 23, 18]};
                    widget.focusedProviderId = "codex";
                    scene.visible = true;
                }
                root.step = 26;
            } else if (root.step === 26) {
                if (root.pointerTest) {
                    const canvas = input.findChild(widget.dashboardView, "history-codex-canvas");
                    const chart = input.findChild(widget.dashboardView, "history-codex");
                    if (!canvas || !chart || !chart.visible || chart.width <= 0) {
                        console.error("SMOKE FAIL: missing visible history chart"); return;
                    }
                    canvas.painted.connect(() => root.chartPaints++);
                    chart.reveal = 0;
                    replay.target = chart;
                    replay.start();
                }
                root.step = 27;
            } else if (root.step === 27) {
                if (root.pointerTest && (replay.target.reveal !== 1 || root.chartPaints < 1 || root.chartPaints > 5)) {
                    console.error("SMOKE FAIL: history reveal paints", root.chartPaints); return;
                }
                scene.visible = false;
                console.warn("FULL_UI_SMOKE_OK", "chart paints", root.chartPaints);
                root.step = 28;
            }
        }
    }
}
QML
# No provider keys, real user settings, session bus or external HTTP in this fixture.
env -i HOME="$TMP/home" PATH="$TMP/bin:$PATH" LANG=en_US.UTF-8 AIOC_TEST_PLUGIN_DIR="$TMP/plugin" \
    AIOC_TEST_POINTER="${AIOC_TEST_POINTER:-0}" \
    XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" \
    WAYLAND_DISPLAY="$WAYLAND_DISPLAY" QT_QPA_PLATFORM=wayland \
    QML_XHR_ALLOW_FILE_READ=1 QML_IMPORT_PATH="$IMPORTS" \
    timeout 50 qs --no-color -p "$TMP/shell.qml" > "$TMP/log" 2>&1 &
pid=$!
for _ in {1..430}; do
    grep -q 'FULL_UI_SMOKE_OK' "$TMP/log" && break
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.1
done
if ! grep -q 'FULL_UI_SMOKE_OK' "$TMP/log" || grep -Ei 'SMOKE FAIL|QtQuickTest::fail|TypeError|ReferenceError|binding loop|Failed to load configuration|Cannot assign|Unable to assign|Invalid property assignment|is not a type|i18n load failed|File name case mismatch|is deprecated and will be removed' "$TMP/log"; then
    printf '%s\n' "$(<"$TMP/log")" >&2
    exit 1
fi
# The same handler DMS exposes: `dms ipc call aiOverviewControl focus <id>`.
ipc() {
    # env -i also drops the locale; Qt warns on stdout for the resulting ASCII
    # locale, which would corrupt the exact IPC response asserted below.
    env -i HOME="$TMP/home" PATH="$PATH" LANG=C.UTF-8 LC_ALL=C.UTF-8 \
        WAYLAND_DISPLAY="$WAYLAND_DISPLAY" XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" \
        timeout 5 qs ipc -p "$TMP/shell.qml" call aiOverviewControl "$@" 2>&1
}
if [[ "$(ipc focus nope)" != UNKNOWN_PROVIDER || "$(ipc focus codex)" != PROVIDER_FOCUSED ]]; then
    printf 'IPC focus failed: %s / %s\n' "$(ipc focus nope)" "$(ipc focus codex)" >&2
    exit 1
fi
echo 'OK: full widget, pills (names/compact), dashboard alignment, settings/window and currency bindings'
echo 'OK: notification click IPC focuses a provider without toggling an open popout'
if [[ "${AIOC_TEST_POINTER:-0}" == 1 ]]; then
    echo 'OK: fast pointer drag reorders pinned cards without scrolling the page'
fi
