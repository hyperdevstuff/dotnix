import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../services" as Services

Flickable {
    id: root
    property var state: null

    readonly property bool hasActive: Services.Tray.activeCount > 0
    readonly property bool hasPassive: Services.Tray.passiveItems.length > 0
    readonly property bool hasBoth: hasActive && hasPassive

    function focusFirst() {
        const button = activeRepeater.itemAt(0) || passiveRepeater.itemAt(0);
        if (button)
            button.forceActiveFocus();
    }

    onActiveFocusChanged: if (activeFocus)
        Qt.callLater(focusFirst)
    onVisibleChanged: if (visible)
        Qt.callLater(focusFirst)

    contentWidth: width
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    activeFocusOnTab: true
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    Keys.onPressed: event => {
        const maxY = Math.max(0, contentHeight - height);
        if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown)
            contentY = Math.min(maxY, contentY + (event.key === Qt.Key_Down ? Theme.pad : height));
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp)
            contentY = Math.max(0, contentY - (event.key === Qt.Key_Up ? Theme.pad : height));
        else if (event.key === Qt.Key_Home)
            contentY = 0;
        else if (event.key === Qt.Key_End)
            contentY = maxY;
        else
            return;
        event.accepted = true;
    }

    ColumnLayout {
        id: content
        width: root.width
        spacing: Theme.pad

        Text {
            Layout.fillWidth: true
            text: "Background apps"
            textFormat: Text.PlainText
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(18 * Theme.textScale))
            font.weight: Font.DemiBold
        }

        Text {
            Layout.fillWidth: true
            visible: Services.Tray.count > 0
            text: root.hasActive
                ? "Click to open an app. Right-click for its menu."
                : "Apps here are hidden in the tray until they become active."
            textFormat: Text.PlainText
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Theme.fontBody)
            wrapMode: Text.Wrap
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gap
            visible: root.hasActive

            Text {
                visible: root.hasBoth
                Layout.fillWidth: true
                text: "Active"
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Theme.fontLabel)
                font.weight: Font.DemiBold
            }

            Flow {
                Layout.fillWidth: true
                spacing: Theme.gap

                Repeater {
                    id: activeRepeater
                    model: Services.Tray.activeItems
                    delegate: TrayButton {
                        required property var modelData
                        item: modelData
                        width: 36
                        height: 36
                        onActivated: if (root.state)
                            root.state.collapse()
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gap
            visible: root.hasPassive

            Text {
                visible: root.hasBoth
                Layout.fillWidth: true
                text: "Hidden in tray"
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Theme.fontLabel)
                font.weight: Font.DemiBold
            }

            Flow {
                Layout.fillWidth: true
                spacing: Theme.gap

                Repeater {
                    id: passiveRepeater
                    model: Services.Tray.passiveItems
                    delegate: TrayButton {
                        required property var modelData
                        item: modelData
                        width: 36
                        height: 36
                        opacity: 0.72
                        onActivated: if (root.state)
                            root.state.collapse()
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.rowH * 3
            visible: Services.Tray.count === 0

            Column {
                anchors.centerIn: parent
                width: Math.max(1, parent.width - Theme.pad * 2)
                spacing: Theme.gap

                Symbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "grid_view"
                    size: Math.max(24, Theme.rowH / 2)
                    tint: Theme.muted
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "No background apps"
                    textFormat: Text.PlainText
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(11, Theme.fontBody)
                    font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "Apps that minimise to the system tray will show up here."
                    textFormat: Text.PlainText
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(11, Theme.fontLabel)
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
