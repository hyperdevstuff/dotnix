import QtQuick
import QtQuick.Controls
import Quickshell.Services.SystemTray
import ".."
import "../services" as Services

// Tray strip for the control centre. One tap activates an app; the trailing
// count opens the full page. No menus here on purpose: a popup would be clipped
// by the dashboard's scroll area, so anything with a menu goes to the page.
// Fits a partial-width row: `maxIcons` is configurable and the visible count
// also adapts to `root.width`, reserving room for the `+N` overflow chip.
Item {
    id: root
    property var state: null
    // Configurable cap on visible icons; visible count also adapts to width.
    property int maxIcons: 6
    readonly property int chipSize: 30
    readonly property int chipSpacing: 4
    // e.g. Math.max(1, Math.floor((width - 36) / 34)), capped at maxIcons (6).
    readonly property int responsiveMax: Math.max(1, Math.floor((root.width - 36) / 34))
    readonly property int visibleMax: Math.max(1, Math.min(root.maxIcons, root.responsiveMax))
    readonly property var shown: Services.Tray.activeItems.slice(0, root.visibleMax)
    readonly property int hidden: Math.max(0, Services.Tray.activeItems.length - root.shown.length)
    implicitHeight: 30
    Row {
        anchors.fill: parent
        spacing: root.chipSpacing
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Services.Tray.activeItems.length === 0
            width: Math.max(0, root.width)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: "No background apps"
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
        }
        Repeater {
            model: root.shown
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool needsAttention: modelData.status === Status.NeedsAttention
                width: root.chipSize
                height: root.chipSize
                radius: 10
                color: mouse.containsMouse ? Theme.surfaceHover : Theme.surface
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.tooltipTitle || modelData.title || modelData.id || "Background app"
                Accessible.onPressAction: activate()
                function activate() {
                    if (!root.state)
                        return;
                    if (modelData.onlyMenu && modelData.hasMenu)
                        root.state.selectTab("Tray", true);
                    else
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
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 4
                    width: 5
                    height: 5
                    radius: 3
                    color: Theme.accent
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
                ToolTip.visible: mouse.containsMouse
                ToolTip.delay: 600
                ToolTip.text: Accessible.name
            }
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hidden > 0
            width: Math.max(root.chipSize, moreLabel.implicitWidth + 12)
            height: root.chipSize
            radius: 10
            color: moreMouse.containsMouse ? Theme.surfaceHover : Theme.surface
            Text {
                id: moreLabel
                anchors.centerIn: parent
                text: "+" + root.hidden
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
            }
            MouseArea {
                id: moreMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.state)
                    root.state.selectTab("Tray", true)
            }
        }
    }
}
