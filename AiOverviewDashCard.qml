import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DDash

// Dux Shell overview card: the providers closest to their limits. It reads the
// snapshot the bar widget writes after each refresh (dash-snapshot.json) and
// never polls a provider itself. Clicking it opens the full dashboard.
DashCardComponent {
    id: root
    // Restored slots can load before the registry injects plugin services.
    pluginId: "aiOverviewControl"
    pluginService: PluginService
    popoutService: PopoutService

    readonly property var snapshot: {
        try {
            const parsed = JSON.parse(snapshotFile.text());
            return parsed && Array.isArray(parsed.items) ? parsed : null;
        } catch (error) {
            return null;
        }
    }
    readonly property bool wide: width >= DashMetrics.gridRowUnit * 2
    readonly property bool tall: height >= DashMetrics.gridRowUnit * 2
    // A square card shows one large number; larger cards list as many
    // providers as fit under the heading.
    readonly property bool compact: !wide && !tall
    readonly property bool stacked: !wide && tall
    readonly property real rowHeight: Math.ceil(heading.implicitHeight) * (stacked ? 2 : 1)
        + Theme.spacingXS + Theme.spacingS * 2
    readonly property int capacity: Math.max(1, Math.floor((root.height - 2 * root.pad - heading.height) / rowHeight))
    readonly property int wanted: Number(options.count ?? 0) || capacity * 2
    readonly property int columns: tall && width >= DashMetrics.gridRowUnit * 4
        && Math.min(wanted, snapshot ? snapshot.items.length : 0) > capacity ? 2 : 1
    readonly property int rows: compact ? 1 : Math.min(wanted, capacity * columns)
    readonly property var items: snapshot ? snapshot.items.slice(0, rows) : []
    readonly property int lineCount: Math.max(1, Math.ceil(items.length / columns))
    readonly property real lineSpace: (height - 2 * pad - heading.height) / lineCount
    readonly property bool resetBelow: columns === 2 && lineSpace >= rowHeight + heading.implicitHeight + Theme.spacingXS * 2 - Theme.spacingS
    readonly property bool remaining: snapshot ? snapshot.remaining === true : false

    tone: options.tone ?? ""
    Accessible.name: heading.text
    Accessible.description: items.map(item => item.name + " " + (item.error ? t("status.error", "Error") : itemValue(item))).join(", ")
    clickable: true
    opensTab: false
    onClicked: {
        if (popoutService && typeof popoutService.closeDankDash === "function")
            popoutService.closeDankDash();
        Quickshell.execDetached(["dms", "ipc", "call", "aiOverviewControl", "toggle"]);
    }

    function t(key, fallback, params) {
        return AiOverviewControlI18n.tr(key, fallback, params);
    }

    function usageColor(percent) {
        if (percent >= 80)
            return Theme.error;
        if (percent >= 60)
            return Theme.warning;
        return Theme.success;
    }

    // The snapshot also uses balance for formatted local telemetry.
    function isBalance(item) {
        return !!item && typeof item.balance === "string" && item.balance.length > 0;
    }

    function isPlainReading(item) {
        // Older snapshots only set balance for readings without a cap.
        return isBalance(item) && item.hasLimit !== true;
    }

    function itemColor(item) {
        if (isPlainReading(item))
            return Number(item.percent) >= 100 ? Theme.error : root.contentColor;
        return usageColor(item.percent);
    }

    function itemValue(item) {
        return isBalance(item) ? item.balance : shownPercent(item) + "%";
    }

    function shownPercent(item) {
        const used = Math.round(Number(item.percent) || 0);
        return remaining ? 100 - used : used;
    }

    property double nowMs: Date.now()
    function resetText(item) {
        const diff = item.resetsAt ? new Date(item.resetsAt).getTime() - nowMs : NaN;
        if (!Number.isFinite(diff) || diff <= 0)
            return "";
        const minutes = Math.ceil(diff / 60000);
        if (minutes < 60)
            return t("dash.reset_minutes", "resets in {count} min", {count: minutes});
        const hours = Math.floor(minutes / 60);
        if (hours < 48)
            return t("dash.reset_hours", "resets in {count} h", {count: hours});
        return t("dash.reset_days", "resets in {count} d", {count: Math.floor(hours / 24)});
    }

    FileView {
        id: snapshotFile
        path: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/AiOverviewControl/dash-snapshot.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
    // A file watch cannot start before the widget writes the first snapshot,
    // so retry while visible. Watch atomic replacements and refresh on reopen.
    onLiveChanged: {
        if (live) {
            nowMs = Date.now();
            snapshotFile.reload();
        }
    }
    Timer {
        interval: root.snapshot ? 60000 : 5000
        repeat: true
        running: root.live
        onTriggered: {
            root.nowMs = Date.now();
            snapshotFile.reload();
        }
    }

    StyledText {
        id: heading
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        text: root.remaining ? t("dash.title_remaining", "AI quota left") : t("dash.title", "AI quota used")
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Theme.fontWeightMedium
        color: root.mutedColor
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }

    StyledText {
        anchors.top: heading.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        fontSizeMode: Text.Fit
        minimumPixelSize: 10
        visible: root.items.length === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: t("dash.empty", "Open the AiOverviewControl widget once to load providers.")
        font.pixelSize: Theme.fontSizeSmall
        color: root.mutedColor
    }

    // 1x1: the provider closest to its limit, as one large number.
    Column {
        visible: root.compact && root.items.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        NumericText {
            width: parent.width
            height: Math.max(1, root.height - 2 * root.pad - heading.height - compactName.height - Theme.spacingXS)
            fontSizeMode: Text.Fit
            minimumPixelSize: 10
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
            isMonospace: false
            text: root.items.length > 0 && !root.items[0].error ? root.itemValue(root.items[0]) : "!"
            font.pixelSize: Theme.fontSizeXXLarge
            font.weight: Theme.fontWeightMedium
            color: root.items.length > 0 && !root.items[0].error ? root.itemColor(root.items[0]) : Theme.error
        }

        StyledText {
            width: parent.width
            id: compactName
            wrapMode: Text.NoWrap
            text: root.items.length > 0 ? root.items[0].name : ""
            font.pixelSize: Theme.fontSizeSmall
            color: root.contentColor
            elide: Text.ElideRight
        }
    }

    // Wider or taller: one row per provider with a bar.
    Grid {
        id: list
        columns: root.columns
        columnSpacing: Theme.spacingM
        rowSpacing: Math.max(root.resetBelow ? Theme.spacingXS : Theme.spacingS, Math.min(Theme.spacingXL,
            root.lineSpace - root.rowHeight + Theme.spacingS - (root.resetBelow ? heading.implicitHeight + Theme.spacingXS : 0)))
        visible: !root.compact && root.items.length > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: heading.bottom
        anchors.topMargin: Theme.spacingS

        Repeater {
            model: root.compact ? [] : root.items

            Column {
                id: providerRow
                required property var modelData
                readonly property string countdown: modelData.error ? "" : root.resetText(modelData)
                width: (list.width - list.columnSpacing * (list.columns - 1)) / list.columns
                spacing: Theme.spacingXS

                Item {
                    width: parent.width
                    height: Math.ceil(heading.implicitHeight) * (root.stacked ? 2 : 1)

                    StyledText {
                        id: nameText
                        wrapMode: Text.NoWrap
                        anchors.left: parent.left
                        anchors.right: root.stacked ? parent.right : valueText.left
                        anchors.rightMargin: root.stacked ? 0 : Theme.spacingS
                        text: modelData.name
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                        color: root.contentColor
                        elide: Text.ElideRight
                    }

                    StyledText {
                        id: valueText
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: Math.min(implicitWidth, parent.width * (root.stacked ? 1 : 0.65))
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                        text: {
                            if (modelData.error)
                                return t("status.error", "Error");
                            const reset = parent.width >= DashMetrics.gridRowUnit * 3 ? providerRow.countdown : "";
                            const value = root.itemValue(modelData);
                            return reset.length > 0 ? `${value} · ${reset}` : value;
                        }
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: modelData.error ? Theme.error : root.itemColor(modelData)
                    }
                }

                Rectangle {
                    visible: !root.isPlainReading(modelData)
                    width: parent.width
                    height: Theme.spacingS
                    radius: height / 2
                    color: root.chipColor

                    Rectangle {
                        width: modelData.error || !(modelData.percent > 0) ? 0 : Math.max(height, parent.width * Number(modelData.percent) / 100)
                        height: parent.height
                        radius: height / 2
                        color: root.usageColor(modelData.percent)
                    }
                }

                StyledText {
                    width: parent.width
                    visible: root.resetBelow && text.length > 0
                    text: providerRow.countdown
                    font.pixelSize: Theme.fontSizeSmall
                    color: root.mutedColor
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
            }
        }
    }
}
