import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "detect"

PopoutComponent {
            id: popout
            required property var controller
            readonly property var root: controller
            readonly property bool animate: !SettingsData.reduceMotion && !!parentPopout && parentPopout.shouldBeVisible
            function t(key, fallback, args) { return controller.t(key, fallback, args); }
            function scrollToProvider(providerId) {
                for (let i = 0; i < providerCardsRepeater.count; i++) {
                    const item = providerCardsRepeater.itemAt(i);
                    if (item && item.provider && item.provider.provider === providerId) {
                        const y = item.mapToItem(contentColumn, 0, 0).y;
                        const maxY = Math.max(0, contentFlick.contentHeight - contentFlick.height);
                        scrollFocusAnim.from = contentFlick.contentY;
                        scrollFocusAnim.to = Math.min(Math.max(0, y - Theme.spacingM), maxY);
                        scrollFocusAnim.restart();
                        break;
                    }
                }
            }
            NumberAnimation {
                id: scrollFocusAnim
                target: contentFlick
                property: "contentY"
                duration: SettingsData.reduceMotion ? 0 : 360
                easing.type: Easing.OutCubic
            }

            // The stock header is replaced by the brand card below.
            headerText: ""
            detailsText: ""
            showCloseButton: false

            // Label of the header action under the cursor; the subtitle shows
            // it in place of the status line, since the buttons are icon-only.
            property string hoveredAction: ""

            StyledRect {
                id: brandHeader
                width: parent.width
                height: root.costCurrency === "USD" ? 68 : 86
                radius: Theme.cornerRadius + 4
                color: Theme.surfaceContainerHigh
                border.width: 1
                border.color: Theme.withAlpha(Theme.primary, 0.14)
                clip: true

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.0
                            color: Theme.withAlpha(Theme.primary, 0.12)
                        }
                        GradientStop {
                            position: 0.6
                            color: Theme.withAlpha(Theme.primary, 0.02)
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    spacing: Theme.spacingM

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        width: 44
                        height: 44
                        radius: width / 2
                        color: Theme.withAlpha(Theme.primary, 0.16)
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.primary, 0.28)

                        // White silhouette tinted to the theme accent, so the
                        // mascot keeps contrast on every palette.
                        Image {
                            anchors.centerIn: parent
                            width: 30
                            height: 30
                            source: Qt.resolvedUrl("assets/logo.png")
                            sourceSize: Qt.size(60, 60)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                            asynchronous: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: Theme.primary
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.spacingS

                            StyledText {
                                Layout.fillWidth: implicitWidth > width
                                Layout.maximumWidth: implicitWidth
                                text: t("app.title", "AiOverviewControl")
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                // Manifest version pill: reads plugin.json at runtime,
                                // so it stays correct across store and manual installs.
                                visible: root.pluginVersion.length > 0
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: popoutVersionLabel.implicitWidth + Theme.spacingS * 2
                                implicitHeight: 20
                                radius: 10
                                color: Theme.withAlpha(Theme.primary, 0.12)
                                border.width: 1
                                border.color: Theme.withAlpha(Theme.primary, 0.24)

                                StyledText {
                                    id: popoutVersionLabel
                                    anchors.centerIn: parent
                                    text: "v" + root.pluginVersion
                                    color: Theme.primary
                                    font.pixelSize: Theme.fontSizeSmall - 2
                                    font.weight: Font.DemiBold
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        StyledText {
                            visible: root.costCurrency !== "USD"
                            Layout.fillWidth: true
                            font.pixelSize: Theme.fontSizeSmall - 2
                            color: Theme.surfaceVariantText
                            elide: Text.ElideRight
                            text: {
                                const money = root.moneyFormatter;
                                if (!money || !money.available)
                                    return t("currency.status.unavailable", "Exchange rate unavailable; costs shown in USD");
                                return money.stale
                                    ? t("currency.status.stale", "Estimated {currency} costs · cached FX {date}", {currency: root.costCurrency, date: money.sourceDate})
                                    : t("currency.status.current", "Estimated {currency} costs · FX {date}", {currency: root.costCurrency, date: money.sourceDate});
                            }
                        }
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: headerStatusText.implicitHeight
                            clip: true

                            StyledText {
                                id: headerStatusText
                                width: parent.width
                                font.pixelSize: Theme.fontSizeSmall - 1
                                color: popout.hoveredAction.length > 0 ? Theme.primary : (root.isDataStale || root.hasError ? Theme.warning : Theme.surfaceVariantText)
                                elide: Text.ElideRight

                                readonly property string targetText: {
                                    if (popout.hoveredAction.length > 0)
                                        return popout.hoveredAction;
                                    if (root.lastUpdated.length === 0)
                                        return t("popout.provider_dashboard", "Provider dashboard");
                                    return root.isDataStale ? t("popout.details_stale", "Stale since {time} · local adapters", {
                                        time: root.lastUpdated
                                    }) : t("popout.details_updated", "Updated {time} · local adapters", {
                                        time: root.lastUpdated
                                    });
                                }

                                Component.onCompleted: text = targetText
                                onTargetTextChanged: if (text !== targetText)
                                    statusFlip.restart()

                                SequentialAnimation {
                                    id: statusFlip
                                    ParallelAnimation {
                                        NumberAnimation {
                                            target: headerStatusText
                                            property: "opacity"
                                            to: 0
                                            duration: SettingsData.reduceMotion ? 0 : 90
                                        }
                                        NumberAnimation {
                                            target: headerStatusText
                                            property: "y"
                                            to: 6
                                            duration: SettingsData.reduceMotion ? 0 : 90
                                            easing.type: Easing.InQuad
                                        }
                                    }
                                    PropertyAction {
                                        target: headerStatusText
                                        property: "text"
                                        value: headerStatusText.targetText
                                    }
                                    PropertyAction {
                                        target: headerStatusText
                                        property: "y"
                                        value: -6
                                    }
                                    ParallelAnimation {
                                        NumberAnimation {
                                            target: headerStatusText
                                            property: "opacity"
                                            to: 1
                                            duration: SettingsData.reduceMotion ? 0 : 140
                                        }
                                        NumberAnimation {
                                            target: headerStatusText
                                            property: "y"
                                            to: 0
                                            duration: SettingsData.reduceMotion ? 0 : 140
                                            easing.type: Easing.OutQuad
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Segmented capsule: community links, then plugin actions.
                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        HeaderAction {
                            objectName: "header-detect-providers"
                            position: "first"
                            iconName: "travel_explore"
                            hoverRotation: -12
                            active: root.detectProvidersOpen
                            label: t("header.detect", "Detect providers set up on this computer")
                            onHoveredChanged: popout.hoveredAction = hovered ? label : ""
                            onTriggered: root.detectProvidersOpen = !root.detectProvidersOpen
                        }

                        HeaderAction {
                            iconName: "favorite"
                            accent: Theme.error
                            label: t("header.upvote", "Upvote on the Dux Shell plugin registry")
                            onHoveredChanged: popout.hoveredAction = hovered ? label : ""
                            onTriggered: Qt.openUrlExternally("https://github.com/duxlabs-dev/dux-plugin-registry/issues/358")
                        }

                        HeaderAction {
                            iconName: "code"
                            label: t("header.repo", "Source code on GitHub")
                            onHoveredChanged: popout.hoveredAction = hovered ? label : ""
                            onTriggered: Qt.openUrlExternally("https://github.com/bernardopg/AiOverviewControl")
                        }

                        HeaderAction {
                            iconName: "refresh"
                            hoverRotation: 180
                            spinning: root.isLoading
                            actionEnabled: root.binaryReady && !root.isLoading
                            label: t("card.refresh", "Refresh")
                            onHoveredChanged: popout.hoveredAction = hovered ? label : ""
                            onTriggered: root.refresh()
                        }

                        HeaderAction {
                            position: "last"
                            iconName: "settings"
                            hoverRotation: 90
                            label: t("header.settings", "Plugin settings")
                            onHoveredChanged: popout.hoveredAction = hovered ? label : ""
                            onTriggered: {
                                if (popout.closePopout)
                                    popout.closePopout();
                                root.openSettingsWindow();
                            }
                        }
                    }

                    HeaderAction {
                        Layout.alignment: Qt.AlignVCenter
                        position: "single"
                        iconName: "close"
                        accent: Theme.error
                        hoverRotation: 90
                        label: t("header.close", "Close")
                        onHoveredChanged: popout.hoveredAction = hovered ? label : ""
                        onTriggered: if (popout.closePopout)
                            popout.closePopout()
                    }
                }
            }

            Item {
                width: parent.width
                height: Theme.spacingM
            }

            Item {
                width: parent.width
                // A compositor can allocate less than the requested popout height.
                implicitHeight: Math.max(0, Math.min(popout.height, root.popoutHeight) - brandHeader.height - Theme.spacingM - Theme.spacingXL)

                ResetConfirmOverlay {
                    anchors.fill: parent
                    z: 100
                }

                DetectProvidersOverlay {
                    anchors.fill: parent
                    z: 101
                }

                Flickable {
                    id: contentFlick
                    objectName: "provider-dashboard-scroll"
                    anchors.fill: parent
                    anchors.leftMargin: popout.width < 620 ? Theme.spacingS : Theme.spacingL
                    anchors.rightMargin: popout.width < 620 ? Theme.spacingS : Theme.spacingL
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    contentHeight: contentColumn.implicitHeight
                    ScrollBar.vertical: ScrollBar {
                        id: contentScrollBar
                        policy: contentFlick.contentHeight > contentFlick.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 0
                        width: 10
                        padding: 2
                        // Thin, rounded handle that brightens on hover/drag and
                        // fades out when idle so it never competes with the cards.
                        contentItem: Rectangle {
                            implicitWidth: 6
                            radius: width / 2
                            color: Theme.withAlpha(Theme.surfaceText, contentScrollBar.pressed ? 0.5 : (contentScrollBar.hovered ? 0.34 : 0.2))
                            opacity: (contentScrollBar.active || contentScrollBar.policy === ScrollBar.AlwaysOn || contentScrollBar.hovered) ? 1 : 0
                            Behavior on color {
                                ColorAnimation {
                                    duration: SettingsData.reduceMotion ? 0 : 150
                                }
                            }
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: SettingsData.reduceMotion ? 0 : 220
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                        background: Rectangle {
                            implicitWidth: 6
                            radius: width / 2
                            color: Theme.withAlpha(Theme.surfaceText, 0.05)
                            opacity: contentScrollBar.hovered || contentScrollBar.pressed ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: SettingsData.reduceMotion ? 0 : 220
                                }
                            }
                        }
                    }

                    Column {
                        id: contentColumn
                        // Reserve only the slim scrollbar plus a hair of gap, so the
                        // cards keep a symmetric inset instead of a wide right gutter.
                        width: contentFlick.width - contentScrollBar.width - 2
                        spacing: Theme.spacingL

                        Item {
                            width: parent.width
                            height: 3
                            visible: root.isLoading
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                radius: 1.5
                                color: Theme.withAlpha(Theme.primary, 0.12)
                            }

                            Rectangle {
                                id: loadRunner
                                width: Math.max(48, parent.width * 0.24)
                                height: parent.height
                                radius: 1.5
                                color: Theme.primary

                                SequentialAnimation on x {
                                    running: popout.animate && root.isLoading
                                    loops: Animation.Infinite
                                    NumberAnimation {
                                        from: -loadRunner.width
                                        to: contentColumn.width
                                        duration: 1200
                                        easing.type: Easing.InOutCubic
                                    }
                                }
                            }
                        }

                        StyledRect {
                            id: heroCard
                            width: parent.width
                            radius: Theme.cornerRadius + 8
                            color: Theme.surfaceContainerHigh
                            border.width: 1
                            border.color: Theme.withAlpha(root.heroAccent, 0.3)
                            implicitHeight: overviewCol.implicitHeight + (contentColumn.width < 560 ? Theme.spacingL : Theme.spacingXL) * 2
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                gradient: Gradient {
                                    GradientStop {
                                        position: 0.0
                                        color: Theme.withAlpha(root.heroAccent, 0.18)
                                    }
                                    GradientStop {
                                        position: 0.52
                                        color: Theme.withAlpha(root.heroAccent, 0.055)
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: Theme.withAlpha(Theme.surfaceContainer, 0.02)
                                    }
                                }
                            }

                            // Slow ambient glow drifting behind the content, tinted by usage.
                            Rectangle {
                                id: heroGlow
                                width: parent.width * 0.55
                                height: width
                                radius: width / 2
                                y: -height * 0.55
                                color: Theme.withAlpha(root.heroAccent, 0.09)
                                visible: popout.animate
                                layer.enabled: visible
                                layer.effect: MultiEffect {
                                    blurEnabled: true
                                    blur: 1.0
                                    blurMax: 64
                                }
                                Behavior on color {
                                    ColorAnimation {
                                        duration: SettingsData.reduceMotion ? 0 : 600
                                    }
                                }

                                SequentialAnimation on x {
                                    // Only burn cycles while the popout is actually on screen;
                                    // parentPopout is injected by PluginPopout's Loader.
                                    running: popout.animate
                                    loops: Animation.Infinite
                                    XAnimator {
                                        target: heroGlow
                                        from: -heroGlow.width * 0.3
                                        to: heroCard.width - heroGlow.width * 0.7
                                        duration: 14000
                                        easing.type: Easing.InOutSine
                                    }
                                    XAnimator {
                                        target: heroGlow
                                        from: heroCard.width - heroGlow.width * 0.7
                                        to: -heroGlow.width * 0.3
                                        duration: 14000
                                        easing.type: Easing.InOutSine
                                    }
                                }
                            }

                            opacity: 0
                            transform: Translate {
                                id: heroShift
                                y: 10
                            }
                            Component.onCompleted: heroIntro.start()

                            ParallelAnimation {
                                id: heroIntro
                                NumberAnimation {
                                    target: heroCard
                                    property: "opacity"
                                    to: 1
                                    duration: SettingsData.reduceMotion ? 0 : 380
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: heroShift
                                    property: "y"
                                    to: 0
                                    duration: SettingsData.reduceMotion ? 0 : 480
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Column {
                                id: overviewCol
                                anchors.fill: parent
                                anchors.margins: contentColumn.width < 560 ? Theme.spacingL : Theme.spacingXL
                                spacing: Theme.spacingL

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.spacingM

                                    // Provider mark wrapped in its primary-window ring: the same number
                                    // as the bars, read at a glance before the text.
                                    Item {
                                        Layout.alignment: Qt.AlignTop
                                        width: 56
                                        height: 56

                                        ProgressRing {
                                            anchors.fill: parent
                                            percent: root.hasProviderData && !root.isPlainReading(root.primaryWindow) ? root.quotaDisplayPercent(root.primaryPercent) : 0
                                            thickness: 4
                                            accentColor: root.heroAccent
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 42
                                            height: 42
                                            radius: width / 2
                                            color: Theme.withAlpha(root.heroAccent, 0.14)
                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: SettingsData.reduceMotion ? 0 : 400
                                                }
                                            }

                                            SequentialAnimation on scale {
                                                running: popout.animate && root.isLoading
                                                loops: Animation.Infinite
                                                alwaysRunToEnd: true
                                                NumberAnimation {
                                                    to: 0.9
                                                    duration: 520
                                                    easing.type: Easing.InOutQuad
                                                }
                                                NumberAnimation {
                                                    to: 1.0
                                                    duration: 520
                                                    easing.type: Easing.InOutQuad
                                                }
                                            }

                                            ProviderLogo {
                                                anchors.centerIn: parent
                                                visible: root.hasProviderData
                                                providerId: root.providerData ? root.providerData.provider : ""
                                                logoSize: 22
                                                tintColor: root.heroAccent
                                            }

                                            Image {
                                                anchors.centerIn: parent
                                                visible: !root.hasProviderData
                                                width: 26
                                                height: 26
                                                source: Qt.resolvedUrl("assets/logo.png")
                                                sourceSize: Qt.size(52, 52)
                                                fillMode: Image.PreserveAspectFit
                                                mipmap: true
                                                layer.enabled: true
                                                layer.effect: MultiEffect {
                                                    colorization: 1.0
                                                    colorizationColor: Theme.primary
                                                }
                                            }
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: Theme.spacingS

                                        Row {
                                            spacing: Theme.spacingXS

                                            Rectangle {
                                                width: 8
                                                height: 8
                                                radius: 4
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: root.hasError ? Theme.warning : (root.hasProviderData ? Theme.success : Theme.surfaceVariantText)

                                                SequentialAnimation on opacity {
                                                    running: popout.animate && root.isLoading
                                                    loops: Animation.Infinite
                                                    NumberAnimation {
                                                        from: 1
                                                        to: 0.3
                                                        duration: 620
                                                        easing.type: Easing.InOutQuad
                                                    }
                                                    NumberAnimation {
                                                        from: 0.3
                                                        to: 1
                                                        duration: 620
                                                        easing.type: Easing.InOutQuad
                                                    }
                                                }
                                            }

                                            StyledText {
                                                text: root.statusTitle.toUpperCase()
                                                color: Theme.surfaceVariantText
                                                font.pixelSize: Theme.fontSizeSmall - 2
                                                font.weight: Font.DemiBold
                                                font.letterSpacing: 1.2
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        StyledText {
                                            width: parent.width
                                            text: root.providerData ? root.providerName(root.providerData.provider) : t("app.title", "AiOverviewControl")
                                            color: Theme.surfaceText
                                            font.pixelSize: contentColumn.width < 560 ? Theme.fontSizeLarge + 2 : Theme.fontSizeLarge + 6
                                            font.weight: Font.Bold
                                            wrapMode: Text.WordWrap
                                        }

                                        StyledText {
                                            width: parent.width
                                            text: root.statusSubtitle
                                            color: Theme.surfaceVariantText
                                            font.pixelSize: Theme.fontSizeMedium
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }

                                        Flow {
                                            width: parent.width
                                            spacing: Theme.spacingXS

                                            BadgePill {
                                                label: root.providerData ? root.providerSourceLabel(root.providerData) : t("status.local_helpers", "local adapters")
                                                iconName: "sync_alt"
                                                accentColor: Theme.primary
                                            }

                                            BadgePill {
                                                visible: !!root.providerData && !root.isPlainProvider(root.providerData.provider)
                                                label: root.providerData ? root.providerKindsLabel(root.providerData.provider) : ""
                                                iconName: root.providerData ? root.providerKindIconFor(root.providerData.provider) : "cloud"
                                                accentColor: root.providerData ? root.providerKindAccentFor(root.providerData.provider) : Theme.primary
                                            }

                                            BadgePill {
                                                visible: root.hasError || root.providerStatus(root.providerData) !== "active"
                                                label: root.hasError && !root.hasProviderData ? t("status.setup_required", "Setup required") : root.hasError ? t("status.needs_attention", "Needs attention") : root.providerStatusLabel(root.providerData)
                                                iconName: root.hasError ? "warning" : "check_circle"
                                                accentColor: root.hasError ? Theme.warning : root.heroAccent
                                            }

                                            BadgePill {
                                                visible: root.isDataStale
                                                label: t("status.stale", "Stale")
                                                iconName: "schedule"
                                                accentColor: Theme.warning
                                                emphasized: true
                                            }
                                        }
                                    }

                                    // Window bars double as a jump link to the focused provider's card.
                                    Item {
                                        visible: contentColumn.width >= 480 && root.hasProviderData && root.windowsForProvider(root.providerData).length > 0
                                        Layout.alignment: Qt.AlignVCenter
                                        Layout.preferredWidth: Math.min(260, contentColumn.width * 0.44)
                                        implicitHeight: heroBarsCol.implicitHeight

                                        Column {
                                            id: heroBarsCol
                                            width: parent.width
                                            spacing: Theme.spacingM
                                            opacity: heroBarsJump.hovered ? 0.82 : 1
                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: SettingsData.reduceMotion ? 0 : 120
                                                }
                                            }

                                            Repeater {
                                                model: root.windowsForProvider(root.providerData)

                                                UsageBar {
                                                    required property var modelData
                                                    width: parent.width
                                                    label: modelData.label
                                                    percent: Number(modelData.data.usedPercent || 0)
                                                    aside: root.formatUsageLine(modelData.data)
                                                    accentColor: root.usageWindowColor(modelData.data)
                                                    track: !root.isPlainReading(modelData.data)
                                                    pace: root.paceFor(modelData.data)
                                                }
                                            }
                                        }

                                        // Handlers rather than a MouseArea on top, so each bar
                                        // still receives the hover that shows its pace.
                                        HoverHandler {
                                            id: heroBarsJump
                                            cursorShape: Qt.PointingHandCursor
                                        }
                                        TapHandler {
                                            onTapped: root.focusProvider(root.providerData ? root.providerData.provider : "")
                                        }
                                    }

                                    // Guided hint that fills the window-bar slot when there is no
                                    // focused provider — covers loading, all-providers-errored, and
                                    // no-data-yet so the hero never reads as a blank panel.
                                    Row {
                                        visible: contentColumn.width >= 480 && !root.hasProviderData
                                        Layout.alignment: Qt.AlignVCenter
                                        Layout.preferredWidth: Math.min(260, contentColumn.width * 0.44)
                                        spacing: Theme.spacingS

                                        readonly property color hintAccent: root.isLoading ? Theme.primary : (root.errorProviders.length > 0 ? Theme.warning : root.heroAccent)

                                        Rectangle {
                                            width: 34
                                            height: 34
                                            radius: 11
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.withAlpha(parent.hintAccent, 0.14)
                                            border.width: 1
                                            border.color: Theme.withAlpha(parent.hintAccent, 0.28)

                                            DIcon {
                                                anchors.centerIn: parent
                                                name: root.isLoading ? "hourglass_top" : (root.errorProviders.length > 0 ? "warning" : "monitoring")
                                                size: 17
                                                color: parent.parent.hintAccent
                                            }
                                        }

                                        Column {
                                            width: parent.width - 34 - Theme.spacingS
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 2

                                            StyledText {
                                                width: parent.width
                                                text: root.isLoading ? t("status.syncing", "Syncing usage") : (root.errorProviders.length > 0 ? t("hero.error_title", "All providers need attention") : t("hero.empty_title", "No usage data yet"))
                                                color: Theme.surfaceText
                                                font.pixelSize: Theme.fontSizeMedium
                                                font.weight: Font.Bold
                                                wrapMode: Text.WordWrap
                                            }

                                            StyledText {
                                                width: parent.width
                                                text: root.isLoading ? t("status.loading_usage", "Fetching provider usage data...") : (root.errorProviders.length > 0 ? t("hero.error_body", "Check credentials and that the provider CLIs are installed.") : t("status.no_data_hint", "Run your configured AI CLIs and refresh to populate usage windows."))
                                                color: Theme.surfaceVariantText
                                                font.pixelSize: Theme.fontSizeSmall
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 3
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }
                                }

                                // One stat strip for the whole fleet. Fleet-wide figures only appear
                                // with 2+ live providers; the focused reset covers the single case.
                                // An even grid (six tiles become 3 × 2 when they do not fit in one
                                // row) so no tile is left alone on a line. The last sync time lives
                                // in the popout header.
                                StyledRect {
                                    id: statStrip
                                    width: parent.width
                                    radius: Theme.cornerRadius + 2
                                    color: Theme.withAlpha(Theme.surfaceText, 0.035)
                                    border.width: 1
                                    border.color: Theme.withAlpha(Theme.surfaceText, 0.07)
                                    implicitHeight: statGrid.implicitHeight + Theme.spacingM * 2

                                    readonly property int shown: {
                                        const fleet = root.fleetRollup.count >= 2;
                                        const reset = fleet ? root.fleetRollup.nextResetMs > 0 : !!(root.primaryWindow && root.primaryWindow.resetsAt);
                                        return 2 + (fleet ? 3 : 0) + (reset ? 1 : 0);
                                    }

                                    GridLayout {
                                        id: statGrid
                                        objectName: "hero-stat-grid"
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.margins: Theme.spacingM
                                        columns: width / Math.max(1, statStrip.shown) >= 132 ? statStrip.shown : Math.ceil(statStrip.shown / 2)
                                        columnSpacing: Theme.spacingM
                                        rowSpacing: Theme.spacingM

                                        HeroStat {
                                            Layout.fillWidth: true
                                            visible: root.fleetRollup.count >= 2
                                            ringPercent: root.fleetRollup.avg
                                            statIcon: "speed"
                                            statLabel: t("rollup.avg_load", "Avg load")
                                            statValue: `${Math.round(root.fleetRollup.avg)}%`
                                            statAccent: root.getUsageColor(root.fleetRollup.avg)
                                        }

                                        // Peak provider is a jump link: click to expand + scroll to its card.
                                        HeroStat {
                                            Layout.fillWidth: true
                                            visible: root.fleetRollup.count >= 2
                                            statIcon: "local_fire_department"
                                            statLabel: root.fleetRollup.peakName.length > 0 ? t("rollup.peak_named", "Peak · {name}", {name: root.fleetRollup.peakName}) : t("rollup.peak", "Peak")
                                            statValue: `${Math.round(root.fleetRollup.peak)}%`
                                            statAccent: root.getUsageColor(root.fleetRollup.peak)
                                            clickable: root.fleetRollup.peakId.length > 0
                                            onClicked: root.focusProvider(root.fleetRollup.peakId)
                                        }

                                        HeroStat {
                                            Layout.fillWidth: true
                                            statIcon: "check_circle"
                                            statLabel: t("card.active", "Active")
                                            statValue: String(root.successfulProviders.length)
                                            statAccent: Theme.success
                                        }

                                        HeroStat {
                                            Layout.fillWidth: true
                                            statIcon: "error"
                                            statLabel: t("card.attention", "Attention")
                                            statValue: String(root.errorProviders.length)
                                            statAccent: root.errorProviders.length > 0 ? Theme.warning : Theme.success
                                        }

                                        HeroStat {
                                            Layout.fillWidth: true
                                            visible: root.fleetRollup.count >= 2
                                            statIcon: "warning"
                                            statLabel: t("rollup.at_risk", "At risk")
                                            statValue: String(root.fleetRollup.atRisk)
                                            statAccent: root.fleetRollup.atRisk > 0 ? Theme.error : Theme.success
                                        }

                                        HeroStat {
                                            Layout.fillWidth: true
                                            readonly property bool fleet: root.fleetRollup.count >= 2
                                            visible: fleet ? root.fleetRollup.nextResetMs > 0 : !!(root.primaryWindow && root.primaryWindow.resetsAt)
                                            statIcon: "schedule"
                                            statLabel: fleet ? t("rollup.next_reset", "Next reset") : t("card.resets_in", "Resets in")
                                            statValue: fleet ? root.fleetNextResetLabel : (root.primaryWindow ? root.formatTimeUntil(root.primaryWindow.resetsAt) : "—")
                                            statAccent: root.heroAccent
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            visible: root.providers.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            RowLayout {
                                width: parent.width
                                spacing: Theme.spacingM

                                StyledText {
                                    Layout.fillWidth: true
                                    text: t("card.providers", "Providers")
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeLarge
                                    font.weight: Font.Bold
                                }

                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: providerCountLabel.implicitWidth + Theme.spacingM * 2
                                    implicitHeight: 28
                                    radius: 14
                                    color: Theme.withAlpha(root.heroAccent, 0.12)
                                    border.width: 1
                                    border.color: Theme.withAlpha(root.heroAccent, 0.24)

                                    StyledText {
                                        id: providerCountLabel
                                        anchors.centerIn: parent
                                        text: root.filteredDisplayProviders.length === 1 ? t("status.displayed", "{count} displayed", {
                                            count: root.filteredDisplayProviders.length
                                        }) : t("status.displayed_plural", "{count} displayed", {
                                            count: root.filteredDisplayProviders.length
                                        })
                                        color: root.heroAccent
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.DemiBold
                                    }
                                }

                                DActionButton {
                                    Layout.alignment: Qt.AlignVCenter
                                    iconName: root.allExpanded ? "unfold_less" : "unfold_more"
                                    iconColor: root.allExpanded ? Theme.primary : Theme.surfaceVariantText
                                    backgroundColor: Theme.withAlpha(Theme.primary, root.allExpanded ? 0.12 : 0.06)
                                    buttonSize: 30
                                    tooltipText: root.allExpanded ? t("card.collapse_all", "Collapse all") : t("card.expand_all", "Expand all")
                                    onClicked: {
                                        root.allExpanded = !root.allExpanded;
                                        if (root.allExpanded)
                                            root.focusedProviderId = "";
                                    }
                                }
                            }

                            DFilterChips {
                                width: parent.width
                                showCounts: true
                                model: [
                                    {
                                        label: t("filter.all", "All"),
                                        count: root.displayProviders.length
                                    },
                                    {
                                        label: t("filter.live", "Live"),
                                        count: root.successfulProviders.length
                                    },
                                    {
                                        label: t("filter.issues", "Issues"),
                                        count: root.errorProviders.length
                                    }
                                ]
                                onSelectionChanged: index => root.providerStatusFilter = index === 1 ? "live" : (index === 2 ? "issues" : "all")
                            }
                        }

                        StyledText {
                            visible: root.isLoading && root.providers.length === 0
                            width: parent.width
                            text: t("status.loading_usage", "Fetching provider usage data...")
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }

                        StyledRect {
                            visible: !root.isLoading && root.providers.length === 0
                            width: parent.width
                            radius: Theme.cornerRadius + 6
                            color: Theme.surfaceContainerHigh
                            border.width: 1
                            border.color: Theme.withAlpha(root.heroAccent, 0.18)
                            implicitHeight: emptyStateCol.implicitHeight + Theme.spacingL * 2

                            Column {
                                id: emptyStateCol
                                anchors.fill: parent
                                anchors.margins: Theme.spacingL
                                spacing: Theme.spacingM

                                RowLayout {
                                    width: parent.width
                                    spacing: Theme.spacingM

                                    Rectangle {
                                        Layout.alignment: Qt.AlignTop
                                        width: 36
                                        height: 36
                                        radius: 18
                                        color: Theme.withAlpha(root.heroAccent, 0.14)
                                        border.width: 1
                                        border.color: Theme.withAlpha(root.heroAccent, 0.28)

                                        DIcon {
                                            anchors.centerIn: parent
                                            name: "monitoring"
                                            size: 18
                                            color: root.heroAccent
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        StyledText {
                                            width: parent.width
                                            text: t("status.no_provider_data", "No provider data available. Check credentials and local provider CLIs.")
                                            color: Theme.surfaceText
                                            font.pixelSize: Theme.fontSizeMedium
                                            font.weight: Font.DemiBold
                                            wrapMode: Text.WordWrap
                                        }

                                        StyledText {
                                            width: parent.width
                                            text: t("status.no_data_hint", "Run your configured AI CLIs and refresh to populate usage windows.")
                                            color: Theme.surfaceVariantText
                                            font.pixelSize: Theme.fontSizeSmall
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }

                                Flow {
                                    width: parent.width
                                    spacing: Theme.spacingS

                                    BadgePill {
                                        label: t("card.refresh", "Refresh")
                                        iconName: "refresh"
                                        accentColor: Theme.primary
                                        emphasized: true
                                        onTapped: root.refresh()
                                    }

                                    // First-run path: find what is already set up
                                    // instead of guessing provider IDs.
                                    BadgePill {
                                        objectName: "empty-detect-providers"
                                        label: t("detect.title", "Detect providers")
                                        iconName: "travel_explore"
                                        accentColor: Theme.primary
                                        emphasized: true
                                        onTapped: root.detectProvidersOpen = true
                                    }

                                    BadgePill {
                                        label: root.t("settings.configured_count", "{count} configured", {
                                            count: root.selectedProviders.length
                                        })
                                        iconName: "playlist_add_check"
                                        accentColor: Theme.surfaceVariantText
                                    }
                                }
                            }
                        }

                        ProviderManager {
                            width: parent.width
                        }

                        DTextField {
                            visible: root.displayProviders.length > 5
                            width: parent.width
                            placeholderText: t("card.filter_providers", "Filter providers by name or source")
                            text: root.providerFilter
                            onTextChanged: root.providerFilter = text
                        }

                        Repeater {
                            id: providerCardsRepeater
                            model: root.filteredDisplayProviders

                            ProviderDashboardCard {
                                required property var modelData
                                provider: modelData
                            }
                        }
                    }
                }
            }

    component SurfaceButton: StyledRect {
        id: buttonRoot

        required property string iconName
        required property string label
        property string description: ""
        property bool compact: false
        property bool prominent: false
        property bool actionEnabled: true

        signal triggered

        implicitWidth: compact ? Math.max(104, buttonLabel.implicitWidth + 24 + Theme.spacingXS + Theme.spacingS * 2 + 2) : 176
        implicitHeight: compact ? 40 : (description.length > 0 ? 56 : 48)
        radius: Theme.cornerRadius
        color: {
            if (!actionEnabled) {
                return Theme.surfaceContainer;
            }
            if (prominent) {
                return Theme.primaryContainer;
            }
            return buttonMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer;
        }
        border.width: 1
        border.color: {
            if (buttonRoot.activeFocus) {
                return Theme.primary;
            }
            if (prominent) {
                return Theme.withAlpha(Theme.primary, 0.38);
            }
            return buttonMouse.containsMouse ? Theme.withAlpha(Theme.surfaceText, 0.18) : Theme.outlineVariant;
        }
        opacity: actionEnabled ? 1 : 0.54
        scale: actionEnabled && buttonMouse.containsMouse ? 1.01 : 1.0
        clip: true

        Behavior on color {
            ColorAnimation {
                duration: SettingsData.reduceMotion ? 0 : 140
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: SettingsData.reduceMotion ? 0 : 140
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: SettingsData.reduceMotion ? 0 : 140
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: compact ? Theme.spacingS : Theme.spacingM
            anchors.rightMargin: compact ? Theme.spacingS : Theme.spacingM
            anchors.topMargin: compact ? Theme.spacingXS : Theme.spacingM
            anchors.bottomMargin: compact ? Theme.spacingXS : Theme.spacingM
            spacing: compact ? Theme.spacingXS : Theme.spacingS

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                width: compact ? 24 : 32
                height: compact ? 24 : 32
                radius: width / 2
                color: buttonRoot.prominent ? Theme.withAlpha(Theme.primary, 0.18) : Theme.withAlpha(Theme.surfaceText, 0.08)

                DIcon {
                    anchors.centerIn: parent
                    name: buttonRoot.iconName
                    size: compact ? 14 : 18
                    color: buttonRoot.prominent ? Theme.primary : Theme.surfaceText
                }
            }

            Column {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: description.length > 0 && !compact ? 2 : 0

                StyledText {
                    id: buttonLabel
                    width: parent.width
                    text: buttonRoot.label
                    wrapMode: Text.NoWrap
                    color: buttonRoot.prominent ? Theme.primary : Theme.surfaceText
                    font.pixelSize: compact ? Theme.fontSizeSmall : Theme.fontSizeMedium
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                StyledText {
                    visible: !compact && buttonRoot.description.length > 0
                    width: parent.width
                    text: buttonRoot.description
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall - 1
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            enabled: buttonRoot.actionEnabled
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor
            onClicked: buttonRoot.triggered()
        }
    }

    component BadgePill: StyledRect {
        id: pill

        required property string label
        property string iconName: "circle"
        property color accentColor: Theme.primary
        property bool emphasized: false
        signal tapped

        implicitWidth: pillRow.implicitWidth + Theme.spacingM * 2
        implicitHeight: 28
        radius: 999
        color: emphasized ? Theme.withAlpha(accentColor, 0.16) : Theme.withAlpha(accentColor, 0.1)
        border.width: 1
        border.color: Theme.withAlpha(accentColor, emphasized ? 0.3 : 0.18)

        TapHandler {
            onTapped: pill.tapped()
        }

        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: Theme.spacingXS

            DIcon {
                visible: pill.iconName.length > 0
                name: pill.iconName
                size: 12
                color: pill.accentColor
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: pill.label
                color: pill.accentColor
                font.pixelSize: Theme.fontSizeSmall - 1
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    component InfoPill: StyledRect {
        id: ipill

        required property string label
        required property string value
        property color accentColor: Theme.primary
        property string iconName: ""

        implicitWidth: Math.min(ipillRow.implicitWidth + Theme.spacingM * 2, parent ? parent.width : 9999)
        implicitHeight: 26
        radius: 999
        color: Theme.withAlpha(accentColor, 0.08)
        border.width: 1
        border.color: Theme.withAlpha(accentColor, 0.16)

        Row {
            id: ipillRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingM
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            DIcon {
                visible: ipill.iconName.length > 0
                name: ipill.iconName
                size: 12
                color: ipill.accentColor
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                text: ipill.label
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall - 1
                font.weight: Font.Medium
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                width: Math.min(implicitWidth, ipillRow.width - x)
                text: ipill.value.length > 0 ? ipill.value : "—"
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall - 1
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // Credits, extra usage, spend controls and limit resets for providers that
    // report them (Claude and Codex). Hidden for everything else.
    component AccountExtrasPanel: StyledRect {
        id: extras

        required property var provider
        property color accentColor: Theme.primary
        readonly property string providerId: provider ? String(provider.provider || "") : ""
        readonly property var billing: root.providerBilling(provider)
        readonly property var resets: root.providerResets(provider)
        readonly property var extra: billing && billing.extraUsage && typeof billing.extraUsage === "object" ? billing.extraUsage : null
        readonly property var credits: billing && billing.credits && typeof billing.credits === "object" ? billing.credits : null
        readonly property var spendControl: billing && billing.spendControl && typeof billing.spendControl === "object" ? billing.spendControl : null
        // Claude credits carry money; Codex credits are a plain count.
        readonly property bool moneyCredits: !!credits && credits.currency !== undefined
        readonly property bool showCredits: !!credits && (moneyCredits
            ? (Number(credits.balance) > 0 || Number(credits.promo) > 0)
            : (credits.unlimited === true || credits.hasCredits === true || Number(credits.balance) > 0))
        readonly property bool showSpend: !!extra && extra.limit !== null && extra.limit !== undefined && Number(extra.limit) > 0
        readonly property var lastResult: root.lastResetResult && root.lastResetResult.provider === providerId ? root.lastResetResult : null

        objectName: "account-extras-" + providerId
        visible: billing !== null || resets !== null
        radius: Theme.cornerRadius + 2
        color: Theme.withAlpha(accentColor, 0.05)
        border.width: 1
        border.color: Theme.withAlpha(accentColor, 0.18)
        implicitHeight: extrasCol.implicitHeight + Theme.spacingL * 2

        Column {
            id: extrasCol
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            RowLayout {
                width: parent.width
                spacing: Theme.spacingS

                DIcon {
                    name: "account_balance_wallet"
                    size: 18
                    color: extras.accentColor
                }

                StyledText {
                    Layout.fillWidth: true
                    text: t("extras.title", "Credits & limit resets")
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                BadgePill {
                    visible: !!extras.extra
                    label: extras.extra && extras.extra.enabled
                        ? (extras.extra.limitReached ? t("extras.extra_limit_reached", "Extra usage · limit reached") : t("card.extra_usage_on", "Extra usage on"))
                        : t("extras.extra_off", "Extra usage off")
                    iconName: extras.extra && extras.extra.enabled ? "add_circle" : "do_not_disturb_on"
                    accentColor: extras.extra && extras.extra.enabled ? (extras.extra.limitReached ? Theme.error : Theme.warning) : Theme.surfaceVariantText
                }
            }

            GridLayout {
                width: parent.width
                columns: width < 420 ? 1 : (width < 640 ? 2 : 3)
                columnSpacing: Theme.spacingM
                rowSpacing: Theme.spacingM

                MetricTile {
                    Layout.fillWidth: true
                    visible: extras.showSpend
                    label: t("extras.monthly_limit", "Monthly spend limit")
                    value: extras.extra ? root.formatMoney(extras.extra.limit, extras.extra.currency) : ""
                    accentColor: extras.accentColor
                }
                MetricTile {
                    Layout.fillWidth: true
                    visible: extras.showSpend
                    label: t("extras.spent", "Spent this month")
                    value: extras.extra ? root.formatMoney(extras.extra.used || 0, extras.extra.currency) : ""
                    accentColor: extras.extra && extras.extra.limitReached ? Theme.error : extras.accentColor
                }
                MetricTile {
                    Layout.fillWidth: true
                    visible: extras.showCredits
                    label: extras.moneyCredits ? t("extras.usage_credits", "Usage credits") : t("card.credits", "Credits")
                    value: {
                        const c = extras.credits;
                        if (!c)
                            return "";
                        if (extras.moneyCredits)
                            return root.formatMoney(c.balance, c.currency);
                        return c.unlimited ? t("extras.unlimited", "Unlimited") : String(c.balance ?? "—");
                    }
                    accentColor: Theme.success
                }
                MetricTile {
                    Layout.fillWidth: true
                    visible: !!extras.spendControl
                    label: t("extras.spend_control", "Spend control")
                    value: extras.spendControl ? `${extras.spendControl.used ?? "—"} / ${extras.spendControl.limit ?? "—"}` : ""
                    accentColor: extras.billing && extras.billing.spendControlReached ? Theme.error : extras.accentColor
                }
            }

            UsageBar {
                width: parent.width
                visible: extras.showSpend && !!extras.extra && extras.extra.enabled
                label: t("extras.monthly_spend", "Monthly spend")
                quota: false
                percent: extras.showSpend ? Math.min(100, (Number(extras.extra.used) || 0) / Number(extras.extra.limit) * 100) : 0
                aside: extras.showSpend ? `${root.formatMoney(extras.extra.used || 0, extras.extra.currency)} / ${root.formatMoney(extras.extra.limit, extras.extra.currency)}` : ""
                accentColor: root.getUsageColor(percent)
            }

            Row {
                width: parent.width
                visible: extras.moneyCredits && Number(extras.credits.promo) > 0
                spacing: Theme.spacingXS

                DIcon {
                    name: "redeem"
                    size: 14
                    color: Theme.success
                }

                StyledText {
                    width: parent.width - 14 - Theme.spacingXS
                    wrapMode: Text.WordWrap
                    text: {
                        const c = extras.credits;
                        if (!c)
                            return "";
                        const note = t("extras.promo_note", "{amount} promotional · available for any task. Promotional credits are used before purchased credits.", {amount: root.formatMoney(c.promo, c.currency)});
                        const date = root.formatShortDate(c.expiresAt);
                        return date.length > 0 ? `${note} ${t("extras.expires_on", "Expires {date}.", {date: date})}` : note;
                    }
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall
                }
            }

            Column {
                visible: extras.resets !== null
                width: parent.width
                spacing: Theme.spacingS

                RowLayout {
                    width: parent.width
                    spacing: Theme.spacingS

                    StyledText {
                        Layout.fillWidth: true
                        text: t("extras.limit_resets", "Limit resets")
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.DemiBold
                    }

                    BadgePill {
                        visible: !!extras.resets && extras.resets.available > 0
                        label: extras.resets ? t("resets.available", "{count} available", {count: extras.resets.available}) : ""
                        iconName: "restart_alt"
                        accentColor: extras.resets && extras.resets.usableNow ? Theme.warning : Theme.surfaceVariantText
                    }
                }

                StyledText {
                    width: parent.width
                    visible: !!extras.resets && extras.resets.items.length === 0
                    wrapMode: Text.WordWrap
                    text: root.resetBlockedText(extras.resets)
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall
                }

                Repeater {
                    model: extras.resets ? extras.resets.items : []

                    StyledRect {
                        required property var modelData
                        readonly property bool ready: modelData.usableNow === true && modelData.paused !== true
                        width: extrasCol.width
                        radius: Theme.cornerRadius
                        color: Theme.withAlpha(ready ? Theme.warning : Theme.surfaceText, 0.05)
                        border.width: 1
                        border.color: Theme.withAlpha(ready ? Theme.warning : Theme.surfaceText, 0.16)
                        implicitHeight: grantRow.implicitHeight + Theme.spacingS * 2

                        RowLayout {
                            id: grantRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: Theme.spacingS
                            spacing: Theme.spacingS

                            DIcon {
                                name: "restart_alt"
                                size: 18
                                color: parent.parent.ready ? Theme.warning : Theme.surfaceVariantText
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    width: parent.width
                                    text: modelData.title && String(modelData.title).length > 0 ? String(modelData.title) : t("resets.item", "Limit reset")
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeSmall + 1
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: {
                                        const parts = [];
                                        const left = Number(modelData.resetsLeft);
                                        if (left > 1)
                                            parts.push(t("resets.left", "{count} left", {count: left}));
                                        const date = root.formatShortDate(modelData.expiresAt);
                                        if (date.length > 0) {
                                            const until = root.formatTimeUntil(modelData.expiresAt);
                                            parts.push(until.length > 0 ? t("resets.expires_in", "expires {date} · in {time}", {date: date, time: until}) : t("resets.expires", "expires {date}", {date: date}));
                                        }
                                        if (modelData.description)
                                            parts.push(String(modelData.description));
                                        return parts.join(" · ");
                                    }
                                    visible: text.length > 0
                                    color: Theme.surfaceVariantText
                                    font.pixelSize: Theme.fontSizeSmall
                                }
                            }

                            BadgePill {
                                label: parent.parent.ready ? t("resets.ready", "Ready") : (modelData.paused ? t("resets.paused_short", "Paused") : t("resets.at_limit_short", "At a limit"))
                                iconName: parent.parent.ready ? "bolt" : "schedule"
                                accentColor: parent.parent.ready ? Theme.warning : Theme.surfaceVariantText
                            }
                        }
                    }
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.spacingS

                    StyledText {
                        Layout.fillWidth: true
                        visible: !!extras.resets && extras.resets.items.length > 0 && !extras.resets.usableNow
                        wrapMode: Text.WordWrap
                        text: root.resetBlockedText(extras.resets)
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    Item {
                        Layout.fillWidth: true
                        visible: !(!!extras.resets && extras.resets.items.length > 0 && !extras.resets.usableNow)
                    }

                    SurfaceButton {
                        objectName: "use-reset-" + extras.providerId
                        visible: !!extras.resets && extras.resets.available > 0
                        compact: true
                        iconName: "restart_alt"
                        label: t("resets.use", "Use a reset")
                        actionEnabled: !!extras.resets && extras.resets.usableNow && root.resettingProviderId === ""
                        onTriggered: root.confirmResetProviderId = extras.providerId
                    }
                }

                StyledRect {
                    visible: extras.lastResult !== null && root.confirmResetProviderId !== extras.providerId
                    readonly property bool ok: !!extras.lastResult && extras.lastResult.result === "reset"
                    width: parent.width
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(ok ? Theme.success : Theme.error, 0.08)
                    border.width: 1
                    border.color: Theme.withAlpha(ok ? Theme.success : Theme.error, 0.24)
                    implicitHeight: resultRow.implicitHeight + Theme.spacingS * 2

                    Row {
                        id: resultRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Theme.spacingS
                        spacing: Theme.spacingXS

                        DIcon {
                            name: parent.parent.ok ? "check_circle" : "info"
                            size: 16
                            color: parent.parent.ok ? Theme.success : Theme.error
                        }

                        StyledText {
                            width: parent.width - 16 - Theme.spacingXS
                            wrapMode: Text.WordWrap
                            text: root.resetResultText(extras.lastResult)
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
            }
        }
    }

    // Confirmation for a consumable limit reset, drawn over the dashboard.
    // It stays open through the request and shows the outcome, so a reset is
    // never used without the user seeing what happened.
    // Sheet over the dashboard for "Detect providers" (header magnifier and
    // the empty state). The panel scans on open; tracking closes the sheet
    // shortly after the confirmation so the new cards come into view.
    component DetectProvidersOverlay: Item {
        id: detectOverlay

        function close() {
            root.detectProvidersOpen = false;
        }

        visible: root.detectProvidersOpen
        onVisibleChanged: {
            closeAfterApply.stop();
            if (visible) {
                detectPanel.reset();
                detectPanel.scan();
                forceActiveFocus();
            }
        }
        Keys.onEscapePressed: close()

        Timer {
            id: closeAfterApply
            interval: 1600
            onTriggered: detectOverlay.close()
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.cornerRadius + 4
            color: Theme.withAlpha(Theme.surface, 0.72)

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: detectOverlay.close()
                onWheel: wheel => wheel.accepted = true
            }
        }

        StyledRect {
            id: detectDialog
            objectName: "detect-providers-dialog"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Theme.spacingL
            width: Math.min(parent.width - Theme.spacingL * 2, 520)
            height: Math.min(parent.height - Theme.spacingL * 2, detectPanel.implicitHeight + Theme.spacingL * 2)
            radius: Theme.cornerRadius + 4
            color: Theme.surfaceContainerHigh
            border.width: 1
            border.color: Theme.withAlpha(Theme.primary, 0.3)
            clip: true

            // Swallow clicks so they do not reach the scrim.
            MouseArea {
                anchors.fill: parent
                onWheel: wheel => wheel.accepted = true
            }

            // Fills the sheet up to its height; past that the results scroll
            // and the title and the actions stay in view.
            DetectProvidersPanel {
                id: detectPanel
                objectName: "dashboard-detect-panel"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingL
                maxHeight: detectOverlay.height - Theme.spacingL * 4
                closable: true
                healthScript: root.providerHealthScript
                catalog: root.detectCatalog
                trackedIds: root.selectedProviders
                translate: root.t
                locale: root.i18nLocale
                logoColor: root.providerLogoColor
                onCloseRequested: detectOverlay.close()
                // "Scan again" right after tracking keeps the sheet open.
                onPhaseChanged: if (phase !== "applied")
                    closeAfterApply.stop()
                onApplyRequested: ids => {
                    root.addProviders(ids);
                    closeAfterApply.restart();
                }
            }
        }
    }

    component ResetConfirmOverlay: Item {
        id: overlay

        readonly property string providerId: root.confirmResetProviderId
        readonly property var provider: {
            const list = root.providers || [];
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].provider === providerId)
                    return list[i];
            }
            return null;
        }
        readonly property var resets: root.providerResets(provider)
        readonly property string name: providerId.length > 0 ? root.providerName(providerId) : ""
        readonly property bool running: providerId.length > 0 && root.resettingProviderId === providerId
        property bool submitted: false
        readonly property var result: submitted && !running && root.lastResetResult && root.lastResetResult.provider === providerId ? root.lastResetResult : null
        readonly property var usage: provider && provider.usage ? provider.usage : null
        readonly property real sessionPercent: usage && usage.primary ? Number(usage.primary.usedPercent) || 0 : 0
        readonly property real weeklyPercent: usage && usage.secondary ? Number(usage.secondary.usedPercent) || 0 : 0
        readonly property var nextItem: {
            const items = resets ? resets.items : [];
            for (let i = 0; i < items.length; i++) {
                if (items[i].usableNow && !items[i].paused)
                    return items[i];
            }
            return items.length > 0 ? items[0] : null;
        }

        function close() {
            if (running)
                return;
            submitted = false;
            root.confirmResetProviderId = "";
        }

        visible: providerId.length > 0
        onVisibleChanged: {
            if (visible) {
                submitted = false;
                forceActiveFocus();
            }
        }
        Keys.onEscapePressed: close()

        Rectangle {
            anchors.fill: parent
            radius: Theme.cornerRadius + 4
            color: Theme.withAlpha(Theme.surface, 0.72)

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: overlay.close()
                onWheel: wheel => wheel.accepted = true
            }
        }

        StyledRect {
            id: dialog
            objectName: "reset-confirm-dialog"
            anchors.centerIn: parent
            width: Math.min(parent.width - Theme.spacingL * 2, 460)
            radius: Theme.cornerRadius + 4
            color: Theme.surfaceContainerHigh
            border.width: 1
            border.color: Theme.withAlpha(Theme.warning, 0.4)
            implicitHeight: dialogCol.implicitHeight + Theme.spacingL * 2

            // Swallow clicks so they do not reach the scrim.
            MouseArea {
                anchors.fill: parent
            }

            Column {
                id: dialogCol
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingM

                RowLayout {
                    width: parent.width
                    spacing: Theme.spacingS

                    DIcon {
                        name: overlay.result ? (overlay.result.result === "reset" ? "check_circle" : "info") : "restart_alt"
                        size: 24
                        color: overlay.result ? (overlay.result.result === "reset" ? Theme.success : Theme.error) : Theme.warning
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: overlay.result
                            ? (overlay.result.result === "reset" ? t("resets.done_title", "Limits reset") : t("resets.failed_title", "No reset used"))
                            : t("resets.confirm_title", "Use a limit reset for {provider}?", {provider: overlay.name})
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Bold
                        wrapMode: Text.WordWrap
                    }
                }

                StyledText {
                    width: parent.width
                    visible: !overlay.result
                    wrapMode: Text.WordWrap
                    text: {
                        const count = overlay.resets ? overlay.resets.available : 0;
                        return t("resets.confirm_body", "{provider} refills your usage limits now. This uses 1 reset: {count} available, {after} left afterwards.", {provider: overlay.name, count: count, after: Math.max(0, count - 1)});
                    }
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                }

                StyledRect {
                    visible: !overlay.result && overlay.usage !== null
                    width: parent.width
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceText, 0.04)
                    implicitHeight: usageCol.implicitHeight + Theme.spacingS * 2

                    Column {
                        id: usageCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Theme.spacingS
                        spacing: Theme.spacingXS

                        StyledText {
                            width: parent.width
                            text: t("resets.current_usage", "Used now: session {session}% · weekly {weekly}%", {session: Math.round(overlay.sessionPercent), weekly: Math.round(overlay.weeklyPercent)})
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.DemiBold
                        }

                        StyledText {
                            width: parent.width
                            visible: Math.max(overlay.sessionPercent, overlay.weeklyPercent) < 50
                            wrapMode: Text.WordWrap
                            text: t("resets.low_usage", "Your limits are mostly unused, so a reset now gives back little. Consider keeping it for when you hit a limit.")
                            color: Theme.warning
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }

                Column {
                    visible: !overlay.result
                    width: parent.width
                    spacing: Theme.spacingXS

                    Repeater {
                        model: {
                            const lines = [
                                t("resets.disclaimer_consumable", "Resets are consumable: once used, a reset cannot be undone or given back."),
                                t("resets.disclaimer_provider", "{provider} decides what a reset refills and when it can be used. AiOverviewControl only sends the request with your local sign-in.", {provider: overlay.name}),
                                t("resets.disclaimer_refusal", "If no limit needs a reset, {provider} should refuse the request without using one.", {provider: overlay.name})
                            ];
                            const date = overlay.nextItem ? root.formatShortDate(overlay.nextItem.expiresAt) : "";
                            if (date.length > 0)
                                lines.push(t("resets.disclaimer_expiry", "This reset expires {date}; unused resets are lost after that.", {date: date}));
                            return lines;
                        }

                        Row {
                            required property string modelData
                            width: parent.width
                            spacing: Theme.spacingXS

                            DIcon {
                                name: "info"
                                size: 13
                                color: Theme.surfaceVariantText
                            }

                            StyledText {
                                width: parent.width - 13 - Theme.spacingXS
                                wrapMode: Text.WordWrap
                                text: modelData
                                color: Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSizeSmall
                            }
                        }
                    }
                }

                StyledText {
                    width: parent.width
                    visible: !!overlay.result
                    wrapMode: Text.WordWrap
                    text: root.resetResultText(overlay.result)
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                }

                RowLayout {
                    width: parent.width
                    spacing: Theme.spacingS

                    Item {
                        Layout.fillWidth: true
                    }

                    SurfaceButton {
                        visible: !overlay.result
                        compact: true
                        iconName: "close"
                        label: t("resets.cancel", "Keep it")
                        actionEnabled: !overlay.running
                        onTriggered: overlay.close()
                    }

                    SurfaceButton {
                        objectName: "reset-confirm-button"
                        visible: !overlay.result
                        compact: true
                        prominent: true
                        iconName: overlay.running ? "progress_activity" : "restart_alt"
                        label: overlay.running ? t("resets.running", "Resetting…") : t("resets.confirm", "Use 1 reset")
                        actionEnabled: !overlay.running && !!overlay.resets && overlay.resets.usableNow && root.resettingProviderId === ""
                        onTriggered: {
                            overlay.submitted = true;
                            root.resetProviderLimits(overlay.providerId);
                        }
                    }

                    SurfaceButton {
                        visible: !!overlay.result
                        compact: true
                        prominent: true
                        iconName: "check"
                        label: t("resets.close", "Close")
                        onTriggered: overlay.close()
                    }
                }
            }
        }
    }

    component MetricTile: Rectangle {
        id: tile

        required property string label
        required property string value
        property color accentColor: Theme.primary
        property bool multilineValue: false

        implicitHeight: multilineValue ? 68 : 58
        radius: Theme.cornerRadius
        color: Theme.withAlpha(accentColor, 0.055)
        border.width: 1
        border.color: Theme.withAlpha(accentColor, 0.16)
        clip: true

        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingXS
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: parent.height - Theme.spacingS * 2
            radius: width / 2
            color: Theme.withAlpha(accentColor, 0.78)
        }

        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            width: parent.width * 0.32
            height: parent.height
            opacity: 0.42
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Theme.withAlpha(accentColor, 0.12)
                }
                GradientStop {
                    position: 1.0
                    color: Theme.withAlpha(accentColor, 0.0)
                }
            }
        }

        Column {
            id: tileCol
            anchors.fill: parent
            anchors.margins: Theme.spacingS
            spacing: 4

            StyledText {
                width: parent.width
                text: tile.label
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall - 1
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            StyledText {
                width: parent.width
                text: tile.value.length > 0 ? tile.value : "—"
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall + 1
                font.weight: Font.Bold
                maximumLineCount: tile.multilineValue ? 2 : 1
                wrapMode: tile.multilineValue ? Text.WrapAnywhere : Text.NoWrap
                elide: Text.ElideRight
            }
        }
    }

    component ProgressRing: Item {
        id: ring

        property real percent: 0
        property real thickness: 6
        property color accentColor: Theme.primary
        property color trackColor: Theme.withAlpha(Theme.surfaceText, 0.08)
        // Indirection so the arc sweeps smoothly instead of snapping when new
        // data lands.
        property real animatedPercent: percent

        Behavior on animatedPercent {
            NumberAnimation {
                duration: SettingsData.reduceMotion ? 0 : 420
                easing.type: Easing.OutCubic
            }
        }

        onAnimatedPercentChanged: ringCanvas.requestPaint()
        onAccentColorChanged: ringCanvas.requestPaint()
        onTrackColorChanged: ringCanvas.requestPaint()
        onWidthChanged: ringCanvas.requestPaint()
        onHeightChanged: ringCanvas.requestPaint()

        Canvas {
            id: ringCanvas
            anchors.fill: parent
            antialiasing: true
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const cx = width / 2;
                const cy = height / 2;
                const radius = Math.min(width, height) / 2 - ring.thickness / 2;
                if (radius <= 0)
                    return;
                const start = -Math.PI / 2;
                const sweep = Math.max(0, Math.min(1, ring.animatedPercent / 100)) * Math.PI * 2;
                ctx.lineWidth = ring.thickness;
                ctx.lineCap = "round";
                ctx.strokeStyle = String(ring.trackColor);
                ctx.beginPath();
                ctx.arc(cx, cy, radius, 0, Math.PI * 2);
                ctx.stroke();
                if (sweep > 0.001) {
                    ctx.strokeStyle = String(ring.accentColor);
                    ctx.beginPath();
                    ctx.arc(cx, cy, radius, start, start + sweep);
                    ctx.stroke();
                }
            }
        }
    }

    component Sparkline: Item {
        id: spark

        // Points are {t: epochSeconds, p: percent} objects, oldest first.
        property var points: []
        property color lineColor: Theme.primary
        property int hoverIndex: -1

        readonly property real pad: 3
        readonly property real stepX: points && points.length > 1 ? (width - pad * 2) / (points.length - 1) : 0

        function pointPercent(index) {
            const entry = (points || [])[index];
            return Number(entry && entry.p !== undefined ? entry.p : entry) || 0;
        }

        function pointTime(index) {
            const entry = (points || [])[index];
            return entry && entry.t ? Number(entry.t) * 1000 : 0;
        }

        // Left-to-right draw-in on first show.
        property real reveal: 0
        NumberAnimation on reveal {
            from: 0
            to: 1
            duration: SettingsData.reduceMotion ? 0 : 700
            easing.type: Easing.OutCubic
        }
        onRevealChanged: if (reveal >= 1) sparkCanvas.requestPaint()

        onPointsChanged: sparkCanvas.requestPaint()
        onLineColorChanged: sparkCanvas.requestPaint()
        onHoverIndexChanged: sparkCanvas.requestPaint()
        onWidthChanged: sparkCanvas.requestPaint()
        onHeightChanged: sparkCanvas.requestPaint()

        // Reveal a fixed-size texture with a scene graph clip. Repaint only
        // for data, hover, geometry or the final point marker.
        Item {
            width: spark.width * spark.reveal
            height: spark.height
            clip: spark.reveal < 1
            Canvas {
                id: sparkCanvas
                objectName: spark.objectName + "-canvas"
                width: spark.width
                height: spark.height

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const pts = spark.points || [];
                    if (pts.length < 2 || width <= 4 || height <= 4)
                        return;
                    const pad = spark.pad;
                    const w = width - pad * 2;
                    const h = height - pad * 2;
                    let max = 10;
                    for (let i = 0; i < pts.length; i++)
                        max = Math.max(max, spark.pointPercent(i));
                    const stepX = w / (pts.length - 1);
                    const yFor = v => pad + h - (Math.max(0, Math.min(max, v)) / max) * h;
                    const c = spark.lineColor;

                    // Faint mid and base guides give the line a scale.
                    ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.12);
                    ctx.lineWidth = 1;
                    ctx.setLineDash([3, 4]);
                    ctx.beginPath();
                    ctx.moveTo(pad, pad + h / 2 + 0.5);
                    ctx.lineTo(pad + w, pad + h / 2 + 0.5);
                    ctx.stroke();
                    ctx.setLineDash([]);
                    ctx.beginPath();
                    ctx.moveTo(pad, pad + h + 0.5);
                    ctx.lineTo(pad + w, pad + h + 0.5);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(pad, yFor(spark.pointPercent(0)));
                    for (let i = 1; i < pts.length; i++)
                        ctx.lineTo(pad + i * stepX, yFor(spark.pointPercent(i)));
                    const line = String(spark.lineColor);
                    ctx.strokeStyle = line;
                    ctx.lineWidth = 2;
                    ctx.lineJoin = "round";
                    ctx.lineCap = "round";
                    ctx.stroke();

                    // Soft area fill under the line
                    ctx.lineTo(pad + w, pad + h);
                    ctx.lineTo(pad, pad + h);
                    ctx.closePath();
                    const area = ctx.createLinearGradient(0, pad, 0, pad + h);
                    area.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 0.26));
                    area.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0.0));
                    ctx.fillStyle = area;
                    ctx.fill();

                    if (spark.hoverIndex >= 0) {
                        const hx = pad + spark.hoverIndex * stepX;
                        ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.4);
                        ctx.lineWidth = 1;
                        ctx.beginPath();
                        ctx.moveTo(hx, pad);
                        ctx.lineTo(hx, pad + h);
                        ctx.stroke();
                    }

                    // Highlighted (hovered) or last point dot
                    const dotIndex = spark.hoverIndex >= 0 && spark.hoverIndex < pts.length ? spark.hoverIndex : pts.length - 1;
                    ctx.beginPath();
                    const dotX = pad + dotIndex * stepX;
                    const dotY = yFor(spark.pointPercent(dotIndex));
                    if (spark.reveal >= 1) {
                        ctx.beginPath();
                        ctx.arc(dotX, dotY, spark.hoverIndex >= 0 ? 6 : 5, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(c.r, c.g, c.b, 0.22);
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(dotX, dotY, spark.hoverIndex >= 0 ? 3.4 : 2.6, 0, Math.PI * 2);
                        ctx.fillStyle = line;
                        ctx.fill();
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onPositionChanged: mouse => {
                if (spark.stepX <= 0)
                    return;
                const index = Math.round((mouse.x - spark.pad) / spark.stepX);
                spark.hoverIndex = Math.max(0, Math.min((spark.points || []).length - 1, index));
            }
            onExited: spark.hoverIndex = -1
        }

        Rectangle {
            visible: spark.hoverIndex >= 0
            x: Math.max(0, Math.min(parent.width - width, spark.pad + spark.hoverIndex * spark.stepX - width / 2))
            y: -height - 2
            implicitWidth: hoverLabel.implicitWidth + Theme.spacingS * 2
            implicitHeight: 20
            radius: 10
            color: Theme.surfaceContainerHighest
            border.width: 1
            border.color: Theme.withAlpha(spark.lineColor, 0.4)

            StyledText {
                id: hoverLabel
                anchors.centerIn: parent
                text: spark.hoverIndex >= 0 ? `${Math.round(spark.pointPercent(spark.hoverIndex))}%${spark.pointTime(spark.hoverIndex) > 0 ? " · " + Qt.formatDateTime(new Date(spark.pointTime(spark.hoverIndex)), "hh:mm") : ""}` : ""
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall - 1
                font.weight: Font.DemiBold
            }
        }
    }

    component HeroStat: Item {
        id: heroStat

        required property string statIcon
        required property string statLabel
        required property string statValue
        property color statAccent: Theme.primary
        // >= 0 swaps the icon tile for a progress ring of that percent.
        property real ringPercent: -1
        property bool clickable: false

        signal clicked

        implicitWidth: statRow.implicitWidth
        implicitHeight: statRow.implicitHeight

        // Brief bump whenever the figure changes, so a refresh reads as live.
        onStatValueChanged: valuePulse.restart()

        Row {
            id: statRow
            spacing: Theme.spacingS
            opacity: statMouse.containsMouse ? 0.8 : 1
            Behavior on opacity {
                NumberAnimation {
                    duration: SettingsData.reduceMotion ? 0 : 120
                }
            }

            Rectangle {
                width: 34
                height: 34
                radius: heroStat.ringPercent >= 0 ? 17 : 11
                color: Theme.withAlpha(heroStat.statAccent, heroStat.ringPercent >= 0 ? 0 : 0.12)
                border.width: heroStat.ringPercent >= 0 ? 0 : 1
                border.color: Theme.withAlpha(heroStat.statAccent, 0.2)
                anchors.verticalCenter: parent.verticalCenter
                Behavior on color {
                    ColorAnimation {
                        duration: SettingsData.reduceMotion ? 0 : 300
                    }
                }

                ProgressRing {
                    anchors.fill: parent
                    visible: heroStat.ringPercent >= 0
                    percent: Math.max(0, heroStat.ringPercent)
                    thickness: 4
                    accentColor: heroStat.statAccent
                }

                DIcon {
                    anchors.centerIn: parent
                    name: heroStat.statIcon
                    size: heroStat.ringPercent >= 0 ? 14 : 16
                    color: heroStat.statAccent
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                StyledText {
                    id: statValueText
                    text: heroStat.statValue
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Bold
                    transformOrigin: Item.Left

                    SequentialAnimation {
                        id: valuePulse
                        NumberAnimation {
                            target: statValueText
                            property: "scale"
                            to: 1.12
                            duration: SettingsData.reduceMotion ? 0 : 110
                            easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            target: statValueText
                            property: "scale"
                            to: 1.0
                            duration: SettingsData.reduceMotion ? 0 : 260
                            easing.type: Easing.OutBack
                        }
                    }
                }

                StyledText {
                    // In a narrow grid cell the label elides instead of overflowing.
                    width: Math.min(implicitWidth, Math.max(0, heroStat.width - 34 - Theme.spacingS))
                    text: heroStat.statLabel
                    color: heroStat.clickable && statMouse.containsMouse ? heroStat.statAccent : Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall - 1
                    font.underline: heroStat.clickable && statMouse.containsMouse
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: statMouse
            anchors.fill: parent
            enabled: heroStat.clickable
            hoverEnabled: enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: heroStat.clicked()
        }
    }

    component UsageBar: Column {
        id: usageBar
        required property string label
        required property real percent
        property string aside: ""
        property bool quota: true
        readonly property real displayPercent: quota ? root.quotaDisplayPercent(percent) : percent
        property color accentColor: root.getUsageColor(percent)
        // False for a plain reading: the amount alone, no bar to fill.
        property bool track: true
        // Pace of the window this bar draws (controller.paceFor), or null.
        // It adds no text to the bar: a tick marks where an even spend would
        // be by now, a flame appears only when the window is heading for
        // exhaustion before its reset, and the numbers wait behind hover.
        property var pace: null
        readonly property bool paceWarn: !!pace && pace.runsOut
        readonly property string paceText: root.paceTooltipText(pace)
        readonly property bool paceHovered: paceHover.hovered

        width: parent ? parent.width : implicitWidth
        spacing: 6

        HoverHandler {
            id: paceHover
            enabled: usageBar.paceText.length > 0
        }
        ToolTip.visible: usageBar.paceHovered && usageBar.paceText.length > 0
        ToolTip.delay: 400
        ToolTip.text: usageBar.paceText + "\n" + root.t("settings.pace_help", "The vertical line marks the share of quota expected at an even pace. The flame warns that usage may reach the limit before reset.")

        Row {
            width: parent.width
            spacing: Theme.spacingS

            StyledText {
                width: parent.width - valueRow.implicitWidth - Theme.spacingS
                text: usageBar.label
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall + 1
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Row {
                id: valueRow
                spacing: Theme.spacingXS

                DIcon {
                    objectName: "pace-flame"
                    visible: usageBar.paceWarn
                    name: "local_fire_department"
                    filled: true
                    size: Theme.fontSizeSmall + 2
                    color: Theme.warning
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    id: valueText
                    text: usageBar.aside.length > 0 ? usageBar.aside : (usageBar.quota ? root.quotaPercentText(usageBar.percent) : `${Math.round(usageBar.percent)}%`)
                    wrapMode: Text.NoWrap
                    color: usageBar.accentColor
                    Behavior on color {
                        ColorAnimation {
                            duration: SettingsData.reduceMotion ? 0 : 300
                        }
                    }
                    font.pixelSize: Theme.fontSizeSmall + 1
                    font.weight: Font.DemiBold
                }
            }
        }

        Item {
            visible: usageBar.track
            width: parent.width
            height: 8

            Rectangle {
                anchors.fill: parent
                radius: 4
                color: Theme.withAlpha(Theme.surfaceText, 0.075)
                border.width: 1
                border.color: Theme.withAlpha(Theme.surfaceText, 0.045)
                clip: true

                Rectangle {
                    id: usageFill
                    property bool grown: false
                    objectName: "usage-fill"
                    width: grown && usageBar.displayPercent > 0 ? Math.max(1, Math.min(1, usageBar.displayPercent / 100) * parent.width) : 0
                    height: parent.height
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0.0
                            color: Theme.withAlpha(usageBar.accentColor, 0.7)
                        }
                        GradientStop {
                            position: 1.0
                            color: usageBar.accentColor
                        }
                    }
                    Component.onCompleted: Qt.callLater(() => usageFill.grown = true)

                    Behavior on width {
                        NumberAnimation {
                            duration: SettingsData.reduceMotion ? 0 : 520
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            // Even-use tick: where the fill would stop if the quota were
            // spent evenly over the window. It overhangs the track by 2 px
            // on each side and carries a hairline outline, so it stays
            // readable over the empty track and over any fill colour. In
            // remaining-quota mode it sits at the remaining share instead.
            Rectangle {
                objectName: "pace-tick"
                visible: !!usageBar.pace
                readonly property real at: usageBar.pace ? root.quotaDisplayPercent(usageBar.pace.expected) / 100 : 0
                x: Math.max(0, Math.min(parent.width - width, at * parent.width - width / 2))
                y: -2
                width: 3
                height: parent.height + 4
                radius: 1.5
                color: Theme.withAlpha(Theme.surfaceText, 0.72)
                border.width: 1
                border.color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
                opacity: usageFill.grown ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: SettingsData.reduceMotion ? 0 : 320
                    }
                }
                Behavior on x {
                    NumberAnimation {
                        duration: SettingsData.reduceMotion ? 0 : 520
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    component ClaudeDailyBars: DailyBarChart {
        property var tokens: []
        property var costs: []
        width: parent ? parent.width : implicitWidth
        accent: Theme.primary
        bars: {
            const out = [];
            for (let i = 0; i < 7; i++) {
                out.push({
                    value: Number(tokens[i] || 0),
                    primary: root.formatTokens(tokens[i] || 0),
                    secondary: root.formatCost(costs[i] || 0),
                    label: root.dayLabels[i],
                    today: i === root.currentWeekdayIndex
                });
            }
            return out;
        }
    }

    component DailyBarChart: Row {
        id: chart

        property var bars: []
        property color accent: Theme.primary
        property real barHeight: 66
        readonly property real maxValue: {
            let top = 0;
            for (let i = 0; i < bars.length; i++)
                top = Math.max(top, Number(bars[i].value || 0));
            return top > 0 ? top : 1;
        }

        spacing: Theme.spacingS

        Repeater {
            model: chart.bars

            Column {
                id: barColumn
                required property var modelData
                required property int index
                width: (chart.width - chart.spacing * Math.max(0, chart.bars.length - 1)) / Math.max(1, chart.bars.length)
                spacing: 7

                Item {
                    id: barSlot
                    width: parent.width
                    height: chart.barHeight

                    readonly property bool today: !!barColumn.modelData.today
                    readonly property bool hovered: dayHover.containsMouse
                    readonly property color barAccent: today ? Theme.warning : chart.accent
                    readonly property real ratio: Number(barColumn.modelData.value || 0) / chart.maxValue
                    readonly property real cap: Theme.cornerRadius - 2
                    property bool grown: false

                    Component.onCompleted: {
                        if (visible && !SettingsData.reduceMotion && ratio > 0) growTimer.start();
                        else grown = true;
                    }

                    Timer {
                        id: growTimer
                        interval: 40 + barColumn.index * 45
                        onTriggered: barSlot.grown = true
                    }

                    Rectangle {
                        anchors.fill: parent
                        topLeftRadius: barSlot.cap
                        topRightRadius: barSlot.cap
                        color: Theme.withAlpha(barSlot.barAccent, barSlot.hovered ? 0.1 : 0.05)
                        Behavior on color {
                            ColorAnimation {
                                duration: SettingsData.reduceMotion ? 0 : 160
                            }
                        }
                    }

                    Rectangle {
                        id: barFill
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: barSlot.grown && barSlot.ratio > 0 ? Math.max(1, barSlot.ratio * parent.height) : 0
                        topLeftRadius: Math.min(barSlot.cap, height / 2)
                        topRightRadius: Math.min(barSlot.cap, height / 2)
                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: Theme.withAlpha(barSlot.barAccent, barSlot.today || barSlot.hovered ? 1.0 : 0.72)
                            }
                            GradientStop {
                                position: 1.0
                                color: Theme.withAlpha(barSlot.barAccent, barSlot.today || barSlot.hovered ? 0.78 : 0.42)
                            }
                        }

                        Behavior on height {
                            enabled: barSlot.visible && !SettingsData.reduceMotion
                            NumberAnimation {
                                duration: 520
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Rectangle {
                        // Baseline shared by every column.
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.withAlpha(barSlot.barAccent, 0.35)
                    }

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 4
                        y: barSlot.hovered ? 4 : 10
                        spacing: 0
                        opacity: barSlot.hovered ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: SettingsData.reduceMotion ? 0 : 160
                            }
                        }
                        Behavior on y {
                            NumberAnimation {
                                duration: SettingsData.reduceMotion ? 0 : 200
                                easing.type: Easing.OutCubic
                            }
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: barColumn.modelData.primary || ""
                            color: Theme.surfaceText
                            style: Text.Outline
                            styleColor: Theme.withAlpha(Theme.surfaceContainer, 0.6)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: text.length > 0
                            text: barColumn.modelData.secondary || ""
                            color: Theme.surfaceText
                            style: Text.Outline
                            styleColor: Theme.withAlpha(Theme.surfaceContainer, 0.6)
                            font.pixelSize: Theme.fontSizeSmall - 1
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: dayHover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }
                }

                StyledText {
                    width: parent.width
                    text: barColumn.modelData.label || ""
                    horizontalAlignment: Text.AlignHCenter
                    color: barSlot.today ? Theme.warning : (barSlot.hovered ? Theme.surfaceText : Theme.surfaceVariantText)
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: barSlot.today ? Font.Bold : Font.DemiBold
                    elide: Text.ElideRight
                }
            }
        }
    }

    component AccountBlock: StyledRect {
        id: acct
        property var account
        readonly property real worst: root.accountWorstPercent(account)
        readonly property color accent: root.getUsageColor(worst)
        readonly property var windows: root.accountWindows(account)
        width: parent ? parent.width : implicitWidth
        implicitHeight: acctCol.implicitHeight + Theme.spacingM * 2
        radius: Theme.cornerRadius + 2
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.withAlpha(accent, 0.28)

        Rectangle { // accent bar
            width: 3
            radius: 2
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: Theme.spacingS
            }
            color: acct.accent
        }

        Column {
            id: acctCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: Theme.spacingL + 5
                rightMargin: Theme.spacingM
                topMargin: Theme.spacingM
            }
            spacing: Theme.spacingS

            RowLayout {
                width: parent.width
                spacing: Theme.spacingS
                DIcon {
                    name: "deployed_code"
                    size: 16
                    color: acct.accent
                    Layout.alignment: Qt.AlignVCenter
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        text: root.accountLabel(acct.account)
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    StyledText {
                        text: root.accountEmailFor(acct.account)
                        visible: text.length > 0
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall - 2
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                }
                StyledText {
                    text: root.quotaPercentText(acct.worst)
                    color: acct.accent
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            StyledText { // concise family explanation; detailed mode keeps model labels self-explanatory
                width: parent.width
                visible: !!acct.account && !!acct.account.groupDescription && !root.showAntigravityModelDetails
                text: root.t("card.antigravity_families", "Quota families shared by Antigravity")
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall - 2
                wrapMode: Text.WordWrap
            }

            Repeater {
                model: acct.windows
                delegate: UsageBar {
                    required property var modelData
                    required property int index
                    objectName: "account-window-" + (acct.account && acct.account.install ? acct.account.install : "") + "-" + index
                    width: parent.width
                    label: modelData.name || modelData.resetDescription || ""
                    percent: Number(modelData.usedPercent || 0)
                    // The server's own description ("Quota resets in …") already
                    // names the reset, so it stays as it was; a bare percentage
                    // gains the countdown.
                    aside: {
                        if (!root.showRemainingQuota && modelData.description && String(modelData.description).length > 0)
                            return String(modelData.description);
                        const percentText = root.quotaPercentText(modelData.usedPercent);
                        const reset = root.formatTimeUntil(modelData.resetsAt || "");
                        return reset.length > 0 ? `${percentText} · ${reset}` : percentText;
                    }
                    accentColor: root.getUsageColor(Number(modelData.usedPercent || 0))
                    pace: root.paceFor(modelData)
                }
            }
        }
    }

    component ProviderDashboardCard: StyledRect {
        id: card
        DropArea {
            anchors.fill: parent
            keys: ["application/x-aioc-provider"]
            onDropped: drop => {
                if (!root.isPinned(card.provider.provider))
                    return;
                const source = drop.source && drop.source.providerId
                    ? String(drop.source.providerId)
                    : drop.getDataAsString("application/x-aioc-provider");
                if (root.isPinned(source)) {
                    root.movePinnedBefore(source, card.provider.provider);
                    drop.acceptProposedAction();
                }
            }
        }
        required property var provider
        property bool expanded: root.allExpanded || (!!provider && provider.provider === root.focusedProviderId)
        property bool hasUsage: !!provider && !!provider.usage && !provider.error
        property color accentColor: provider && provider.error ? Theme.error : root.providerAccent(provider ? provider.provider : "")
        property var windows: root.windowsForProvider(provider)
        property bool compact: width < 560
        property bool veryCompact: width < 430
        property bool dense: root.densityMode === "compact"
        property bool hovered: cardMouse.containsMouse
        readonly property bool isStale: root.providerIsStale(provider)

        function toggleExpanded() {
            if (root.allExpanded) {
                root.allExpanded = false;
                root.focusedProviderId = card.provider.provider;
                return;
            }
            root.focusedProviderId = card.expanded ? "" : card.provider.provider;
        }

        width: parent ? parent.width : implicitWidth
        radius: Theme.cornerRadius + 4
        color: expanded ? Theme.surfaceContainerHigh : (hovered ? Theme.surfaceContainerHigh : Theme.surfaceContainer)
        border.width: 1
        border.color: {
            if (card.activeFocus)
                return Theme.primary;
            if (provider && provider.error)
                return Theme.withAlpha(Theme.error, expanded ? 0.34 : 0.16);
            if (root.hasPartialAccountErrors(provider))
                return Theme.withAlpha(Theme.warning, expanded ? 0.48 : 0.24);
            return Theme.withAlpha(accentColor, expanded ? 0.42 : (hovered ? 0.26 : 0.07));
        }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: root.providerName(provider ? provider.provider : "")
        Accessible.description: root.providerSubtitle(provider)
        Keys.onReturnPressed: toggleExpanded()
        Keys.onSpacePressed: toggleExpanded()
        Keys.onDeletePressed: {
            if (root.selectedProviders.length > 1)
                root.removeProvider(card.provider.provider);
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_P) {
                root.togglePin(card.provider.provider);
                event.accepted = true;
            } else if (event.key === Qt.Key_R && card.provider.error) {
                root.retryProvider(card.provider.provider);
                event.accepted = true;
            }
        }
        implicitHeight: cardColumn.implicitHeight + (card.dense ? Theme.spacingS : (card.compact ? Theme.spacingM : Theme.spacingL)) * 2
        clip: true
        // No hover scale on purpose: cards sit flush against the Flickable's
        // clip edge, so any scale-up gets chopped on the left. Hover feedback
        // stays on the background, border and gradient changes below.

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            opacity: expanded || hovered ? 1 : 0.32
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Theme.withAlpha(card.accentColor, expanded ? 0.12 : 0.055)
                }
                GradientStop {
                    position: 0.52
                    color: Theme.withAlpha(card.accentColor, 0.025)
                }
                GradientStop {
                    position: 1.0
                    color: Theme.withAlpha(Theme.surfaceContainer, 0.0)
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingXS
            y: card.expanded ? (card.height - height) / 2
                : cardColumn.y + cardHeader.y + (cardHeader.height - height) / 2
            width: 3
            objectName: "provider-accent-" + card.provider.provider
            height: expanded ? parent.height - Theme.spacingM * 2 : parent.height * 0.34
            radius: width / 2
            visible: expanded || card.hovered || card.activeFocus
            color: Theme.withAlpha(card.accentColor, expanded ? 0.95 : 0.55)
            // Height tracks the card's animated implicitHeight directly. An
            // extra Behavior here would stack on the card's own height
            // animation, making the bar lag and drift off-center while the
            // card expands or collapses.
            Behavior on opacity {
                NumberAnimation {
                    duration: SettingsData.reduceMotion ? 0 : 160
                }
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: SettingsData.reduceMotion ? 0 : 180
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: SettingsData.reduceMotion ? 0 : 180
            }
        }
        Behavior on implicitHeight {
            NumberAnimation {
                duration: SettingsData.reduceMotion ? 0 : 220
                easing.type: Easing.OutCubic
            }
        }

        Column {
            id: cardColumn
            z: 2
            anchors {
                fill: parent
                margins: card.dense ? Theme.spacingS : (card.compact ? Theme.spacingS : Theme.spacingM)
                // The left accent bar (4px inset + 3px wide) needs clearance
                // so the title block never visually hugs it on hover/expand.
                leftMargin: (card.dense ? Theme.spacingS : (card.compact ? Theme.spacingS : Theme.spacingM)) + Theme.spacingM
            }
            spacing: expanded ? (card.dense ? Theme.spacingS : Theme.spacingM) : Theme.spacingS

            RowLayout {
                id: cardHeader
                objectName: "provider-header-" + card.provider.provider
                width: parent.width
                spacing: card.compact ? Theme.spacingS : Theme.spacingL

                Item {
                    id: pinDrag
                    objectName: "provider-drag-" + card.provider.provider
                    readonly property string providerId: card.provider.provider
                    Layout.alignment: Qt.AlignVCenter
                    visible: root.isPinned(card.provider.provider)
                    implicitWidth: 20
                    implicitHeight: 28
                    // Move a layout-independent proxy, never the RowLayout child.
                    Item {
                        id: pinDragProxy
                        width: pinDrag.width
                        height: pinDrag.height
                        Drag.active: pinMouse.drag.active
                        Drag.keys: ["application/x-aioc-provider"]
                        Drag.source: pinDrag
                        Drag.supportedActions: Qt.MoveAction
                        Drag.hotSpot.x: width / 2
                        Drag.hotSpot.y: height / 2
                    }
                    StyledText { anchors.centerIn: parent; text: "↕"; color: Theme.surfaceVariantText }
                    MouseArea {
                        id: pinMouse
                        anchors.fill: parent
                        preventStealing: true
                        drag.target: pinDragProxy
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onReleased: {
                            pinDragProxy.Drag.drop();
                            pinDragProxy.x = 0;
                            pinDragProxy.y = 0;
                        }
                        onCanceled: {
                            pinDragProxy.Drag.cancel();
                            pinDragProxy.x = 0;
                            pinDragProxy.y = 0;
                        }
                    }
                    ToolTip.visible: pinHover.hovered
                    ToolTip.text: root.t("card.reorder_pinned", "Drag to reorder pinned providers")
                    HoverHandler { id: pinHover }
                }
                Item {
                    objectName: "provider-logo-" + card.provider.provider
                    Layout.alignment: Qt.AlignVCenter
                    visible: !card.veryCompact
                    width: card.dense ? 34 : (card.compact ? 38 : 46)
                    height: width

                    ProgressRing {
                        anchors.fill: parent
                        visible: card.hasUsage
                        // A plain reading has no share to draw: an empty ring, even
                        // under "show remaining quota".
                        percent: root.isPlainReading(root.headlineUsageWindow(card.provider)) ? 0 : root.quotaDisplayPercent(root.headlinePercent(card.provider))
                        thickness: 2.5
                        accentColor: root.providerUsageColor(card.provider)
                        trackColor: Theme.withAlpha(card.accentColor, 0.14)
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: width / 2
                        // Logo surfaces intentionally use the single
                        // user-selected provider-logo colour. Usage state
                        // remains on the surrounding progress ring instead
                        // of making each provider mark look like a different
                        // brand-coloured icon.
                        color: Theme.withAlpha(root.providerLogoColor, 0.14)
                        border.width: 1
                        border.color: Theme.withAlpha(root.providerLogoColor, 0.32)

                        ProviderLogo {
                            anchors.centerIn: parent
                            providerId: card.provider.provider
                            logoSize: card.dense ? 19 : (card.compact ? 22 : 26)
                            tintColor: root.providerLogoColor
                        }
                    }
                }

                Column {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: card.dense ? 3 : 6

                    StyledText {
                        width: parent.width
                        text: root.providerName(card.provider.provider)
                        color: Theme.surfaceText
                        font.pixelSize: card.dense ? Theme.fontSizeSmall : (card.compact ? Theme.fontSizeSmall + 1 : Theme.fontSizeMedium)
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    StyledText {
                        width: parent.width
                        // The source chip and the first usage row already carry these details.
                        visible: !!card.provider.error || !card.windows.length || !card.windows[0].data.resetsAt || !!card.windows[0].data.displayValue
                        text: visible ? root.providerSubtitle(card.provider) : ""
                        color: card.provider.error ? Theme.withAlpha(Theme.error, 0.92) : Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall - 1
                        maximumLineCount: card.provider.error ? (expanded ? 3 : 2) : (expanded ? 2 : 1)
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                    }

                    Flow {
                        width: parent.width
                        spacing: Theme.spacingXS

                        BadgePill {
                            label: root.providerSourceLabel(card.provider)
                            iconName: "sync_alt"
                            accentColor: Theme.primary
                        }

                        BadgePill {
                            // Distinguishes non-provider entries (agent
                            // analytics, gateways, self-hosted inference) so
                            // local tooling never reads as one more cloud API.
                            visible: !root.isPlainProvider(card.provider.provider)
                            label: root.providerKindsLabel(card.provider.provider)
                            iconName: root.providerKindIconFor(card.provider.provider)
                            accentColor: root.providerKindAccentFor(card.provider.provider)
                        }

                        BadgePill {
                            label: root.providerStatusLabel(card.provider)
                            iconName: card.provider && card.provider.error ? "warning" : "check_circle"
                            accentColor: card.provider && card.provider.error ? Theme.warning : root.providerAccent(card.provider.provider)
                        }

                        BadgePill {
                            visible: card.isStale
                            label: root.t("status.stale", "Stale")
                            iconName: "schedule"
                            accentColor: Theme.warning
                            emphasized: true
                        }

                        BadgePill {
                            visible: !!card.provider.error
                            objectName: "provider-retry-" + card.provider.provider
                            label: root.retryingProviderId === card.provider.provider ? "…" : root.t("card.retry", "Retry")
                            iconName: "refresh"
                            accentColor: Theme.error
                            emphasized: true
                            onTapped: root.retryProvider(card.provider.provider)
                        }
                    }
                }

                Row {
                    objectName: "provider-percent-" + card.provider.provider
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 3

                    DIcon {
                        readonly property string trend: root.providerTrend(card.provider ? card.provider.provider : "")
                        visible: !card.provider.error && trend.length > 0 && trend !== "flat"
                        name: trend === "up" ? "trending_up" : "trending_down"
                        size: card.compact ? 15 : 17
                        color: trend === "up" ? Theme.warning : Theme.success
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    StyledText {
                        text: card.provider.error ? t("status.error", "Error") : root.headlineText(card.provider)
                        color: card.provider.error ? Theme.error : root.providerUsageColor(card.provider)
                        font.pixelSize: card.compact ? Theme.fontSizeMedium : Theme.fontSizeLarge
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Card actions share the popout header's capsule language.
                Row {
                    objectName: "provider-actions-" + card.provider.provider
                    Layout.alignment: Qt.AlignVCenter
                    z: 2
                    spacing: 2

                    HeaderAction {
                        width: card.compact ? 30 : 34
                        height: width
                        position: "first"
                        iconName: "star"
                        active: root.isPinned(card.provider.provider)
                        label: root.t("card.pin", "Pin")
                        onTriggered: root.togglePin(card.provider.provider)
                    }

                    // Consumable limit resets; the count of resets left sits
                    // on the button, and every use goes through a confirmation.
                    Item {
                        readonly property var resets: root.providerResets(card.provider)
                        visible: resets !== null
                        width: resetAction.width
                        height: resetAction.height

                        HeaderAction {
                            id: resetAction
                            objectName: "provider-reset-" + card.provider.provider
                            width: card.compact ? 30 : 34
                            height: width
                            iconName: "restart_alt"
                            accent: Theme.warning
                            hoverRotation: -90
                            spinning: root.resettingProviderId === card.provider.provider
                            actionEnabled: !!parent.resets && parent.resets.available > 0 && root.resettingProviderId === ""
                            active: !!parent.resets && parent.resets.usableNow
                            label: parent.resets && parent.resets.available > 0
                                ? root.t("resets.button", "Reset limits ({count} left)", {count: parent.resets.available})
                                : root.t("resets.button_none", "No limit resets")
                            onTriggered: root.confirmResetProviderId = card.provider.provider

                            ToolTip.visible: hovered
                            ToolTip.delay: 400
                            ToolTip.text: {
                                const blocked = root.resetBlockedText(parent.resets);
                                return blocked.length > 0 ? `${label}\n${blocked}` : label;
                            }
                        }

                        Rectangle {
                            visible: !!parent.resets && parent.resets.available > 0
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: -3
                            anchors.topMargin: -3
                            width: Math.max(16, resetCount.implicitWidth + 8)
                            height: 16
                            radius: 8
                            color: parent.resets && parent.resets.usableNow ? Theme.warning : Theme.surfaceVariantText
                            border.width: 1
                            border.color: Theme.surfaceContainerHigh

                            StyledText {
                                id: resetCount
                                anchors.centerIn: parent
                                text: parent.parent.resets ? String(parent.parent.resets.available) : ""
                                color: Theme.surfaceContainerHigh
                                font.pixelSize: Theme.fontSizeSmall - 2
                                font.weight: Font.Bold
                            }
                        }
                    }

                    HeaderAction {
                        visible: root.selectedProviders.length > 1
                        width: card.compact ? 30 : 34
                        height: width
                        iconName: "close"
                        accent: Theme.error
                        hoverRotation: 90
                        label: root.t("header.close", "Close")
                        onTriggered: root.removeProvider(card.provider.provider)
                    }

                    HeaderAction {
                        width: card.compact ? 30 : 34
                        height: width
                        position: "last"
                        iconName: "keyboard_arrow_down"
                        accent: card.accentColor
                        active: card.expanded
                        iconRotation: card.expanded ? 180 : 0
                        label: root.t("card.expand", "Details")
                        onTriggered: {
                            card.forceActiveFocus();
                            card.toggleExpanded();
                        }
                    }
                }
            }

            UsageBar {
                visible: card.hasUsage && !card.expanded && !card.dense
                width: parent.width
                label: card.windows.length > 0 ? card.windows[0].label : t("status.usage", "Usage")
                percent: root.providerPercent(card.provider)
                aside: card.windows.length > 0 ? root.formatUsageLine(card.windows[0].data) : root.quotaPercentText(root.providerPercent(card.provider))
                accentColor: card.windows.length > 0 && root.isPlainReading(card.windows[0].data) ? root.usageWindowColor(card.windows[0].data) : root.getUsageColor(root.providerPercent(card.provider))
                track: !(card.windows.length > 0 && root.isPlainReading(card.windows[0].data))
                pace: card.windows.length > 0 ? root.paceFor(card.windows[0].data) : null
            }

            Column {
                visible: card.expanded
                width: parent.width
                spacing: Theme.spacingL

                RowLayout {
                    visible: root.hasPartialAccountErrors(card.provider)
                    width: parent.width
                    spacing: Theme.spacingS

                    DIcon {
                        name: "warning"
                        size: 17
                        color: Theme.warning
                        Layout.alignment: Qt.AlignTop
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.partialAccountErrorText(card.provider)
                        color: Theme.warning
                        font.pixelSize: Theme.fontSizeSmall - 1
                        wrapMode: Text.WordWrap
                    }
                }

                Repeater {
                    model: (card.expanded && !root.hasMultipleAccounts(card.provider)) ? card.windows : []

                    UsageBar {
                        required property var modelData
                        width: parent.width
                        label: modelData.label
                        percent: Number(modelData.data.usedPercent || 0)
                        aside: root.formatUsageLine(modelData.data)
                        accentColor: root.usageWindowColor(modelData.data)
                        track: !root.isPlainReading(modelData.data)
                        pace: root.paceFor(modelData.data)
                    }
                }

                Column { // multi-account breakdown (Antigravity: one block per IDE / Google account)
                    width: parent.width
                    spacing: Theme.spacingM
                    visible: root.hasMultipleAccounts(card.provider)

                    Repeater {
                        model: (card.expanded && root.hasMultipleAccounts(card.provider)) ? root.accountsForProvider(card.provider) : []

                        delegate: AccountBlock {
                            required property var modelData
                            width: parent.width
                            objectName: "provider-account-" + card.provider.provider + "-" + index
                            required property int index
                            account: modelData
                        }
                    }
                }

                Column {
                    readonly property var historyPoints: root.usageHistory[card.provider.provider] || []
                    visible: card.hasUsage && historyPoints.length >= 2
                    width: parent.width
                    spacing: Theme.spacingXS

                    StyledText {
                        text: t("card.history", "History")
                        color: Theme.surfaceVariantText
                        font.pixelSize: Theme.fontSizeSmall - 1
                        font.weight: Font.Medium
                    }

                    Sparkline {
                        objectName: "history-" + card.provider.provider
                        width: parent.width
                        height: 38
                        points: parent.historyPoints
                        lineColor: root.providerUsageColor(card.provider)
                    }
                }

                Flow {
                    visible: card.hasUsage
                    width: parent.width
                    spacing: Theme.spacingXS

                    InfoPill {
                        iconName: "person"
                        label: root.isAntigravityProvider(card.provider.provider) && root.accountsForProvider(card.provider).length >= 2 ? t("card.accounts", "Accounts") : t("card.account", "Account")
                        value: root.providerAccount(card.provider)
                        accentColor: card.accentColor
                    }

                    InfoPill {
                        objectName: "provider-plan-" + card.provider.provider
                        visible: root.providerPlan(card.provider) !== "—"
                        iconName: "workspace_premium"
                        label: t("card.plan", "Plan")
                        value: root.providerPlan(card.provider)
                        accentColor: card.accentColor
                    }

                    InfoPill {
                        iconName: "vpn_key"
                        label: t("card.login", "Login")
                        value: root.providerLogin(card.provider)
                        accentColor: card.accentColor
                    }

                    InfoPill {
                        visible: root.providerCredits(card.provider) !== "—"
                        iconName: "toll"
                        label: t("card.credits", "Credits")
                        value: root.providerCredits(card.provider)
                        accentColor: card.accentColor
                    }
                }

                AccountExtrasPanel {
                    width: parent.width
                    provider: card.provider
                    accentColor: card.accentColor
                }

                SurfaceButton {
                    visible: root.providerConsoleUrl(card.provider.provider, card.provider.source).length > 0
                    iconName: "open_in_new"
                    label: t("card.open_console", "Open console")
                    compact: true
                    onTriggered: root.openProviderConsole(card.provider.provider, card.provider.source)
                }

                StyledRect {
                    id: claudePanel
                    objectName: "claude-details-" + card.provider.provider
                    readonly property var details: root.claudeDetails(card.provider)
                    // Bindings below still evaluate while hidden; read through
                    // an empty shape instead of guarding every access.
                    readonly property var view: details || ({session: null, weekly: null, scoped: null, extraUsage: null, dailyTokens: [], dailyCosts: [], models: [], projects: []})
                    // Pace of a details window, read like any other quota window.
                    function paceOf(window) {
                        return window ? root.paceFor({
                            usedPercent: window.percent,
                            resetsAt: window.resetsAt,
                            windowMinutes: window.windowMinutes
                        }) : null;
                    }
                    visible: details !== null
                    width: parent.width
                    radius: Theme.cornerRadius + 2
                    color: Theme.withAlpha(Theme.warning, 0.08)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.warning, 0.22)
                    implicitHeight: claudeCol.implicitHeight + Theme.spacingL * 2

                    Column {
                        id: claudeCol
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL

                        RowLayout {
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                Layout.fillWidth: true
                                text: t("card.claude_details", "Claude Code details")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                            }

                            StyledText {
                                text: root.formatTier(claudePanel.view.tier)
                                color: Theme.warning
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }
                        }

                        UsageBar {
                            readonly property var window: claudePanel.view.weekly
                            width: parent.width
                            visible: !!window
                            label: t("window.weekly", "Weekly")
                            percent: window ? window.percent : 0
                            aside: {
                                if (!window)
                                    return "";
                                const reset = root.formatTimeUntil(window.resetsAt || "");
                                return reset.length > 0 ? `${root.quotaPercentText(window.percent)} · ${reset}` : root.quotaPercentText(window.percent);
                            }
                            accentColor: root.getUsageColor(window ? window.percent : 0)
                            pace: claudePanel.paceOf(window)
                        }

                        UsageBar {
                            readonly property var window: claudePanel.view.scoped
                            width: parent.width
                            visible: !!window
                            label: window ? `${t("window.weekly", "Weekly")} · ${window.model}` : ""
                            percent: window ? window.percent : 0
                            aside: {
                                if (!window)
                                    return "";
                                const reset = root.formatTimeUntil(window.resetsAt || "");
                                return reset.length > 0 ? `${root.quotaPercentText(window.percent)} · ${reset}` : root.quotaPercentText(window.percent);
                            }
                            accentColor: root.getUsageColor(window ? window.percent : 0)
                            pace: claudePanel.paceOf(window)
                        }

                        UsageBar {
                            readonly property var window: claudePanel.view.session
                            width: parent.width
                            visible: !!window
                            label: window ? root.windowLabel(window, root.t("window.session", "Session")) : ""
                            percent: window ? window.percent : 0
                            aside: {
                                if (!window)
                                    return "";
                                const reset = root.formatTimeUntil(window.resetsAt || "");
                                return reset.length > 0 ? `${root.quotaPercentText(window.percent)} · ${reset}` : root.quotaPercentText(window.percent);
                            }
                            accentColor: root.getUsageColor(window ? window.percent : 0)
                            pace: claudePanel.paceOf(window)
                        }

                        GridLayout {
                            width: parent.width
                            columns: card.width < 520 ? 1 : (card.width < 760 ? 2 : 4)
                            columnSpacing: Theme.spacingM
                            rowSpacing: Theme.spacingM

                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.today_tokens", "Today tokens")
                                value: root.formatTokens(claudePanel.view.dailyTokens[root.currentWeekdayIndex] || 0)
                                accentColor: Theme.warning
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.today_cost", "Today cost")
                                value: root.formatCost(claudePanel.view.todayCost || 0)
                                accentColor: Theme.warning
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.week", "Week")
                                value: `${root.formatTokens(claudePanel.view.weekTokens || 0)} · ${root.formatCost(claudePanel.view.weekCost || 0)}`
                                accentColor: Theme.warning
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.month", "Month")
                                value: `${root.formatTokens(claudePanel.view.monthTokens || 0)} · ${root.formatCost(claudePanel.view.monthCost || 0)}`
                                accentColor: Theme.warning
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                visible: (claudePanel.view.monthProjection || 0) > 0
                                label: t("card.projected_month", "Projected month")
                                value: `≈ ${root.formatCost(claudePanel.view.monthProjection || 0)}`
                                accentColor: claudePanel.view.monthProjection > claudePanel.view.monthCost * 1.5 ? Theme.error : Theme.warning
                            }
                        }

                        ClaudeDailyBars {
                            width: parent.width
                            tokens: claudePanel.view.dailyTokens
                            costs: claudePanel.view.dailyCosts
                        }

                        Column {
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.models_week", "Models this week")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: claudePanel.view.models

                                UsageBar {
                                    required property var modelData
                                    width: parent.width
                                    label: modelData.name
                                    quota: false
                                    percent: claudePanel.view.weekTokens > 0 ? (modelData.tokens / claudePanel.view.weekTokens) * 100 : 0
                                    aside: modelData.cost > 0 ? `${root.formatTokens(modelData.tokens)} · ${root.formatCost(modelData.cost)}` : root.formatTokens(modelData.tokens)
                                    accentColor: Theme.warning
                                }
                            }
                        }

                        Column {
                            visible: root.showClaudeProjects && claudePanel.view.projects.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.top_projects", "Top projects this week")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: claudePanel.view.projects

                                Column {
                                    required property var modelData
                                    required property int index
                                    width: parent.width
                                    spacing: 3

                                    RowLayout {
                                        width: parent.width
                                        spacing: Theme.spacingS

                                        StyledText {
                                            text: root.projectDisplayName(modelData.path)
                                            color: Theme.surfaceText
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: root.compactPath(modelData.path)
                                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.7)
                                            font.pixelSize: Theme.fontSizeSmall - 2
                                            elide: Text.ElideLeft
                                        }

                                        StyledText {
                                            text: root.formatTokens(modelData.tokens)
                                            color: Theme.warning
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 5
                                        radius: 2.5
                                        color: Theme.withAlpha(Theme.surfaceText, 0.06)

                                        Rectangle {
                                            readonly property real topTokens: claudePanel.view.projects.length > 0 ? Math.max(1, claudePanel.view.projects[0].tokens) : 1
                                            width: Math.max(3, (modelData.tokens / topTokens) * parent.width)
                                            height: parent.height
                                            radius: parent.radius
                                            color: Theme.withAlpha(Theme.warning, index === 0 ? 0.85 : 0.45)

                                            Behavior on width {
                                                NumberAnimation {
                                                    duration: SettingsData.reduceMotion ? 0 : 300
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        StyledText {
                            width: parent.width
                            text: t("card.claude_since", "Since {date} · {sessions} sessions · {messages} messages", {
                                date: claudePanel.view.firstSession || "—",
                                sessions: claudePanel.view.alltimeSessions || 0,
                                messages: claudePanel.view.alltimeMessages || 0
                            })
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeMedium
                            elide: Text.ElideRight
                        }
                    }
                }

                StyledRect {
                    visible: card.provider.provider === "9router" && root.nineStats !== null
                    width: parent.width
                    radius: Theme.cornerRadius + 2
                    color: Theme.withAlpha(Theme.secondary, 0.08)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.secondary, 0.22)
                    implicitHeight: nineCol.implicitHeight + Theme.spacingL * 2

                    Column {
                        id: nineCol
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL

                        readonly property var stats: root.nineStats || ({})
                        readonly property var nineToday: stats.today || ({})
                        readonly property var nineWeek: stats.week || ({})
                        readonly property var nineMonth: stats.month || ({})
                        readonly property var nineDays: stats.days || []
                        readonly property var nineModels: stats.topModels || []
                        readonly property var nineProviders: stats.byProvider || []

                        RowLayout {
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                Layout.fillWidth: true
                                text: t("card.nine_details", "9Router telemetry")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                            }

                            StyledText {
                                text: t("card.nine_month_total", "{cost} this month", {
                                    cost: root.formatCost(Number(nineCol.nineMonth.cost || 0))
                                })
                                color: Theme.secondary
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }
                        }

                        GridLayout {
                            width: parent.width
                            columns: card.width < 520 ? 1 : (card.width < 760 ? 2 : 4)
                            columnSpacing: Theme.spacingM
                            rowSpacing: Theme.spacingM

                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.nine_today", "Today")
                                value: `${root.formatCost(Number(nineCol.nineToday.cost || 0))} · ${Number(nineCol.nineToday.requests || 0)} ${root.t("unit.req", "req")}`
                                accentColor: Theme.secondary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.week", "Week")
                                value: `${root.formatCost(Number(nineCol.nineWeek.cost || 0))} · ${Number(nineCol.nineWeek.requests || 0)} ${root.t("unit.req", "req")}`
                                accentColor: Theme.secondary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.month", "Month")
                                value: `${root.formatCost(Number(nineCol.nineMonth.cost || 0))} · ${Number(nineCol.nineMonth.requests || 0)} ${root.t("unit.req", "req")}`
                                accentColor: Theme.secondary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.nine_week_tokens", "Week tokens")
                                value: root.t("card.nine_io", "{input} in · {cached} cached · {output} out", { input: root.formatTokens(Number(nineCol.nineWeek.promptTokens || 0)), cached: root.formatTokens(Number(nineCol.nineWeek.cachedTokens || 0)), output: root.formatTokens(Number(nineCol.nineWeek.completionTokens || 0)) })
                                accentColor: Theme.secondary
                            }
                        }

                        // 7-day cost chart, calendar aligned (today is the last bar).
                        DailyBarChart {
                            width: parent.width
                            accent: Theme.secondary
                            bars: nineCol.nineDays.map((day, i) => ({
                                        value: Number(day.cost || 0),
                                        primary: root.formatCost(Number(day.cost || 0)),
                                        secondary: `${Number(day.requests || 0)} ${root.t("unit.req", "req")}`,
                                        label: root.weekdayLabel(day),
                                        today: i === nineCol.nineDays.length - 1
                                    }))
                        }

                        Column {
                            visible: nineCol.nineModels.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.nine_models_week", "Top models (7 days)")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: nineCol.nineModels

                                UsageBar {
                                    required property var modelData
                                    width: parent.width
                                    quota: false
                                    label: modelData.provider ? `${modelData.model} · ${modelData.provider}` : String(modelData.model || "")
                                    percent: Number(nineCol.nineWeek.cost || 0) > 0 ? (Number(modelData.cost || 0) / Number(nineCol.nineWeek.cost)) * 100 : 0
                                    aside: `${root.formatCost(Number(modelData.cost || 0))} · ${Number(modelData.requests || 0)} ${root.t("unit.req", "req")}`
                                    accentColor: Theme.secondary
                                }
                            }
                        }

                        Column {
                            visible: nineCol.nineProviders.length > 1
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.nine_providers_week", "Routed providers (7 days)")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: nineCol.nineProviders

                                UsageBar {
                                    required property var modelData
                                    width: parent.width
                                    quota: false
                                    label: root.providerName(String(modelData.provider || ""))
                                    percent: Number(nineCol.nineWeek.cost || 0) > 0 ? (Number(modelData.cost || 0) / Number(nineCol.nineWeek.cost)) * 100 : 0
                                    aside: `${root.formatCost(Number(modelData.cost || 0))} · ${Number(modelData.requests || 0)} ${root.t("unit.req", "req")}`
                                    accentColor: Theme.secondary
                                }
                            }
                        }
                    }
                }

                StyledRect {
                    objectName: "telemetry-" + card.provider.provider
                    visible: (card.provider.provider === "pi" && root.piStats !== null) || (card.provider.provider === "codex" && root.codexStats !== null) || (card.provider.provider === "opencode" && root.opencodeStats !== null) || (card.provider.provider === "omp" && root.ompStats !== null) || (card.provider.provider === "t3code" && root.t3codeStats !== null) || (card.provider.provider === "goose" && root.gooseStats !== null) || (card.provider.provider === "droid" && root.droidStats !== null)
                    width: parent.width
                    radius: Theme.cornerRadius + 2
                    color: Theme.withAlpha(Theme.success, 0.08)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.success, 0.22)
                    implicitHeight: piCol.implicitHeight + Theme.spacingL * 2

                    Column {
                        id: piCol
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL

                        readonly property bool isT3code: card.provider.provider === "t3code"
                        readonly property bool isDroid: card.provider.provider === "droid"
                        readonly property var stats: (card.provider.provider === "codex" ? root.codexStats : card.provider.provider === "opencode" ? root.opencodeStats : card.provider.provider === "omp" ? root.ompStats : card.provider.provider === "t3code" ? root.t3codeStats : card.provider.provider === "goose" ? root.gooseStats : card.provider.provider === "droid" ? root.droidStats : root.piStats) || ({})
                        readonly property var piToday: stats.today || ({})
                        readonly property var piWeek: stats.week || ({})
                        readonly property var piMonth: stats.month || ({})
                        readonly property var piDays: stats.days || []
                        readonly property var piModels: stats.topModels || []
                        readonly property var piProjects: stats.topProjects || []

                        RowLayout {
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                Layout.fillWidth: true
                                text: card.provider.provider === "pi" ? t("card.pi_details", "pi telemetry") : root.providerName(card.provider.provider) + " · " + t("card.local_telemetry", "Local telemetry")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                            }

                            StyledText {
                                text: t("card.pi_month_total", "{cost} this month", {
                                    cost: root.formatCost(piCol.piMonth.cost)
                                })
                                color: Theme.success
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }
                        }

                        GridLayout {
                            width: parent.width
                            columns: card.width < 520 ? 1 : 3
                            columnSpacing: Theme.spacingM
                            rowSpacing: Theme.spacingM

                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.pi_today", "Today")
                                value: `${root.formatCost(piCol.piToday.cost)} · ${root.formatTokens(Number(piCol.piToday.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.week", "Week")
                                value: `${root.formatCost(piCol.piWeek.cost)} · ${root.formatTokens(Number(piCol.piWeek.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.month", "Month")
                                value: `${root.formatCost(piCol.piMonth.cost)} · ${root.formatTokens(Number(piCol.piMonth.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                accentColor: Theme.success
                            }
                        }

                        StyledText {
                            width: parent.width
                            text: t("card.local_cost_note", "Local costs may be estimates, not invoices. — means unavailable or incomplete; $0 is not proof of free usage.")
                            wrapMode: Text.WordWrap
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        // T3 Code drives the real Claude, Codex and OpenCode
                        // CLIs, so its turns also land in their own logs.
                        StyledText {
                            visible: piCol.isT3code
                            width: parent.width
                            text: t("card.t3code_overlap_note", "T3 Code runs the real Claude, Codex and OpenCode tools, so these turns are also counted on those cards. Usage events are turns.")
                            wrapMode: Text.WordWrap
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        // Droid keeps running totals per session, not per call,
                        // and Factory plans bill in credits, not dollars.
                        StyledText {
                            visible: piCol.isDroid
                            width: parent.width
                            text: t("card.droid_session_note", "Droid records totals per session, so a session counts on the day it last changed. Costs are API list prices, not Factory credits.")
                            wrapMode: Text.WordWrap
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        GridLayout {
                            width: parent.width
                            columns: 3
                            visible: card.provider.provider !== "pi"
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.local_input", "Input (7d)")
                                value: root.formatTokens(piCol.piWeek.input)
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.local_output", "Output (7d)")
                                value: root.formatTokens(piCol.piWeek.output)
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.local_cache", "Cache read (7d)")
                                value: root.formatTokens(piCol.piWeek.cacheRead)
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.local_reasoning", "Reasoning (7d)")
                                value: root.formatTokens(piCol.piWeek.reasoning)
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.local_calls", "Usage events (7d)")
                                value: String(piCol.piWeek.calls || 0)
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.local_sessions", "Sessions (7d)")
                                value: String(piCol.piWeek.sessions || 0)
                                accentColor: Theme.success
                            }
                        }
                        // Token activity remains useful when no cost is available.
                        DailyBarChart {
                            width: parent.width
                            accent: Theme.success
                            bars: piCol.piDays.map((day, i) => ({
                                        value: Number(day.tokens || 0),
                                        primary: root.formatCost(day.cost),
                                        secondary: root.formatTokens(Number(day.tokens || 0)),
                                        label: root.weekdayLabel(day),
                                        today: i === piCol.piDays.length - 1
                                    }))
                        }

                        Column {
                            visible: piCol.piModels.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.pi_models_week", "Top models (7 days)")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: piCol.piModels

                                UsageBar {
                                    required property var modelData
                                    width: parent.width
                                    label: String(modelData.model || "")
                                    quota: false
                                    percent: Number(piCol.piWeek.cost || 0) > 0 ? (Number(modelData.cost || 0) / Number(piCol.piWeek.cost)) * 100 : 0
                                    aside: `${root.formatCost(modelData.cost)} · ${root.formatTokens(Number(modelData.tokens || 0))}`
                                    accentColor: Theme.success
                                }
                            }
                        }

                        Column {
                            visible: piCol.piProjects.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.top_projects", "Top projects this week")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: piCol.piProjects

                                Column {
                                    required property var modelData
                                    required property int index
                                    width: parent.width
                                    spacing: 3

                                    RowLayout {
                                        width: parent.width
                                        spacing: Theme.spacingS

                                        StyledText {
                                            text: root.projectDisplayName(String(modelData.cwd || ""))
                                            color: Theme.surfaceText
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: root.compactPath(String(modelData.cwd || ""))
                                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.7)
                                            font.pixelSize: Theme.fontSizeSmall - 2
                                            elide: Text.ElideLeft
                                        }

                                        StyledText {
                                            text: root.formatTokens(Number(modelData.tokens || 0))
                                            color: Theme.success
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 5
                                        radius: 2.5
                                        color: Theme.withAlpha(Theme.surfaceText, 0.06)

                                        Rectangle {
                                            readonly property real topTokens: piCol.piProjects.length > 0 ? Math.max(1, Number(piCol.piProjects[0].tokens || 0)) : 1
                                            width: Math.max(3, (Number(modelData.tokens || 0) / topTokens) * parent.width)
                                            height: parent.height
                                            radius: parent.radius
                                            color: Theme.withAlpha(Theme.success, index === 0 ? 0.85 : 0.45)

                                            Behavior on width {
                                                NumberAnimation {
                                                    duration: SettingsData.reduceMotion ? 0 : 300
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Herdr keeps agents alive in persistent terminals and records
                // no tokens: this panel lists what each agent reports, most
                // urgent first, as Herdr's own agent list does.
                StyledRect {
                    id: herdrPanel
                    objectName: "herdr-details-" + card.provider.provider
                    readonly property var details: card.provider.provider === "herdr" && card.provider.herdr && typeof card.provider.herdr === "object" ? card.provider.herdr : null
                    readonly property var counts: details && details.counts ? details.counts : ({})
                    readonly property var agents: details && details.agents ? details.agents : []
                    function stateColor(state) {
                        if (state === "blocked" || state === "error")
                            return Theme.error;
                        if (state === "working")
                            return Theme.success;
                        if (state === "done")
                            return Theme.primary;
                        return Theme.surfaceVariantText;
                    }
                    function stateLabel(agent) {
                        const kinds = {
                            permission: t("herdr.kind_permission", "permission"),
                            question: t("herdr.kind_question", "question"),
                            auth: t("herdr.kind_auth", "sign-in")
                        };
                        if (agent.state === "blocked")
                            return agent.kind && kinds[agent.kind] ? t("herdr.state_blocked_kind", "Needs you · {kind}", {kind: kinds[agent.kind]}) : t("herdr.state_blocked", "Needs you");
                        const labels = {
                            working: t("herdr.state_working", "Working"),
                            error: t("herdr.state_error", "Error"),
                            done: t("herdr.state_done", "Done"),
                            idle: t("herdr.state_idle", "Idle")
                        };
                        return labels[agent.state] || labels.idle;
                    }
                    visible: card.provider.provider === "herdr" && details !== null
                    width: parent.width
                    radius: Theme.cornerRadius + 2
                    color: Theme.withAlpha(Theme.primary, 0.08)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.primary, 0.22)
                    implicitHeight: herdrCol.implicitHeight + Theme.spacingL * 2

                    Column {
                        id: herdrCol
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL

                        RowLayout {
                            width: parent.width
                            spacing: Theme.spacingS

                            DIcon {
                                name: "terminal"
                                size: 18
                                color: Theme.primary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: t("card.herdr_details", "Herdr agents")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            BadgePill {
                                label: herdrPanel.details && herdrPanel.details.running ? t("herdr.core_running", "Core running") : t("herdr.core_stopped", "Core stopped")
                                iconName: herdrPanel.details && herdrPanel.details.running ? "check_circle" : "pause_circle"
                                accentColor: herdrPanel.details && herdrPanel.details.running ? Theme.success : Theme.warning
                            }
                        }

                        GridLayout {
                            width: parent.width
                            columns: card.width < 520 ? 2 : 3
                            columnSpacing: Theme.spacingM
                            rowSpacing: Theme.spacingM

                            MetricTile {
                                Layout.fillWidth: true
                                label: t("herdr.state_working", "Working")
                                value: String(herdrPanel.counts.working || 0)
                                accentColor: Theme.success
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("herdr.state_blocked", "Needs you")
                                value: String((herdrPanel.counts.blocked || 0) + (herdrPanel.counts.error || 0))
                                accentColor: (herdrPanel.counts.blocked || 0) + (herdrPanel.counts.error || 0) > 0 ? Theme.error : Theme.surfaceVariantText
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("herdr.state_done", "Done")
                                value: String(herdrPanel.counts.done || 0)
                                accentColor: Theme.primary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("herdr.state_idle", "Idle")
                                value: String(herdrPanel.counts.idle || 0)
                                accentColor: Theme.surfaceVariantText
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("herdr.agents", "Agents")
                                value: String(herdrPanel.counts.agents || 0)
                                accentColor: Theme.primary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("window.live_terminals", "Live terminals")
                                value: String(herdrPanel.counts.live || 0)
                                accentColor: Theme.primary
                            }
                        }

                        StyledText {
                            visible: herdrPanel.agents.length === 0
                            width: parent.width
                            text: herdrPanel.details && herdrPanel.details.running
                                ? t("herdr.no_agents", "No agent in a Herdr terminal is reporting a status.")
                                : t("herdr.stopped_note", "The Herdr core is not running, so no terminal is live. Opening Herdr or running hc starts it again.")
                            wrapMode: Text.WordWrap
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }

                        Column {
                            visible: herdrPanel.agents.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            Repeater {
                                model: herdrPanel.agents

                                RowLayout {
                                    required property var modelData
                                    objectName: "herdr-agent-" + String(modelData.address || "")
                                    width: parent.width
                                    spacing: Theme.spacingS

                                    Rectangle {
                                        Layout.alignment: Qt.AlignVCenter
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: herdrPanel.stateColor(modelData.state)
                                    }

                                    StyledText {
                                        text: String(modelData.name || modelData.app || "")
                                        color: Theme.surfaceText
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.DemiBold
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: (modelData.parent ? t("herdr.subagent_of", "sub-agent of {parent}", {parent: modelData.parent}) + " · " : "")
                                            + (modelData.where ? String(modelData.where) : root.compactPath(String(modelData.cwd || "")))
                                        color: Theme.withAlpha(Theme.surfaceVariantText, 0.8)
                                        font.pixelSize: Theme.fontSizeSmall - 1
                                        elide: Text.ElideLeft
                                    }

                                    StyledText {
                                        text: herdrPanel.stateLabel(modelData)
                                            + (modelData.since ? " · " + root.formatMinutes((Date.now() - Number(modelData.since)) / 60000) : "")
                                        color: herdrPanel.stateColor(modelData.state)
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                    }
                }

                StyledRect {
                    visible: card.provider.provider === "hermes" && root.hermesStats !== null
                    width: parent.width
                    radius: Theme.cornerRadius + 2
                    color: Theme.withAlpha(Theme.primary, 0.08)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.primary, 0.22)
                    implicitHeight: hermesCol.implicitHeight + Theme.spacingL * 2

                    Column {
                        id: hermesCol
                        anchors.fill: parent
                        anchors.margins: Theme.spacingL
                        spacing: Theme.spacingL

                        StyledText {
                            width: parent.width
                            text: t("card.local_cost_note", "Local costs may be estimates, not invoices. — means unavailable or incomplete; $0 is not proof of free usage.")
                            wrapMode: Text.WordWrap
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        readonly property var stats: root.hermesStats || ({})
                        readonly property var meta: stats.meta || ({})
                        readonly property var hToday: stats.today || ({})
                        readonly property var hWeek: stats.week || ({})
                        readonly property var hMonth: stats.month || ({})
                        readonly property var hDays: stats.days || []
                        readonly property var hModels: stats.topModels || []
                        readonly property var hProjects: stats.topProjects || []
                        readonly property var hSources: meta.sources || []

                        RowLayout {
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                Layout.fillWidth: true
                                text: t("card.hermes_details", "Hermes telemetry")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Font.Bold
                            }

                            StyledText {
                                text: t("card.hermes_month_total", "{cost} this month", {
                                    cost: root.formatCost(hermesCol.hMonth.cost)
                                })
                                color: Theme.primary
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }
                        }

                        // Identity row: the two natures of Hermes — the agent
                        // harness (default model) and the provider it routes
                        // through (active billing provider).
                        Flow {
                            width: parent.width
                            spacing: Theme.spacingXS

                            InfoPill {
                                visible: String(hermesCol.meta.defaultModel || "").length > 0
                                label: t("card.hermes_default_model", "Model")
                                value: String(hermesCol.meta.defaultModel || "")
                                iconName: "tune"
                                accentColor: Theme.primary
                            }
                            InfoPill {
                                visible: String(hermesCol.meta.activeProvider || "").length > 0
                                label: t("card.hermes_active_provider", "Billing")
                                value: String(hermesCol.meta.activeProvider || "")
                                iconName: "account_balance"
                                accentColor: Theme.secondary
                            }
                            InfoPill {
                                label: t("card.hermes_sessions", "Sessions")
                                value: String(hermesCol.meta.sessions || 0)
                                iconName: "forum"
                                accentColor: Theme.surfaceVariantText
                            }
                            InfoPill {
                                label: t("card.hermes_messages", "Messages")
                                value: String(hermesCol.meta.messages || 0)
                                iconName: "chat"
                                accentColor: Theme.surfaceVariantText
                            }
                            InfoPill {
                                visible: Number(hermesCol.hWeek.calls || 0) > 0
                                label: t("card.hermes_api_calls", "API calls (7d)")
                                value: String(hermesCol.hWeek.calls || 0)
                                iconName: "api"
                                accentColor: Theme.surfaceVariantText
                            }
                        }

                        StyledText {
                            visible: String(hermesCol.meta.version || "").length > 0
                            width: parent.width
                            text: String(hermesCol.meta.version || "")
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall - 1
                            elide: Text.ElideRight
                        }

                        GridLayout {
                            width: parent.width
                            columns: card.width < 520 ? 1 : 3
                            columnSpacing: Theme.spacingM
                            rowSpacing: Theme.spacingM

                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.hermes_today", "Today")
                                value: `${root.formatCost(hermesCol.hToday.cost)} · ${root.formatTokens(Number(hermesCol.hToday.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                accentColor: Theme.primary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.week", "Week")
                                value: `${root.formatCost(hermesCol.hWeek.cost)} · ${root.formatTokens(Number(hermesCol.hWeek.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                accentColor: Theme.primary
                            }
                            MetricTile {
                                Layout.fillWidth: true
                                label: t("card.month", "Month")
                                value: `${root.formatCost(hermesCol.hMonth.cost)} · ${root.formatTokens(Number(hermesCol.hMonth.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                accentColor: Theme.primary
                            }
                        }

                        // 7-day chart, trailing window (today is the last bar).
                        // Bars carry cost once every day is priced (ledger or
                        // LiteLLM list price) and some of it is paid; an unpriced
                        // model or an all-included week falls back to tokens.
                        // Hover always shows both.
                        DailyBarChart {
                            readonly property bool byCost: hermesCol.hDays.some(day => Number(day.cost) > 0)
                                && hermesCol.hDays.every(day => day.cost !== null && day.cost !== undefined)
                            width: parent.width
                            accent: Theme.primary
                            bars: hermesCol.hDays.map((day, i) => ({
                                        value: byCost ? Number(day.cost) : Number(day.tokens || 0),
                                        primary: byCost ? root.formatCost(day.cost) : root.formatTokens(Number(day.tokens || 0)),
                                        secondary: byCost ? root.formatTokens(Number(day.tokens || 0)) : root.formatCost(day.cost),
                                        label: root.weekdayLabel(day),
                                        today: i === hermesCol.hDays.length - 1
                                    }))
                        }

                        Column {
                            visible: hermesCol.hModels.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.hermes_models_week", "Top models (7 days)")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: hermesCol.hModels

                                UsageBar {
                                    required property var modelData
                                    width: parent.width
                                    label: String(modelData.model || "")
                                    quota: false
                                    percent: Number(hermesCol.hWeek.tokens || 0) > 0 ? (Number(modelData.tokens || 0) / Number(hermesCol.hWeek.tokens)) * 100 : 0
                                    aside: `${root.formatTokens(Number(modelData.tokens || 0))} ${root.t("unit.tok", "tok")} · ${root.formatCost(modelData.cost)}`
                                    accentColor: Theme.primary
                                }
                            }
                        }

                        Column {
                            visible: hermesCol.hProjects.length > 0
                            width: parent.width
                            spacing: Theme.spacingS

                            StyledText {
                                width: parent.width
                                text: t("card.top_projects", "Top projects this week")
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: hermesCol.hProjects

                                Column {
                                    required property var modelData
                                    required property int index
                                    width: parent.width
                                    spacing: 3

                                    RowLayout {
                                        width: parent.width
                                        spacing: Theme.spacingS

                                        StyledText {
                                            text: root.projectDisplayName(String(modelData.cwd || ""))
                                            color: Theme.surfaceText
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: Font.DemiBold
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            text: root.compactPath(String(modelData.cwd || ""))
                                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.7)
                                            font.pixelSize: Theme.fontSizeSmall - 2
                                            elide: Text.ElideLeft
                                        }

                                        StyledText {
                                            text: `${root.formatTokens(Number(modelData.tokens || 0))} ${root.t("unit.tok", "tok")}`
                                            color: Theme.surfaceVariantText
                                            font.pixelSize: Theme.fontSizeSmall - 1
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 5
                                        radius: 2.5
                                        color: Theme.withAlpha(Theme.surfaceText, 0.06)

                                        Rectangle {
                                            readonly property real topTokens: hermesCol.hProjects.length > 0 ? Math.max(1, Number(hermesCol.hProjects[0].tokens || 0)) : 1
                                            width: Math.max(3, (Number(modelData.tokens || 0) / topTokens) * parent.width)
                                            height: parent.height
                                            radius: parent.radius
                                            color: Theme.withAlpha(Theme.primary, index === 0 ? 0.85 : 0.45)

                                            Behavior on width {
                                                NumberAnimation {
                                                    duration: SettingsData.reduceMotion ? 0 : 300
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Flow {
                            visible: hermesCol.hSources.length > 0
                            width: parent.width
                            spacing: Theme.spacingXS

                            StyledText {
                                text: t("card.hermes_sources", "Session sources") + ":"
                                color: Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSizeSmall - 1
                                font.weight: Font.DemiBold
                                // Flow positions its children itself and disables
                                // itself entirely if one of them uses anchors, so
                                // the label is centred against the BadgePill row
                                // height instead.
                                height: 28
                                verticalAlignment: Text.AlignVCenter
                            }

                            Repeater {
                                model: hermesCol.hSources

                                BadgePill {
                                    required property var modelData
                                    label: `${String(modelData.source || "?")} · ${modelData.sessions}`
                                    iconName: "forum"
                                    accentColor: Theme.surfaceVariantText
                                }
                            }
                        }
                    }
                }
            }

            Row {
                visible: card.hasUsage && root.lastUpdated.length > 0
                width: parent.width
                spacing: Theme.spacingXS

                DIcon {
                    name: card.isStale ? "schedule" : "check"
                    size: 12
                    color: card.isStale ? Theme.warning : Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: root.t("card.updated_at", "Updated {time}", {
                        time: root.providerUpdatedLabel(card.provider)
                    })
                    color: card.isStale ? Theme.withAlpha(Theme.warning, 0.8) : Theme.withAlpha(Theme.surfaceVariantText, 0.6)
                    font.pixelSize: Theme.fontSizeSmall - 2
                    anchors.verticalCenter: parent.verticalCenter
                }

                // The adapter is backing off a rate-limited or failing usage
                // endpoint (issue #96): say when it will ask again.
                StyledText {
                    objectName: "provider-backoff-" + (card.provider ? card.provider.provider : "")
                    readonly property string backoff: root.providerBackoffText(card.provider)
                    visible: backoff.length > 0
                    text: "· " + backoff
                    color: Theme.withAlpha(Theme.warning, 0.8)
                    font.pixelSize: Theme.fontSizeSmall - 2
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        MouseArea {
            id: cardMouse
            z: 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: card.dense ? 64 : (card.compact ? 76 : 82)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                card.forceActiveFocus();
                card.toggleExpanded();
            }
        }
    }

    component ProviderManager: StyledRect {
        id: manager

        width: parent ? parent.width : implicitWidth
        radius: Theme.cornerRadius + 4
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.withAlpha(Theme.primary, 0.2)
        implicitHeight: managerColumn.implicitHeight + Theme.spacingL * 2

        Column {
            id: managerColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            GridLayout {
                width: parent.width
                columns: width < 560 ? 1 : 3
                columnSpacing: Theme.spacingM
                rowSpacing: Theme.spacingM

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingS

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        width: 34
                        height: 34
                        radius: 11
                        color: Theme.withAlpha(Theme.primary, 0.12)
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.primary, 0.2)

                        DIcon {
                            anchors.centerIn: parent
                            name: "playlist_add_check"
                            size: 16
                            color: Theme.primary
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2

                        StyledText {
                            width: parent.width
                            text: t("card.provider_control", "Provider control")
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }

                        StyledText {
                            width: parent.width
                            text: root.selectedProviders.join(", ")
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                            elide: Text.ElideRight
                        }
                    }
                }

                DDropdown {
                    id: addProviderDropdown
                    Layout.preferredWidth: 220
                    Layout.minimumWidth: 220
                    Layout.maximumWidth: 220
                    // DDropdown's labelled mode binds its width to the
                    // parent. Inside this GridLayout that makes its trigger
                    // spill into adjacent cells and leaves the visible picker
                    // without a reliable hit target. Compact mode owns its
                    // explicit width, so the whole visible control is
                    // clickable at every dashboard width.
                    text: ""
                    description: ""
                    currentValue: root.pendingProviderId
                    options: root.availableProviderOptions
                    // Kind icons keep hosted providers visually separate from
                    // local tooling (gateway / agent analytics / self-hosted).
                    optionIcons: root.availableProviderOptions.map(function (id) {
                        return root.providerKindIconFor(id);
                    })
                    dropdownWidth: 220
                    enableFuzzySearch: true
                    onValueChanged: function (value) {
                        root.pendingProviderId = value;
                    }
                }

                SurfaceButton {
                    id: addProviderButton
                    Layout.fillWidth: managerColumn.width < 560
                    iconName: "add"
                    label: t("card.add_provider", "Add provider")
                    compact: true
                    prominent: true
                    actionEnabled: root.selectedProviders.indexOf(root.pendingProviderId) < 0
                    onTriggered: root.addProvider(root.pendingProviderId)
                }
            }
        }
    }
}
