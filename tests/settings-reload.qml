import QtQuick
import Quickshell
import Quickshell.Io

// Opens the settings window from the widget, swaps the plugin files, reloads the
// widget the way Dux Shell does and opens the window again.
ShellRoot {
    id: suite
    property var component: null
    property var widget: null
    readonly property string root: Quickshell.env("AIOC_ROOT")
    function fail(message) {
        console.error("RELOAD_FAIL", message);
        Qt.quit();
        return false;
    }
    function open(query, expected) {
        component = Qt.createComponent("file://" + root + "/plugin/AiOverviewControlWidget.qml" + query, Component.PreferSynchronous, suite);
        if (component.status !== Component.Ready) return fail(component.errorString());
        widget = component.createObject(scene);
        widget.openSettingsWindow();
        const page = widget._settingsWindow ? widget._settingsWindow.page : null;
        if (!page) return fail("no settings page");
        if (page.releaseMarker !== expected)
            return fail("settings page is release " + page.releaseMarker + ", expected " + expected);
        console.warn("RELOAD_OPENED", page.releaseMarker);
        return true;
    }
    Item { id: scene; visible: false }
    Process {
        id: update
        command: ["cp", "-R", suite.root + "/next/.", suite.root + "/plugin/"]
        onExited: code => {
            if (code !== 0) return suite.fail("update failed");
            if (!suite.open("?revision=1", 2)) return;
            console.warn("RELOAD_OK");
            Qt.quit();
        }
    }
    Timer { interval: 100; running: true; onTriggered: suite.open("", 1) }
    Timer {
        interval: 1500
        running: true
        onTriggered: {
            suite.widget.destroy();
            suite.component.destroy();
            update.running = true;
        }
    }
}
