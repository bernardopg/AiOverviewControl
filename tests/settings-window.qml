import QtQuick
import QtTest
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
    QtObject {
        id: service
        property var data: ({openrouterView:"account", historyRetention:"10000", providerSelection:"codex,claude,deepseek,t3code", barWindowOverrides:"codex:all,claude:all"})
        property var availablePlugins: ({})
        signal pluginDataChanged(string pluginId)
        function getPluginPath(id) { return Quickshell.env("AIOC_TEST_PLUGIN_DIR"); }
        function getPluginVariants(id) { return []; }
        function loadPluginData(id, key, fallback) { return data[key] === undefined ? fallback : data[key]; }
        function savePluginData(id, key, value) { data = Object.assign({}, data, { [key]: value }); }
    }
    Plugin.AiOverviewSettingsWindow { id: win; settingsService: service; visible: true }
    TestCase { id: input; when: false; parent: win.contentItem }
    FrameAnimation {
        running: win.visible && suite.step > 0 && suite.step <= 4
        onTriggered: if (Date.now() - suite.started < 230 && frameTime > 0)
            suite.samples.push(Math.round(frameTime * 10000) / 10);
    }
    Timer {
        interval: 520
        running: true
        repeat: true
        onTriggered: {
            const n = suite.step++;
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
            } else {
                suite.check(!page.checkPassed && page.checkResult === page.t("settings.health.failed", "Check failed"), "failed diagnostic");
                suite.check(suite.shots === 8, "missing screenshots");
                page.resetToDefaults();
                suite.check(suite.find("setting-pillResetMode").selected === "off"
                    && suite.find("setting-pillResetMode").currentValue === page.resetLabels[0], "dropdown reset");
                suite.check(suite.find("setting-pillCompact").checked === false, "toggle reset");
                suite.samples.sort((a,b) => a-b);
                console.warn("SETTINGS_E2E_OK", "frames", suite.samples.length, "p95_ms", suite.samples[Math.floor(suite.samples.length * 0.95)]);
                Qt.quit();
            }
        }
    }
}
