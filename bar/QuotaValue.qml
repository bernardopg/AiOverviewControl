import QtQuick
import qs.Common
import qs.Widgets

// Keep the percentage as the layout item so Off has exactly the original metrics.
StyledText {
    id: value
    required property var quota
    required property string mode
    required property var t
    property bool vertical: false
    property int tick: 0
    property bool sample: false

    readonly property real minutesLeft: {
        if ((mode !== "compact" && mode !== "progress") || !quota || quota.isBalance || quota.hasLimit === false)
            return 0;
        if (sample)
            return quota.windowMinutes === 300 ? 175 : quota.windowMinutes === 10080 ? 9960 : 20160;
        if (!quota.resetsAt)
            return 0;
        // The existing stale clock invalidates this binding between provider refreshes.
        tick;
        const diff = Date.parse(quota.resetsAt) - Date.now();
        return diff > 0 ? diff / 60000 : 0;
    }
    readonly property real duration: Number(quota && quota.windowMinutes) || 0
    readonly property bool timed: mode === "compact" && minutesLeft > 0
    readonly property bool tracked: mode === "progress" && minutesLeft > 0 && duration > 0 && minutesLeft <= duration
    readonly property real elapsed: tracked ? 1 - minutesLeft / duration : 0
    readonly property string countdown: {
        if (!timed)
            return "";
        const minutes = Math.ceil(minutesLeft);
        const hours = Math.floor(minutes / 60);
        if (hours >= 24)
            return t("bar.days_hours", "{d}d{h}h", { d: Math.floor(hours / 24), h: hours % 24 });
        if (hours > 0)
            return t("bar.hours_minutes", "{h}h{m}m", { h: hours, m: minutes % 60 });
        return t("bar.minutes", "{m}m", { m: minutes });
    }

    rightPadding: timed && !vertical ? timerLabel.implicitWidth + 4 : 0
    bottomPadding: tracked ? 4 : timed && vertical ? timerLabel.implicitHeight : 0

    StyledText {
        id: timerLabel
        visible: value.timed
        text: value.vertical ? value.countdown.replace(/(\D)(?=\d)/, "$1\n") : "· " + value.countdown
        x: value.vertical ? (parent.width - width) / 2 : parent.width - width
        y: value.vertical ? parent.height - height : (parent.height - height) / 2
        horizontalAlignment: Text.AlignHCenter
        color: Theme.surfaceVariantText
        font.pixelSize: Math.max(9, value.font.pixelSize - (value.vertical ? 2 : 1))
        font.weight: Font.Medium
    }

    Rectangle {
        visible: value.tracked
        anchors.bottom: parent.bottom
        width: parent.width
        height: 2
        radius: 1
        color: Theme.withAlpha(Theme.surfaceText, 0.19)
        Rectangle {
            width: value.elapsed > 0 ? Math.max(1, Math.round(parent.width * value.elapsed)) : 0
            height: parent.height
            radius: parent.radius
            color: Theme.withAlpha(Theme.surfaceText, 0.78)
        }
    }
}
