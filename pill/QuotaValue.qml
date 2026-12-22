import QtQuick
import "../presentation/Quota.js" as Quota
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
    // Horizontal sibling the progress line also runs under, such as the "5h" tag.
    property Item label: null

    readonly property real minutesLeft: {
        if ((mode !== "compact" && mode !== "progress") || !quota || quota.isBalance || quota.hasLimit === false)
            return 0;
        if (sample)
            return Quota.sampleMinutes(quota.windowMinutes);
        if (!quota.resetsAt)
            return 0;
        // The existing stale clock invalidates this binding between provider refreshes.
        tick;
        return Quota.remaining(quota.resetsAt, Date.now()) || 0;
    }
    readonly property real duration: Number(quota && quota.windowMinutes) || 0
    readonly property bool timed: mode === "compact" && minutesLeft > 0
    readonly property bool tracked: mode === "progress" && minutesLeft > 0 && duration > 0 && minutesLeft <= duration
    readonly property real lead: label && label.visible ? x - label.x : 0
    readonly property real elapsed: tracked ? 1 - minutesLeft / duration : 0
    readonly property string countdown: {
        if (!timed)
            return "";
        const parts = Quota.units(minutesLeft);
        if (parts.d !== undefined) return t("bar.days_hours", "{d}d{h}h", parts);
        if (parts.h !== undefined) return t("bar.hours_minutes", "{h}h{m}m", parts);
        return t("bar.minutes", "{m}m", parts);
    }

    rightPadding: timed && !vertical ? timerLabel.implicitWidth + 4 : 0
    // A horizontal line hangs below the text, so the number keeps its label's baseline.
    bottomPadding: !vertical ? 0 : tracked ? 4 : timed ? timerLabel.implicitHeight : 0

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
        objectName: "time-progress"
        visible: value.tracked
        x: -value.lead
        y: value.vertical ? parent.height - height : parent.height
        width: parent.width + value.lead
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
