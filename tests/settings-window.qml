import QtQuick
import QtTest
import qs.Common
import Quickshell
import "plugin" as Plugin

ShellRoot {
    id: suite
    property int step: 0
    property int shots: 0
    property var samples: []
    property double started: 0
    readonly property var locales: ["en_US", "pt_BR", "de_DE", "es_ES", "zh_CN"]
    readonly property var page: win.page
    readonly property string output: Quickshell.env("AIOC_CAPTURE_DIR")
    function find(name) { return input.findChild(win.contentItem, name); }
    function check(ok, message) {
        if (!ok) {
            console.error("E2E FAIL", step, message);
            Qt.quit();
            throw new Error(message);
        }
    }
    function click(item) {
        check(item && item.visible && item.width > 0 && item.height > 0, "missing control");
        input.mouseClick(item, item.width - 24, item.height / 2);
    }
    // QtTest events have no compositor input serial for an xdg_popup grab.
    function openMenu(control) {
        if (control.popupGrabsFocus !== undefined) control.popupGrabsFocus = false;
        click(control);
    }
    function choose(control, index) {
        check(control.menuOpen, "menu did not open");
        const loader = Array.from(control.children).find(c => c.item && c.item.menuY !== undefined);
        check(loader, "missing menu surface");
        const menu = loader.item;
        input.mouseClick(menu.contentItem, menu.menuX + 35, menu.menuY + control.menuPadding + index * (control.menuItemHeight + control.menuSpacing) + control.menuItemHeight / 2);
    }
    function capture(name, after) {
        const frame = find("settings-frame");
        check(frame.grabToImage(result => {
            check(result.saveToFile(output + "/" + name + ".png"), "capture failed");
            shots++;
            if (after) after();
        }), "capture unavailable");
    }
    // Every entry must change its own stored preference before reset is allowed.
    // Columns: group, key, expected value, dropdown row (-1 for clicks), optional control.
    readonly property var cases: [
        ["general", "languageOverride", "en_US", 1],
        ["general", "refreshInterval", "60000", 0],
        ["bar", "pillMode", "custom", 1],
        ["bar", "pillProviders", "claude", -1, "pill-provider-codex"],
        ["bar", "pillShowNames", "false"],
        ["bar", "pillCompact", "false"],
        ["bar", "showRemainingQuota", "true"],
        ["bar", "pillResetMode", "progress", 2],
        ["bar", "pillTooltip", "false"],
        ["bar", "barWindowOverrides", "codex:primary,claude:all", 1, "bar-window-codex"],
        ["dashboard", "densityMode", "compact", 1],
        ["dashboard", "costCurrency", "EUR", 1],
        ["dashboard", "providerLogoColor", "", -1, "logo-color-theme"],
        ["dashboard", "showErrorProviders", "false"],
        ["dashboard", "showClaudeProjects", "false"],
        ["dashboard", "showAntigravityModelDetails", "true"],
        ["dashboard", "openrouterView", "key-balance", 1],
        ["notifications", "notifyThreshold", "75", 0],
        ["notifications", "notifyWindowScope", "all", 1],
        ["notifications", "notifyCooldownMinutes", "60", 1],
        ["notifications", "notifyThresholds", "codex:75"],
        ["notifications", "quotaNotifications", "false"],
        ["providers", "pinnedProviders", "codex", -1, "provider-pin-codex"],
        ["providers", "providerSelection", "codex,claude,deepseek,t3code,copilot", -1, "provider-chip-copilot"],
        ["profiles", "claudeProfiles", "claude-work", -1, "claude-profile-add"],
        ["antigravityAccounts", "antigravityAccounts", "antigravity-work", -1, "antigravity-account-add"],
        ["data", "historyRetention", "500", 0]
    ]
    property int index: 0
    property int phase: 0
    property var verified: ({})
    function reveal(name) {
        const control = find(name);
        check(control && control.visible, "hidden " + name);
        const scroll = find("settings-scroll");
        const y = control.mapToItem(scroll.contentItem, 0, 0).y;
        scroll.contentY = Math.max(0, Math.min(y - 100, scroll.contentHeight - scroll.height));
        return control;
    }
    function exercise() {
        if (index === cases.length) {
            const keys = Object.keys(page.settingDefaults);
            for (const key of keys) check(verified[key], "untested preference " + key);
            samples.sort((a,b) => a-b);
            check(samples.length > 0, "no frame samples");
            console.warn("SETTINGS_E2E_OK", "preferences", Object.keys(verified).length + "/" + keys.length,
                "frames", samples.length, "p95_ms", samples[Math.ceil(samples.length * 0.95) - 1].toFixed(2),
                "max_ms", samples[samples.length - 1].toFixed(2), "over_16.67_ms", samples.filter(t => t > 1000/60).length);
            Qt.quit();
            return;
        }
        const row = cases[index];
        const key = row[1];
        const name = row[4] || "setting-" + key;
        if (phase === 0) {
            page.category = row[0];
            check(page.loadValue(key, page.settingDefaults[key]) !== row[2], "unchanged fixture " + key);
            phase++;
        } else if (phase === 1) {
            const control = reveal(name);
            if (key === "claudeProfiles") {
                find("claude-profile-id").text = row[2];
                find("claude-profile-name").text = "Work";
                find("claude-profile-dir").text = "/tmp/fixture";
            } else if (key === "antigravityAccounts") {
                find("antigravity-account-id").text = row[2];
                find("antigravity-account-email").text = "work@example.invalid";
            }
            if (row[3] >= 0) openMenu(control);
            else if (key === "notifyThresholds") {
                click(control);
                for (const ch of row[2]) input.keyClick(ch);
                input.keyClick(Qt.Key_Return);
            } else click(control);
            phase = row[3] >= 0 ? 2 : 3;
        } else if (phase === 2) {
            choose(find(name), row[3]);
            phase++;
        } else {
            const value = service.data[key];
            if (key === "claudeProfiles" || key === "antigravityAccounts")
                check(value && JSON.parse(value)[row[2]], "missing account " + key);
            else check(value === row[2], key + " expected " + row[2] + " got " + value);
            if (key === "barWindowOverrides") {
                const entry = find("preview-entry-claude");
                const line = input.findChild(entry, "time-progress");
                check(line && line.visible && line.width > line.parent.width, "preview line skips the length tag");
            }
            verified[key] = true;
            index++;
            phase = 0;
            if (index === cases.length) page.category = "";
        }
    }
    QtObject {
        id: service
        readonly property var data: SettingsData.pluginSettings.aiOverviewControl || ({})
        property var availablePlugins: ({})
        signal pluginDataChanged(string pluginId)
        function getPluginPath(id) { return Quickshell.env("AIOC_TEST_PLUGIN_DIR"); }
        function getPluginVariants(id) { return []; }
        function loadPluginData(id, key, fallback) { return SettingsData.getPluginSetting(id, key, fallback); }
        function savePluginData(id, key, value) { SettingsData.setPluginSetting(id, key, value); }
    }
    Plugin.AiOverviewSettingsWindow { id: win; settingsService: service; visible: true }
    TestCase { id: input; when: false; parent: win.contentItem }
    FrameAnimation {
        running: win.visible && suite.step > 0 && suite.step <= 4
        onTriggered: if (Date.now() - suite.started < 230 && frameTime > 0)
            suite.samples.push(frameTime * 1000);
    }
    function restartCheck(n) {
        if (n === 0) {
            for (const row of cases) {
                const value = page.loadValue(row[1], undefined);
                if (row[1] === "claudeProfiles" || row[1] === "antigravityAccounts")
                    check(value && JSON.parse(value)[row[2]], "restart " + row[1]);
                else if (row[1] === "providerSelection")
                    check(value === row[2] + ",claude-work,antigravity-work", "restart tracked profiles");
                else check(value === row[2], "restart " + row[1]);
            }
            check(find("setting-pillResetMode").selected === "progress", "restored dropdown");
            check(find("setting-showRemainingQuota").checked, "restored toggle");
        }
        if (n < 2) click(reveal("settings-reset"));
        else {
            for (const key in page.settingDefaults)
                check(service.data[key] === page.settingDefaults[key], "reset " + key);
            check(find("setting-pillResetMode").currentValue === page.resetLabels[0], "dropdown reset");
            check(!find("setting-showRemainingQuota").checked, "toggle reset");
            console.warn("SETTINGS_RESTART_OK");
            Qt.quit();
        }
    }
    Timer {
        interval: 520
        running: true
        repeat: true
        onTriggered: {
            const n = suite.step++;
            if (Quickshell.env("AIOC_RESTART") === "1") {
                suite.restartCheck(n);
                return;
            }
            const page = win.page;
            const scroll = suite.find("settings-scroll");
            const search = suite.find("settings-search");
            const category = suite.find("settings-category");
            if (n < 4) {
                if (n === 0) Plugin.AiOverviewControlI18n.languageOverride = "en_US";
                suite.check(page.sections.length === 9 && page.previewProviders().join() === "codex,claude", "auto preview");
                suite.started = Date.now();
                suite.click(suite.find("settings-expand-all"));
                suite.check(page.allGroupsExpanded === (n % 2 === 0), "fold all");
            } else if (n === 4) {
                suite.check(!page.historyActive && !page.historyPolling, "collapsed history");
                suite.check(!suite.find("diagnostic-command"), "collapsed diagnostics stay unloaded");
                suite.click(search);
                for (const key of [Qt.Key_R, Qt.Key_E, Qt.Key_S, Qt.Key_E, Qt.Key_T]) input.keyClick(key);
            } else if (n === 5) {
                suite.check(page.settingsQuery === "reset" && suite.find("settings-group-bar").visible
                    && !suite.find("settings-group-profiles").visible, "search");
                suite.capture("search", () => {
                    input.keyClick(Qt.Key_A, Qt.ControlModifier);
                    input.keyClick(Qt.Key_Backspace);
                    suite.openMenu(category);
                });
            } else if (n === 6) {
                suite.choose(category, 2);
            } else if (n === 7) {
                suite.check(page.category === "bar", "category " + page.category);
                const toggle = suite.find("setting-pillCompact");
                scroll.contentY = toggle.mapToItem(scroll.contentItem, 0, 0).y - 70;
                suite.click(toggle);
            } else if (n === 8) {
                suite.check(service.data.pillCompact === "true", "toggle persistence");
                suite.openMenu(suite.find("setting-pillResetMode"));
            } else if (n === 9) {
                suite.choose(suite.find("setting-pillResetMode"), 1);
            } else if (n === 10) {
                suite.check(service.data.pillResetMode === "compact", "countdown selection");
                suite.click(suite.find("preview-peek"));
            } else if (n === 11) {
                suite.check(suite.find("preview-peek").opened, "floating preview");
                suite.check(suite.find("peek-loader").item.height > 0, "preview rendering");
                suite.capture("peek", () => { win.visible = false; });
            } else if (n === 12) {
                suite.check(!page.pageActive, "hidden window");
                win.activate();
                page.category = "diagnostics";
            } else if (n === 13) {
                suite.check(suite.find("setting-pillResetMode").selected === "compact", "reopen");
                suite.click(suite.find("diagnostic-run"));
            } else if (n === 14) {
                suite.check(page.checkPassed && page.checkResult.length > 0, "fixture diagnostic");
                suite.check(page.shellQuote("a'b") === "'a'\\''b'", "command quoting");
                page.category = "data";
            } else if (n === 15) {
                suite.check(page.historyActive && page.historyPolling, "history section");
                win.visible = false;
            } else if (n === 16) {
                suite.check(!page.historyActive && !page.historyPolling, "hidden history");
                win.activate();
                page.category = "bar";
                Plugin.AiOverviewControlI18n.languageOverride = suite.locales[0];
            } else if (n >= 17 && n <= 21) {
                const locale = suite.locales[n - 17];
                suite.check(page.i18nLocale === locale && search.placeholderText.length > 0, "locale " + locale);
                const preview = suite.find("settings-preview");
                suite.check(preview.height < 260 && preview.width > 300, "preview bounds");
                suite.capture(locale, () => {
                    if (n < 21) Plugin.AiOverviewControlI18n.languageOverride = suite.locales[n - 16];
                    else {
                        suite.find("settings-frame").width = 516;
                        page.category = "providers";
                    }
                });
            } else if (n === 22) {
                suite.check(page.width <= 516 && suite.find("settings-group-providers").visible, "narrow provider grid");
                suite.capture("narrow", () => { page.category = "diagnostics"; });
            } else if (n === 23) {
                page.checkIndex = 1;
                suite.click(suite.find("diagnostic-run"));
            } else if (n === 24) {
                suite.check(!page.checkPassed && page.checkResult === page.t("settings.health.failed", "Check failed"), "failed diagnostic");
                suite.check(suite.shots === 8, "missing screenshots");
                interval = 290;
            } else suite.exercise();
        }
    }
}
