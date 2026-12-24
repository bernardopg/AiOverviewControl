import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.Common
import "plugin" as Plugin

ShellRoot {
    id: suite
    property string stage: "offline"
    property int index: 0
    property int shots: 0
    readonly property var ids: ["codex", "claude", "antigravity", "pi"]
    readonly property string base: Quickshell.env("AIOC_ROOT")
    function check(value, reason) {
        if (!value) {
            console.error("PROVIDER_FAIL", stage, index, reason);
            Qt.quit();
            throw new Error(reason);
        }
    }
    function capture(name) {
        check(frame.grabToImage(result => {
            check(result.saveToFile(Quickshell.env("AIOC_SHOTS") + "/" + name + ".png"), "save " + name);
            shots++;
        }), "capture " + name);
    }
    function row(id) { return widget.providers.find(p => p.provider === id); }
    QtObject {
        id: service
        property var availablePlugins: ({})
        signal pluginDataChanged(string pluginId)
        function getPluginPath(id) { return suite.base + "/plugin"; }
        function loadPluginData(id, key, fallback) { return SettingsData.getPluginSetting(id, key, fallback); }
        function getPluginVariants(id) { return []; }
    }
    QtObject { id: host; property bool shouldBeVisible: true }
    readonly property var widget: controller.item
    Loader {
        id: controller
        active: !!SettingsData.pluginSettings.aiOverviewControl
        sourceComponent: Plugin.AiOverviewControlWidget {
            pluginId: "aiOverviewControl"
            pluginService: service
            pluginData: SettingsData.pluginSettings.aiOverviewControl
        }
    }
    TestCase { id: input; when: false; parent: scene.contentItem }
    FloatingWindow {
        id: scene
        visible: true
        implicitWidth: 900
        implicitHeight: 850
        Rectangle {
            id: frame
            anchors.fill: parent
            color: Theme.surface
            Loader { id: horizontal; x: 12; y: 8; sourceComponent: widget ? widget.horizontalBarPill : null }
            Loader { id: vertical; x: 12; y: 70; sourceComponent: widget ? widget.verticalBarPill : null }
            Loader {
                id: dashboard
                x: Math.max(84, vertical.x + vertical.implicitWidth + 12); y: 54; width: parent.width - x - 8; height: parent.height - y
                sourceComponent: widget ? widget.popoutContent : null
                onLoaded: item.parentPopout = host
            }
        }
    }
    Plugin.AiOverviewDashCard { id: dash; live: true; width: 360; height: 400 }
    Process {
        id: prepare
        command: ["bash", suite.base + "/prepare"]
        onExited: code => {
            suite.check(code === 0, "prepare");
            suite.stage = "retry";
        }
    }
    Timer {
        interval: 90000
        running: true
        onTriggered: suite.check(false, "timeout")
    }
    Timer {
        interval: 750
        running: true
        repeat: true
        onTriggered: {
            if (!widget || widget.isLoading || !widget.binaryReady || widget.retryingProviderId) return;
            const stage = suite.stage;
            const id = suite.ids[suite.index];
            if (stage === "offline") {
                suite.check(widget.providers.length === 4 && widget.hasError, "missing accounts " + widget.errorProviders.map(p => p.provider));
                for (const id of suite.ids)
                    suite.check(suite.row(id).error && !suite.row(id).usage, "unavailable " + id);
                suite.capture("unavailable");
                suite.stage = "preparing";
                prepare.running = true;
            } else if (stage === "retry") {
                const button = input.findChild(dashboard.item, "provider-retry-" + id);
                suite.check(button && button.visible, "retry badge " + id);
                const scroll = input.findChild(dashboard.item, "provider-dashboard-scroll");
                const y = button.mapToItem(scroll.contentItem, 0, 0).y;
                scroll.contentY = Math.max(0, Math.min(y - 100, scroll.contentHeight - scroll.height));
                // Let the Flickable settle before QtTest maps the click to
                // window coordinates on short headless displays.
                suite.stage = "click";
            } else if (stage === "click") {
                const button = input.findChild(dashboard.item, "provider-retry-" + id);
                const scroll = input.findChild(dashboard.item, "provider-dashboard-scroll");
                const center = button.mapToItem(scroll, button.width / 2, button.height / 2);
                suite.check(center.y > 0 && center.y < scroll.height, "outside viewport " + id + " " + center.y);
                const point = button.mapToItem(frame, button.width / 2, button.height / 2);
                suite.check(point.y > 0 && point.y < frame.height, "retry below window " + id);
                input.mouseClick(button, button.width / 2, button.height / 2);
                suite.stage = "recovered";
            } else if (stage === "recovered") {
                suite.check(!suite.row(id).error && widget.successfulProviders.length === suite.index + 1, "retry failed " + id);
                suite.check(!widget.hasError, "stale global error after " + id);
                const remaining = suite.ids.length - suite.index - 1;
                suite.check(widget.errorProviders.length === remaining
                    && (!remaining || widget.errorMessage.includes(String(remaining))), "pending errors " + id);
                suite.index++;
                suite.stage = suite.index === suite.ids.length ? "telemetry" : "retry";
            } else if (stage === "telemetry") {
                if (!widget.codexStats || !widget.piStats) return;
                suite.check(!widget.errorMessage, "stale error count");
                widget.refresh();
                suite.stage = "refresh";
            } else if (stage === "refresh") {
                suite.check(widget.successfulProviders.length === 4, "recovery " + widget.errorProviders.map(p => p.provider + "/" + p.error.kind));

                const codex = suite.row("codex"), claude = suite.row("claude"), ag = suite.row("antigravity"), pi = suite.row("pi");
                suite.check(codex.source === "codex-app-server-cache" && codex.usage.loginMethod === "plus"
                    && codex.usage.primary.usedPercent === 31 && codex.usage.secondary.usedPercent === 64
                    && codex.credits.balance === 2 && widget.providerConsoleUrl("codex","") === "https://chatgpt.com/codex/settings/usage", "ChatGPT Plus");
                suite.check(widget.codexStats && widget.codexStats.today.tokens === 170 && widget.codexStats.today.cost === null, "codex telemetry");
                suite.check(claude.usage.primary.usedPercent === 42 && claude.usage.secondary.usedPercent === 53
                    && claude.analytics.weekTokens === 900, "Claude windows and transcript");
                suite.check(ag.usage.identity.accountEmail === "work@example.invalid"
                    && ag.accounts[1].email === "personal@example.invalid"
                    && ag.accounts.length === 3 && ag.accounts[1].windows[0].usedPercent === 10 && ag.accounts[0].plan === "Google AI Pro"
                    && ag.accounts[0].windows[0].usedPercent === 75, "Antigravity account");
                // One account signed in twice is one account with its real use.
                suite.check(ag.accounts[2].email === "shared@example.invalid" && ag.accountErrors.length === 0
                    && ag.accounts[2].windows.map(w => w.usedPercent).join() === "9,47,50", "Antigravity unified account " + JSON.stringify(ag.accounts[2].windows));
                suite.check(widget.piStats && widget.piStats.today.tokens === 3500 && widget.piStats.today.cost === 0.75
                    && pi.usage.primary.displayValue === "$0.75 · 3.5K tok", "pi telemetry");
                suite.index = 0;
                suite.stage = "pill";
            } else if (stage === "pill") {
                const p = suite.row(id);
                const h = input.findChild(horizontal.item, "pill-percent-" + id);
                const v = input.findChild(vertical.item, "pill-vertical-entry-" + id);
                suite.check(h && h.visible && h.text === widget.pillText(p) && v && v.visible, "pills " + id);
                const reading = Array.from(v.children).find(c => c.vertical === true);
                suite.check(reading && reading.text === h.text && reading.countdown === h.countdown, "vertical " + id);
                const expected = {codex:"31%", claude:"42%", antigravity:"75%", pi:"$0.75 · 3.5K tok"};
                suite.check(h.text === expected[id], "reading " + id);
                if (id === "codex") {
                    const reset = input.findChild(dashboard.item, "provider-reset-codex");
                    suite.check(h.timed && reset && reset.visible, "codex countdown and credits");
                }
                if (id === "pi") suite.check(!h.timed && h.text.includes("3.5K"), "pi plain reading");
                suite.check(input.findChild(dashboard.item, "provider-header-" + id), "card " + id);
                widget.focusProvider(id);
                suite.stage = "details";
            } else if (stage === "details") {
                suite.check(widget.focusedProviderId === id && !suite.row(id).error, "focus " + id);
                const details = id === "claude" ? "claude-details-claude"
                    : id === "antigravity" ? "provider-account-antigravity-2" : "telemetry-" + id;
                const panel = input.findChild(dashboard.item, details);
                suite.check(panel && panel.visible && panel.height > 0, "expanded " + id);
                if (id === "antigravity") {
                    const weekly = input.findChild(dashboard.item, "account-window-CLI keyring-1");
                    suite.check(weekly && /^47% · \S/.test(weekly.aside), "weekly row " + (weekly ? weekly.aside : "none"));
                }
                suite.capture(id);
                suite.index++;
                suite.stage = suite.index === suite.ids.length ? "snapshot" : "pill";
            } else if (stage === "snapshot" && suite.shots === 5 && dash.snapshot && dash.snapshot.items.length === 4 && !dash.snapshot.items.some(p => p.error)) {
                for (const id of suite.ids) {
                    const item = dash.snapshot.items.find(p => p.id === id);
                    suite.check(item && (id === "pi" ? item.balance === "$0.75 · 3.5K tok" : item.percent === ({codex:31, claude:42, antigravity:75})[id]), "snapshot " + id);
                }
                console.warn("PROVIDERS_OK", suite.ids.join(","));
                Qt.quit();
            }
        }
    }
}
