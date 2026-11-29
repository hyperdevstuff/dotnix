import QtQuick
import QtQuick.Layouts
import ".."

// Compact control-centre toggle: glyph over label, tonal when on. Pressing
// shrinks the radius before the state flips, the way dux's CcTile does, so a
// tap reads as contact rather than a repaint. Hold or right-click opens the
// matching detail flyout, which is where the old subtitle chevron went.
Rectangle {
    id: root
    property string title: ""
    property string symbol: "settings"
    property bool checked: false
    property bool available: true
    readonly property color ink: checked ? Theme.accentContainerInk : Theme.fg
    signal toggled
    signal detailsRequested
    implicitHeight: 54
    radius: press.pressed && available ? Theme.radius : 20
    color: available ? checked ? Theme.accentContainer : Theme.surface : Theme.surface
    opacity: available ? 1 : 0.45
    activeFocusOnTab: available
    Accessible.role: Accessible.CheckBox
    Accessible.name: title
    Accessible.checked: checked
    Accessible.description: "Hold or right-click for details"
    Accessible.onPressAction: activate()
    function activate() {
        if (!available)
            return;
        forceActiveFocus();
        toggled();
    }
    Behavior on radius {
        NumberAnimation {
            duration: Motion.reduceMotion ? 0 : 120
            easing.type: Easing.OutCubic
        }
    }
    Behavior on color {
        ColorAnimation {
            duration: Motion.reduceMotion ? 0 : 120
        }
    }
    StateLayer {
        radius: root.radius
        ink: root.ink
        enabled: root.available
        hovered: press.containsMouse
        pressed: press.pressed
        focused: root.activeFocus
    }
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 4
        Symbol {
            Layout.alignment: Qt.AlignHCenter
            name: root.symbol
            size: 20
            tint: root.ink
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.width - 8
            text: root.title
            color: root.checked ? Theme.accentContainerInk : Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: 11 * Theme.textScale
            font.weight: root.checked ? Font.DemiBold : Font.Medium
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
    }
    MouseArea {
        id: press
        anchors.fill: parent
        hoverEnabled: root.available
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton)
                root.detailsRequested();
            else
                root.activate();
        }
        onPressAndHold: root.detailsRequested()
    }
    Keys.onReturnPressed: activate()
    Keys.onSpacePressed: activate()
}
