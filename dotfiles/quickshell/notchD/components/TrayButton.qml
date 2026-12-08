import QtQuick
import QtQuick.Controls
import Quickshell.Services.SystemTray
import ".."

Rectangle {
    id: root

    required property var item
    property bool showLabel: false

    readonly property string title: {
        if (!item)
            return "Background app";
        const candidates = [item.tooltipTitle, item.title, item.id];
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
    readonly property bool menuVisible: contextMenu.visible
    readonly property bool needsAttention: !!item && item.status === Status.NeedsAttention

    signal activated

    implicitWidth: showLabel ? Math.max(36, labelRow.implicitWidth + 20) : 36
    implicitHeight: 36
    radius: Theme.radiusSmall
    color: menuVisible || mouse.containsMouse ? Theme.surfaceHover : Theme.surface
    border.width: root.activeFocus ? 1 : 0
    border.color: Theme.fg
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: root.title
    Accessible.description: item && item.hasMenu ? "Open app menu" : "Activate app"
    Accessible.onPressAction: activate()

    function activate() {
        if (!item)
            return;
        // Right-click/onlyMenu items route to the menu instead of activating.
        if (item.onlyMenu) {
            if (item.hasMenu)
                openMenu();
            return;
        }
        item.activate();
        activated();
    }

    function openMenu() {
        if (!item || !item.hasMenu || !item.menu)
            return;
        if (contextMenu.visible)
            contextMenu.close();
        else
            contextMenu.open();
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            activate();
            event.accepted = true;
        } else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
            openMenu();
            event.accepted = true;
        }
    }

    onVisibleChanged: if (!visible && contextMenu.visible)
        contextMenu.close()

    StateLayer {
        radius: root.radius
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus
        enabled: root.enabled
    }

    Row {
        id: labelRow
        anchors.centerIn: parent
        spacing: root.showLabel ? Theme.gap : 0

        TrayIcon {
            anchors.verticalCenter: parent.verticalCenter
            item: root.item
            iconSize: 18
        }

        Text {
            visible: root.showLabel
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 140)
            text: root.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Theme.fontLabel)
        }
    }

    Rectangle {
        visible: root.needsAttention
        width: 6
        height: 6
        radius: 3
        color: Theme.accent
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 5
    }

    TrayMenu {
        id: contextMenu
        menuHandle: root.item && root.item.hasMenu ? root.item.menu : null
        x: 0
        y: root.height + 4
        onMenuHandleChanged: if (!menuHandle)
            close()
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            root.forceActiveFocus();
            if (event.button === Qt.RightButton)
                root.openMenu();
            else if (event.button === Qt.MiddleButton && root.item)
                root.item.secondaryActivate();
            else
                root.activate();
        }
        onWheel: event => {
            if (!root.item)
                return;
            const horizontal = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y);
            root.item.scroll(horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
            event.accepted = true;
        }
    }

    ToolTip {
        id: tooltip
        visible: mouse.containsMouse && !contextMenu.visible
        delay: 500
        text: item ? (item.tooltipTitle || item.title || "") : ""
        contentItem: Text {
            text: tooltip.text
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
