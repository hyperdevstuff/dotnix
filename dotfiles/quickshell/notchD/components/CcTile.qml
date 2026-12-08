import QtQuick
import ".."

// One control-centre tile, the way dux draws them (Widgets/CcTile.qml): a
// leading icon box with the name and its current state stacked beside it. The
// whole tile takes the accent container while the setting is on, so a row of
// tiles can be read without reading the labels.
//
// dux's interaction model is kept too: a tile that has a detail page opens it
// on click, while its icon box still toggles the setting in place. A tile with
// no detail page toggles from anywhere. Right-click and press-and-hold always
// open details.
Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property string symbol: "settings"
    property bool checked: false
    property bool available: true
    // A non-empty kind means clicking opens details instead of toggling; the
    // icon box keeps toggling in place.
    property string detailKind: ""

    signal toggled
    signal detailsRequested(string kind)

    implicitHeight: 56
    readonly property bool opensDetails: detailKind.length > 0
    // dux tints the whole tile with `primaryContainer` while the setting is on
    // and switches the label to `onPrimaryContainer` (Theme.ccTileActiveBg /
    // ccTileActiveText in "primaryContainer" mode).
    readonly property color ink: checked ? Theme.accentContainerInk : Theme.fg
    readonly property color subtitleInk: checked ? Theme.accentContainerInk : Theme.muted
    readonly property color boxColor: checked ? "transparent" : Theme.surfacePress
    readonly property color boxInk: checked ? Theme.accentContainerInk : Theme.muted
    readonly property color bodyColor: checked && available ? Theme.accentContainer : Theme.surface

    activeFocusOnTab: available
    opacity: available ? 1 : 0.45

    Accessible.role: opensDetails ? Accessible.Button : Accessible.CheckBox
    Accessible.checkable: !opensDetails
    Accessible.checked: checked
    Accessible.name: title
    Accessible.description: subtitle.length ? subtitle : (opensDetails ? "Show details" : "Toggle " + title)
    Accessible.onPressAction: activate()

    function activate() {
        if (!available)
            return;
        forceActiveFocus();
        if (opensDetails)
            detailsRequested(detailKind);
        else
            toggled();
    }

    // Body: pill-shaped rest, shrinking on press the way dux's shape morph does.
    Rectangle {
        id: body
        anchors.fill: parent
        radius: press.pressed ? Theme.radiusSmall : Theme.radius
        color: root.bodyColor
        border.width: 1
        border.color: root.checked ? Theme.accentContainer : Theme.hairline
        Behavior on color {
            ColorAnimation {
                duration: Motion.reduceMotion ? 0 : 140
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: Motion.reduceMotion ? 0 : 120
                easing.type: Easing.OutCubic
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Motion.reduceMotion ? 0 : 140
            }
        }
    }

    StateLayer {
        anchors.fill: body
        radius: body.radius
        ink: root.ink
        enabled: root.available
        hovered: press.containsMouse
        pressed: press.pressed
        focused: root.activeFocus
    }

    // Whole-tile target, under the icon box so the box can own its clicks.
    MouseArea {
        id: press
        anchors.fill: parent
        enabled: root.available
        hoverEnabled: root.available
        cursorShape: root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton || root.opensDetails)
                root.detailsRequested(root.detailKind);
            else
                root.toggled();
        }
        onPressAndHold: root.detailsRequested(root.detailKind)
    }

    // Icon box: leading square, tonal while the tile is off and cleared on an
    // active tile where the body tint carries the state.
    Rectangle {
        id: iconBox
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40
        radius: root.checked ? 18 : 13
        color: root.boxColor
        Behavior on radius {
            NumberAnimation {
                duration: Motion.reduceMotion ? 0 : 140
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: Motion.reduceMotion ? 0 : 140
            }
        }

        Symbol {
            anchors.centerIn: parent
            name: root.symbol
            size: 22
            tint: root.boxInk
        }

        StateLayer {
            anchors.fill: parent
            radius: iconBox.radius
            ink: root.boxInk
            enabled: root.opensDetails && root.available
            hovered: boxPress.containsMouse
            pressed: boxPress.pressed
        }

        // dux keeps the toggle on the icon box for tiles that also have a page.
        MouseArea {
            id: boxPress
            anchors.fill: parent
            enabled: root.opensDetails && root.available
            hoverEnabled: root.opensDetails && root.available
            cursorShape: root.opensDetails && root.available ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: root.forceActiveFocus()
            onClicked: root.toggled()
        }
    }

    Column {
        anchors.left: iconBox.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            text: root.title
            color: root.ink
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(12 * Theme.textScale))
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            text: root.subtitle
            color: root.subtitleInk
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
            elide: Text.ElideRight
            visible: text.length > 0
        }
    }

    Keys.onReturnPressed: activate()
    Keys.onSpacePressed: activate()
}
