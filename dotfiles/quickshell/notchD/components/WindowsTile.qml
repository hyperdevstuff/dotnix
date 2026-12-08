import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../services" as Services

// Compact Windows pill for the Dashboard Control Center: shows up to 3 app
// icons plus window count, sitting beside TrayStrip in a horizontal row.
Rectangle {
    id: root

    property var state: null
    readonly property var windows: Services.Compositor.windows || []
    readonly property int count: windows.length
    readonly property var appIds: {
        const ids = [];
        for (let i = 0; i < windows.length; i++) {
            const id = windows[i] && windows[i].appId ? String(windows[i].appId) : "";
            if (id && ids.indexOf(id) < 0)
                ids.push(id);
        }
        return ids;
    }
    readonly property var displayAppIds: appIds.length > 0 ? appIds.slice(0, 2) : ["__fallback__"]
    readonly property string labelText: count === 0 ? "0 windows" : count === 1 ? "1 window" : count + " windows"

    implicitHeight: 30
    // Narrow on purpose: it shares one 30px row with the tray strip.
    implicitWidth: 88
    radius: 10
    color: mouseArea.containsMouse ? Theme.surfaceHover : Theme.surface
    border.width: root.activeFocus ? 1 : 0
    border.color: Theme.accent
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: labelText
    Accessible.description: "Open workspaces and windows overview"
    Accessible.onPressAction: activate()

    function activate() {
        if (root.state && typeof root.state.selectTab === "function")
            root.state.selectTab("Workspaces", true);
    }

    StateLayer {
        radius: root.radius
        ink: Theme.fg
        hovered: mouseArea.containsMouse
        pressed: mouseArea.pressed
        focused: root.activeFocus
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 5

        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: 3
            Repeater {
                model: root.displayAppIds
                delegate: Item {
                    id: iconSlot
                    required property string modelData
                    width: 16
                    height: 16
                    readonly property string iconSrc: modelData === "__fallback__" || typeof Services.Compositor.appIconFor !== "function"
                        ? ""
                        : Services.Compositor.appIconFor(modelData)

                    Image {
                        id: appIcon
                        anchors.fill: parent
                        source: iconSlot.iconSrc
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                    Symbol {
                        anchors.centerIn: parent
                        name: "desktop_windows"
                        size: 14
                        tint: Theme.muted
                        visible: appIcon.status !== Image.Ready
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            text: root.labelText
            textFormat: Text.PlainText
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
            font.weight: Font.Medium
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.forceActiveFocus();
            root.activate();
        }
    }

    Keys.onReturnPressed: activate()
    Keys.onEnterPressed: activate()
    Keys.onSpacePressed: activate()

    ToolTip.visible: mouseArea.containsMouse
    ToolTip.delay: 500
    ToolTip.text: root.labelText + " · Click for overview"
}
