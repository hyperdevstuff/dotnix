import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../services" as Services

Flickable {
    id: root
    property var state: null
    function focusFirst() {
        const button = trayButtons.itemAt(0);
        if (button)
            button.forceActiveFocus();
    }
    onActiveFocusChanged: if (activeFocus)
        Qt.callLater(focusFirst)
    onVisibleChanged: if (visible)
        Qt.callLater(focusFirst)
    contentWidth: width
    contentHeight: content.implicitHeight
    activeFocusOnTab: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown)
            contentY = Math.min(Math.max(0, contentHeight - height), contentY + (event.key === Qt.Key_Down ? Theme.pad : height));
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp)
            contentY = Math.max(0, contentY - (event.key === Qt.Key_Up ? Theme.pad : height));
        else
            return;
        event.accepted = true;
    }
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    ColumnLayout {
        id: content
        width: root.width
        spacing: Theme.pad
        Text {
            Layout.leftMargin: 46
            Layout.preferredHeight: Theme.headerH
            verticalAlignment: Text.AlignVCenter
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
            text: Services.Tray.activeCount ? "Click to open an app. Right-click for its menu." : "No background apps are currently active."
            textFormat: Text.PlainText
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Theme.fontBody)
            wrapMode: Text.Wrap
        }

        // Active (non-Passive) apps.
        Flow {
            Layout.fillWidth: true
            spacing: Theme.gap
            Repeater {
                id: trayButtons
                model: Services.Tray.activeItems
                delegate: TrayButton {
                    required property var modelData
                    item: modelData
                    showLabel: true
                    width: Math.max(1, (parent.width - Theme.gap * (Math.max(1, Math.floor(parent.width / 200)) - 1)) / Math.max(1, Math.floor(parent.width / 200)))
                    onActivated: if (root.state)
                        root.state.collapse()
                }
            }
        }

        // Clean empty state when nothing at all is registered.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.rowH * 3
            visible: Services.Tray.count === 0
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: emptyTitle.top
                anchors.bottomMargin: Theme.gap
                name: "grid_view"
                size: Theme.rowH / 2
                tint: Theme.muted
            }
            Text {
                id: emptyTitle
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(1, parent.width - Theme.pad * 2)
                horizontalAlignment: Text.AlignHCenter
                text: "No apps have registered a tray icon."
                textFormat: Text.PlainText
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Theme.fontBody)
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }
            Text {
                anchors.top: emptyTitle.bottom
                anchors.topMargin: Theme.gap / 2
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Theme.pad
                anchors.rightMargin: Theme.pad
                horizontalAlignment: Text.AlignHCenter
                text: "Apps appear here when they offer a system-tray icon. Enable that option in the app if needed."
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Theme.fontLabel)
                wrapMode: Text.WordWrap
            }
        }

        // Compact muted Passive section so nothing is silently lost.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gap
            visible: Services.Tray.passiveItems.length > 0
            Text {
                Layout.fillWidth: true
                text: "Passive"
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
                    model: Services.Tray.passiveItems
                    delegate: TrayButton {
                        required property var modelData
                        item: modelData
                        showLabel: true
                        opacity: 0.6
                        width: Math.max(1, (parent.width - Theme.gap * (Math.max(1, Math.floor(parent.width / 200)) - 1)) / Math.max(1, Math.floor(parent.width / 200)))
                        onActivated: if (root.state)
                            root.state.collapse()
                    }
                }
            }
        }
    }
}
