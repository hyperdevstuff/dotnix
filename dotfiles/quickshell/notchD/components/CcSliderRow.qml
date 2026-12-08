import QtQuick
import ".."

// A control-centre slider row, matching dux's CcSliderRow: a leading icon
// button (click = mute/toggle), the track filling the middle, and the value on
// the right. Two per row at half width, so it reads as part of the tile grid
// rather than a separate list.
Item {
    id: root

    property string title: ""
    property string symbol: "tune"
    property real value: 0
    property bool muted: false
    property bool canToggle: false
    property bool available: true

    signal moved(real value)
    signal toggled

    implicitHeight: 56
    readonly property real amount: Math.max(0, Math.min(1, value))
    activeFocusOnTab: available

    Accessible.role: Accessible.Slider
    Accessible.name: title
    Accessible.description: muted ? "Muted" : Math.round(amount * 100) + "%"

    function step(delta) {
        moved(Math.max(0, Math.min(1, root.value + delta)));
    }

    Keys.onPressed: event => {
        let delta = 0;
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Up)
            delta = 0.05;
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Down)
            delta = -0.05;
        if (delta) {
            step(delta);
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            moved(0);
            event.accepted = true;
        } else if (event.key === Qt.Key_End) {
            moved(1);
            event.accepted = true;
        }
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.surface
        border.width: 1
        border.color: Theme.hairline
    }

    // Leading icon button: mute for volume/mic, plain glyph otherwise.
    Item {
        id: iconButton
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40

        Rectangle {
            anchors.fill: parent
            radius: root.muted && root.canToggle ? 14 : Theme.radiusSmall
            color: root.muted && root.canToggle ? Theme.accentContainer : Theme.surfacePress
            Behavior on color {
                ColorAnimation {
                    duration: Motion.reduceMotion ? 0 : 140
                }
            }
        }
        Symbol {
            anchors.centerIn: parent
            name: root.symbol
            size: 20
            tint: root.muted && root.canToggle ? Theme.accentContainerInk : Theme.muted
        }
        StateLayer {
            anchors.fill: parent
            radius: 12
            enabled: root.canToggle && root.available
            hovered: iconMouse.containsMouse
            pressed: iconMouse.pressed
            focused: false
        }
        Accessible.role: Accessible.Button
        Accessible.name: root.muted ? "Unmute " + root.title : "Mute " + root.title
        Accessible.onPressAction: if (root.canToggle)
            root.toggled()
        Keys.onReturnPressed: if (root.canToggle)
            root.toggled()
        Keys.onSpacePressed: if (root.canToggle)
            root.toggled()
        MouseArea {
            id: iconMouse
            anchors.fill: parent
            enabled: root.canToggle && root.available
            hoverEnabled: true
            cursorShape: root.canToggle ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.toggled()
        }
    }

    // Track: pill background with an accent fill and a small handle.
    Item {
        id: track
        anchors.left: iconButton.right
        anchors.leftMargin: 10
        anchors.right: valueLabel.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        height: 32

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 10
            radius: 5
            color: Theme.track
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, (parent.width - 4) * (root.muted ? 0 : root.amount))
            height: 10
            radius: 5
            color: root.muted ? Theme.muted : Theme.accent
            Behavior on width {
                enabled: !drag.pressed && !Motion.reduceMotion
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }
        }
        Rectangle {
            x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * root.amount))
            anchors.verticalCenter: parent.verticalCenter
            width: drag.pressed || root.activeFocus ? 16 : 12
            height: width
            radius: width / 2
            color: root.activeFocus ? Theme.fg : Theme.accent
        }
        MouseArea {
            id: drag
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            enabled: root.available
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function update(px) {
                root.moved(Math.max(0, Math.min(1, px / Math.max(1, width))));
            }
            onPressed: mouse => {
                root.forceActiveFocus();
                update(mouse.x);
            }
            onPositionChanged: mouse => {
                if (pressed)
                    update(mouse.x);
            }
            onReleased: mouse => update(mouse.x)
        }
    }

    Text {
        id: valueLabel
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        horizontalAlignment: Text.AlignRight
        text: root.muted ? "Off" : Math.round(root.amount * 100) + "%"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
    }
}
