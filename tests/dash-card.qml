import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.DDash
import "plugin" as Plugin

ShellRoot {
    id: suite
    readonly property string base: Quickshell.env("AIOC_ROOT")
    readonly property string pass: Quickshell.env("AIOC_PASS")
    readonly property string key: "plugin_aiOverviewControl"
    property int step: -1
    property int shots: 0
    function check(ok, msg) {
        if (!ok) {
            console.error("DASH_FAIL", step, msg);
            Qt.quit();
            throw new Error(msg);
        }
    }
    FileView { id: manifest; path: suite.base + "/plugin/plugin.json" }
    FileView { id: labels; path: suite.base + "/plugin/translations/pt.json" }
    function checkBounds(card, node) {
        if (!node.visible)
            return;
        if (node.text !== undefined && node.text.length) {
            const p = node.mapToItem(card, 0, 0);
            check(node.width > 0 && p.x >= card.pad - 1 && p.y >= card.pad - 1
                && p.x + node.width <= card.width - card.pad + 1
                && p.y + node.height <= card.height - card.pad + 1, "overflow " + node.text);
        }
        for (const child of node.children)
            checkBounds(card, child);
    }
    FileView {
        id: feed
        path: suite.base + "/cache/AiOverviewControl/dash-snapshot.json"
        atomicWrites: true
    }
    TestCase { id: input; when: false; parent: scene.contentItem }
    FloatingWindow {
        id: scene
        visible: true
        implicitWidth: 950
        implicitHeight: 600
        Plugin.AiOverviewControlSettings {
            id: settings
            y: 220
            width: 500
            category: "dashboard"
            pluginService: PluginService
        }
        OverviewTab {
            id: tab
            width: implicitWidth
            height: implicitHeight
            rowBudget: 6
        }
    }
    readonly property var grid: tab.focusTarget
    Timer {
        running: true
        interval: 400
        repeat: true
        onTriggered: {
            const key = suite.key;
            const grid = suite.grid;
            if (suite.step === -1) {
                const info = JSON.parse(manifest.text());
                I18n.registerPluginTranslations(info.id, JSON.parse(labels.text()));
                info.surfaces = Object.keys(info.components);
                info.componentPaths = {dashCard: suite.base + "/plugin/" + info.components.dashCard};
                PluginService.availablePlugins = {[info.id]: info};
                suite.check(PluginService.loadPlugin(info.id, false), "load");
                suite.check(DashRegistry.hasOptions(key), "options");
                if (suite.pass === "restart") {
                    suite.check(DashRegistry.option(key,"count") === "3" && DashRegistry.option(key,"tone") === "secondary", "persisted options");
                    suite.step = 10;
                    return;
                }
                suite.check(tab.addable.some(c => c.entry.id === key), "add menu");
                grid.commitHandler([{id:key,w:1,h:1}]);
                suite.step++;
                return;
            }
            const card = grid.cardItemFor(key);
            if (!card)
                return;
            if (suite.step === 11) {
                if (card.snapshot)
                    return;
                suite.check(card.items.length === 0, "invalid snapshot");
                suite.checkBounds(card, card);
                feed.setText(JSON.stringify({items:[{name:"Claude", percent:12}], remaining:true}));
                suite.step++;
                return;
            }
            if (!card.snapshot)
                return;
            if (suite.step === 12) {
                suite.check(card.items.length === 1 && card.itemValue(card.items[0]) === "88%", "recovery");
                grid.commitHandler([]);
                suite.check(tab.addable.some(c => c.entry.id === key), "remove");
                console.log("DASH_OK", suite.pass);
                Qt.quit();
                return;
            }
            suite.check(card.pluginId === "aiOverviewControl" && card.pluginService === PluginService, "injection " + card.pluginId + " " + card.entryId + " " + card.pluginService + " " + card.tone);
            if (suite.step < 8) {
                if (suite.shots !== suite.step)
                    return;
                const i = suite.step;
                const size = (i % 4 + 1) + "x" + (1 + Math.floor(i / 4));
                suite.check(card.height === DashMetrics.heightForRows(1 + Math.floor(i / 4)), "height " + size);
                suite.check(card.compact === (i === 0) && card.stacked === (i === 4), "layout " + size);
                if (i >= 6)
                    suite.check(card.items.length === 6, "six providers " + size);
                if (i === 0)
                    suite.check(card.itemValue(card.items[0]) === "$18.86", "balance");
                suite.check(card.resetText({resetsAt:new Date(card.nowMs + 1000).toISOString()}).includes("1"), "sub-minute reset");
                suite.checkBounds(card, card);
                suite.check(card.grabToImage(result => {
                    suite.check(result.saveToFile(Quickshell.env("AIOC_SHOTS") + "/dash-" + size + ".png"), "save");
                    if (i < 7)
                        grid.commitHandler([{id:key,w:(i+1)%4+1,h:i<3?1:2}]);
                    suite.shots++;
                }), "capture");
                suite.step++;
                return;
            }
            if (suite.step === 8) {
                suite.check(suite.shots === 8, "screenshots");
                input.mouseClick(card, card.width/2, card.height/2);
                const panel = input.findChild(settings, "dash-options");
                suite.check(panel && panel.visible, "settings panel");
                suite.check(input.findChild(panel, "setting-dash-count").text === "Provedores", "translation");
                input.findChild(panel, "setting-dash-count").picked("3");
                input.findChild(panel, "setting-dash-tone").picked("secondary");
                panel.grabToImage(result => {
                    suite.check(result.saveToFile(Quickshell.env("AIOC_SHOTS") + "/settings-card.png"), "settings capture");
                    suite.shots++;
                });
                suite.step++;
                return;
            }
            suite.check(card.tone === "secondary" && card.items.length === 3, "live options");
            if (suite.pass === "first" && suite.shots < 9)
                return;
            if (suite.pass === "restart") {
                tab.editMode = true;
                suite.check(!card.acceptsInput, "edit mode");
                tab.editMode = false;
                DashRegistry.setOptions(key, {tone:"primary",count:"1"});
                suite.check(input.findChild(settings,"setting-dash-count").selected === "1" && card.items.length === 1, "reverse sync");
                settings.resetToDefaults();
                suite.check(card.tone === "" && card.items.length === 6, "restore defaults");
                feed.setText("{");
                suite.step++;
                return;
            }
            console.log("DASH_OK",suite.pass);
            Qt.quit();
        }
    }
}
