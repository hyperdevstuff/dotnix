import QtQuick
import QtQuick.Controls
import Quickshell.Services.SystemTray
import ".."
import "../services" as Services

// Compact one-line tray strip for the dashboard. No popups here: the dashboard
// scroll clips them, so any item with a menu opens the Tray page instead.
Row {
    id: root
    property var state: null

    readonly property int maxChips: 6
    readonly property var shown: Services.Tray.activeItems.slice(0, maxChips)
    readonly property int hidden: Math.max(0, Services.Tray.activeItems.length - root.shown.length)

    spacing: Theme.gap / 2

    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.shown.length === 0
        text: "No background apps"
        textFormat: Text.PlainText
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(11, Theme.fontLabel)
    }

    Repeater {
        model: root.shown
        delegate: Rectangle {
            id: chip
            required property var modelData

            readonly property string title: {
                const candidates = [modelData ? modelData.tooltipTitle : "", modelData ? modelData.title : "", modelData ? modelData.id : ""];
                for (let i = 0; i < candidates.length; ++i) {
                    const value = candidates[i];
                    if (value === undefined || value === null)
                        continue;
                    const text = String(value).trim();
                    if (text.length > 0)
                        return text;
                }
                return "Background app";
            }
            readonly property bool needsAttention: !!modelData && modelData.status === Status.NeedsAttention

            width: 36
            height: 36
            radius: Theme.radiusSmall
            color: mouse.containsMouse ? Theme.surfaceHover : Theme.surface
            border.width: chip.activeFocus ? 1 : 0
            border.color: Theme.fg
            activeFocusOnTab: true

            Accessible.role: Accessible.Button
            Accessible.name: chip.title
            Accessible.description: modelData && modelData.hasMenu ? "Open tray page for menu" : "Activate app"
            Accessible.onPressAction: activate()

            function activate() {
                if (!root.state)
                    return;
                // Any item with a menu opens the Tray page; menus cannot popup inside the strip.
                if (modelData && modelData.hasMenu)
                    root.state.selectTab("Tray", true);
                else if (modelData)
                    modelData.activate();
            }

            StateLayer {
                radius: chip.radius
                hovered: mouse.containsMouse
                pressed: mouse.pressed
                focused: chip.activeFocus
                enabled: chip.enabled
            }

            TrayIcon {
                anchors.centerIn: parent
                item: chip.modelData
                iconSize: 18
            }

            Rectangle {
                visible: chip.needsAttention
                width: 6
                height: 6
                radius: 3
                color: Theme.accent
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 5
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    chip.forceActiveFocus();
                    chip.activate();
                }
            }

            Keys.onReturnPressed: activate()
            Keys.onSpacePressed: activate()

            ToolTip {
                id: chipTooltip
                visible: mouse.containsMouse
                delay: 500
                text: chip.modelData ? (chip.modelData.tooltipTitle || chip.modelData.title || "") : ""
                contentItem: Text {
                    text: chipTooltip.text
                    textFormat: Text.PlainText
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(11, Theme.fontLabel)
                }
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: Theme.bgElev
                    border.color: Theme.hairline
                }
            }
        }
    }

    Rectangle {
        id: moreChip
        visible: root.hidden > 0
        width: Math.max(36, moreLabel.implicitWidth + 12)
        height: 36
        radius: Theme.radiusSmall
        color: moreMouse.containsMouse ? Theme.surfaceHover : Theme.surface
        border.width: moreChip.activeFocus ? 1 : 0
        border.color: Theme.fg
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: "+" + root.hidden + " more background apps"
        Accessible.onPressAction: openTray()

        function openTray() {
            if (root.state)
                root.state.selectTab("Tray", true);
        }

        StateLayer {
            radius: moreChip.radius
            hovered: moreMouse.containsMouse
            pressed: moreMouse.pressed
            focused: moreChip.activeFocus
            enabled: moreChip.enabled
        }

        Text {
            id: moreLabel
            anchors.centerIn: parent
            text: "+" + root.hidden
            textFormat: Text.PlainText
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Theme.fontLabel)
        }

        MouseArea {
            id: moreMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                moreChip.forceActiveFocus();
                moreChip.openTray();
            }
        }

        Keys.onReturnPressed: openTray()
        Keys.onSpacePressed: openTray()

        ToolTip {
            id: moreTooltip
            visible: moreMouse.containsMouse
            delay: 500
            text: "Open tray for " + root.hidden + " more apps"
            contentItem: Text {
                text: moreTooltip.text
                textFormat: Text.PlainText
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Theme.fontLabel)
            }
            background: Rectangle {
                radius: Theme.radiusSmall
                color: Theme.bgElev
                border.color: Theme.hairline
            }
        }
    }
}
