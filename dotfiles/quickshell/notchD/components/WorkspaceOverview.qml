import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../services" as Services

// Hub page: workspace grid with per-workspace window chips, for niri.
// Data + actions come from the Compositor seam; styling comes from Theme,
// Motion, Symbol and StateLayer. No ScreencopyView / dux-qt-base required.
Flickable {
    id: root
    anchors.fill: parent
    property var state: null
    // Output filter; empty means the focused screen.
    property string output: ""
    // Grid column count for the workspace cards.
    property int columns: 3

    readonly property bool niriReady: Services.Compositor.available && Services.Compositor.compositor === "niri"
    readonly property string screenName: (root.output && root.output.length > 0) ? root.output : Services.Compositor.focusedScreen()
    readonly property var workspaces: root.workspaceList()
    readonly property var windows: Services.Compositor.windows || []
    readonly property int windowCount: root.windows.length
    readonly property int workspaceCount: root.workspaces.length
    readonly property bool empty: !root.niriReady || root.workspaceCount === 0

    readonly property int cols: Math.max(1, root.columns)
    readonly property real cellH: 96
    readonly property real cellGap: 8
    property int selected: 0
    readonly property int activeIndex: Math.max(0, Math.min(root.selected, Math.max(0, root.workspaces.length - 1)))

    function workspaceList() {
        const out = [];
        if (!root.niriReady)
            return out;
        const outName = (root.output && root.output.length > 0) ? root.output : Services.Compositor.focusedScreen();
        let src = [];
        if (outName && outName.length > 0) {
            src = Services.Compositor.workspacesFor(outName);
        } else {
            const list = Services.Compositor.workspacesData || [];
            for (let i = 0; i < list.length; i++) {
                const w = list[i];
                if (!w) continue;
                out.push({
                    id: String(w.id),
                    idx: w.idx,
                    name: Services.Compositor.workspaceLabel(w),
                    output: String(w.output || ""),
                    isUrgent: !!w.is_urgent,
                    isActive: !!w.is_active,
                    isFocused: !!w.is_focused,
                    activeWindowId: w.active_window_id,
                    raw: w
                });
            }
            return out;
        }
        for (let i = 0; i < src.length; i++) {
            const w = src[i];
            if (w) out.push(w);
        }
        return out;
    }

    function gridHeight() {
        const n = root.workspaces.length;
        if (n <= 0) return 0;
        const rows = Math.ceil(n / Math.max(1, root.cols));
        return rows * root.cellH + Math.max(0, rows - 1) * root.cellGap;
    }

    function contentHeight() {
        let h = 30 + 10 + root.gridHeight();
        if (root.empty) h += 48;
        return h;
    }

    function focusFirst() {
        Qt.callLater(() => {
            const item = wsRepeater.itemAt(0);
            if (item) item.forceActiveFocus();
        });
    }

    function moveSelection(delta) {
        const n = root.workspaces.length;
        if (n <= 0) return;
        let next = root.selected + delta;
        if (next < 0) next = 0;
        if (next > n - 1) next = n - 1;
        if (next === root.selected) return;
        root.selected = next;
        Qt.callLater(() => {
            const item = wsRepeater.itemAt(Math.max(0, Math.min(n - 1, next)));
            if (item) {
                item.forceActiveFocus();
                root.contentY = Math.max(0, Math.min(item.y, root.contentHeight - root.height));
            }
        });
    }

    function activateAt(index) {
        const ws = root.workspaces[index];
        if (!ws) return;
        if (root.state) root.state.collapse();
        Services.Compositor.activateWorkspace({
            idx: ws.idx,
            name: ws.name,
            raw: ws.raw
        });
    }

    function activateSelected() {
        root.activateAt(root.activeIndex);
    }

    function focusWindowAndCollapse(id) {
        Services.Compositor.focusWindow(id);
        if (root.state) root.state.collapse();
    }

    clip: true
    contentWidth: width
    contentHeight: root.contentHeight()
    boundsBehavior: Flickable.StopAtBounds
    activeFocusOnTab: true
    onActiveFocusChanged: if (activeFocus) Qt.callLater(focusFirst)
    onVisibleChanged: if (visible) Qt.callLater(focusFirst)

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (root.state) root.state.back();
            event.accepted = true;
            return;
        }
        const n = root.workspaceCount;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (n > 0) {
                root.activateSelected();
                event.accepted = true;
            }
            return;
        }
        if (n <= 0) {
            event.accepted = true;
            return;
        }
        const step = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Up ? -root.cols : event.key === Qt.Key_Down ? root.cols : 0;
        if (step !== 0) {
            root.moveSelection(step);
            event.accepted = true;
        }
    }

    ColumnLayout {
        id: content
        width: parent.width
        spacing: 10

        RowLayout {
            id: header
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            spacing: 8
            Symbol {
                name: "grid_view"
                size: 14
                tint: Theme.muted
                Layout.alignment: Qt.AlignVCenter
            }
            Rectangle {
                id: outputChip
                Layout.alignment: Qt.AlignVCenter
                radius: Theme.radiusSmall
                color: Theme.bgElev
                border.width: 1
                border.color: Theme.hairline
                height: 20
                width: chipLabel.implicitWidth + 12
                Text {
                    id: chipLabel
                    anchors.centerIn: parent
                    text: root.screenName.length > 0 ? root.screenName : "All outputs"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
                    font.letterSpacing: 0.5
                }
            }
            Text {
                id: summary
                Layout.fillWidth: true
                text: root.windowCount + (root.windowCount === 1 ? " window" : " windows") + " · " + root.workspaceCount + (root.workspaceCount === 1 ? " workspace" : " workspaces")
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
                elide: Text.ElideRight
            }
            ActionButton {
                Layout.alignment: Qt.AlignVCenter
                symbol: "desktop_windows"
                label: "Niri Overview"
                enabled: root.niriReady
                onClicked: Services.Compositor.toggleOverview()
            }
        }

        Flow {
            id: workspaceFlow
            Layout.fillWidth: true
            width: parent.width
            height: root.gridHeight()
            spacing: 10
            Repeater {
                id: wsRepeater
                model: root.workspaces
                delegate: Rectangle {
                    id: cell
                    required property var modelData
                    required property int index

                    readonly property var wins: Services.Compositor.windowsForWorkspace(modelData.id)
                    readonly property bool focused: !!modelData.isFocused
                    readonly property bool urgent: !!modelData.isUrgent

                    width: Math.max(120, Math.min(200, (workspaceFlow.width - 30) / 4))
                    height: root.cellH
                    radius: Theme.radiusSmall
                    color: cell.focused ? Theme.accentContainer : (index === root.activeIndex ? Theme.surfaceHover : Theme.surface)
                    border.width: (cell.focused || index === root.activeIndex) ? 2 : 0
                    border.color: Theme.accent
                    Behavior on color {
                        ColorAnimation {
                            duration: Motion.fast
                        }
                    }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: "Workspace " + Services.Compositor.workspaceLabel(modelData)
                    Accessible.onPressAction: cell.activate()

                    function activate() {
                        root.activateAt(index);
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cell.activate()
                    }

                    StateLayer {
                        radius: Theme.radiusSmall
                        ink: Theme.fg
                        hovered: cardMouse.containsMouse
                        pressed: cardMouse.pressed
                        focused: cell.activeFocus
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4
                        Row {
                            width: parent.width
                            spacing: 5
                            Symbol {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "desktop_windows"
                                size: 13
                                tint: cell.focused ? Theme.accentContainerInk : Theme.muted
                            }
                            Text {
                                width: Math.max(0, parent.width - 18)
                                anchors.verticalCenter: parent.verticalCenter
                                text: Services.Compositor.workspaceLabel(modelData)
                                elide: Text.ElideRight
                                color: cell.focused ? Theme.accentContainerInk : Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
                                font.weight: Font.Medium
                            }
                        }
                        Text {
                            width: parent.width
                            text: cell.wins.length === 0 ? "Empty" : (cell.wins.length + (cell.wins.length === 1 ? " window" : " windows"))
                            color: cell.focused ? Theme.accentContainerInk : Theme.muted
                            opacity: cell.focused ? 0.85 : 1
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
                            elide: Text.ElideRight
                        }
                        Flow {
                            id: chipFlow
                            width: parent.width
                            height: Math.max(18, parent.height - 38)
                            clip: true
                            spacing: 4
                            visible: cell.wins.length > 0
                            Repeater {
                                id: chipRepeater
                                model: cell.wins
                                delegate: Rectangle {
                                    id: chip
                                    required property var modelData
                                    required property int index
                                    readonly property bool chipFocused: !!(modelData ? (modelData.activated || modelData.active) : false)
                                    readonly property string icon: Services.Compositor.appIconFor(modelData.appId)
                                    width: Math.min(110, Math.max(64, chipFlow.width / 2 - 2))
                                    height: 20
                                    radius: 9
                                    color: chip.chipFocused ? Theme.accentContainer : Theme.bgElev
                                    border.width: chip.chipFocused ? 1 : 0
                                    border.color: Theme.accent
                                    Row {
                                        anchors.fill: parent
                                        anchors.leftMargin: 5
                                        anchors.rightMargin: 5
                                        spacing: 4
                                        Item {
                                            width: 12
                                            height: 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            Image {
                                                id: chipImg
                                                anchors.fill: parent
                                                source: chip.icon
                                                sourceSize: Qt.size(24, 24)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                asynchronous: true
                                                visible: status === Image.Ready
                                            }
                                            Symbol {
                                                anchors.centerIn: parent
                                                name: "terminal"
                                                size: 12
                                                tint: chip.chipFocused ? Theme.accentContainerInk : Theme.muted
                                                visible: chipImg.status !== Image.Ready
                                            }
                                        }
                                        Text {
                                            width: Math.max(0, parent.width - 16)
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.title || modelData.appId || "Window"
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            color: chip.chipFocused ? Theme.accentContainerInk : Theme.fg
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: event => {
                                            if (event.button === Qt.MiddleButton) {
                                                Services.Compositor.closeWindow(modelData.id);
                                            } else {
                                                root.focusWindowAndCollapse(modelData.id);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: cell.urgent
                        x: parent.width - 8
                        y: 2
                        width: 6
                        height: 6
                        radius: 3
                        color: Theme.danger
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.preferredHeight: root.empty ? 48 : 0
            visible: root.empty
            text: "No workspaces available"
            horizontalAlignment: Text.AlignCenter
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
        }
    }
}
