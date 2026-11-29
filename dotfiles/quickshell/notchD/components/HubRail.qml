import QtQuick
import ".."

// Vertical icon rail for the hub. Icon-only on purpose: the header carries the
// page name, so nine destinations fit in the hub's height without a second
// label column. The rail is chrome, so it never animates on a tab change — only
// the selection pill moves and the content pane crossfades.
Item {
    id: root
    property var state: null

    // Rail order is also Ctrl+Tab order (IslandState.allTabs).
    readonly property var destinations: [
        {
            name: "Dashboard",
            icon: "grid_view"
        },
        {
            name: "Workspaces",
            icon: "desktop_windows"
        },
        {
            name: "Media",
            icon: "music_note"
        },
        {
            name: "Performance",
            icon: "memory"
        },
        {
            name: "Activity",
            icon: "shield"
        },
        {
            name: "Calendar",
            icon: "calendar_month"
        },
        {
            name: "Tray",
            icon: "more_vert"
        },
        {
            name: "Clipboard",
            icon: "content_paste"
        },
        {
            name: "Appearance",
            icon: "palette"
        },
        {
            name: "Limits",
            icon: "storage"
        }
    ]

    readonly property int rowH: 40
    readonly property int rowGap: 2
    readonly property int groupGap: 10
    // A hairline after the fourth row keeps the primary overview pages legible
    // as primary without adding a second control.
    readonly property int groupAfter: 4

    readonly property int selectedIndex: {
        const tab = state ? state.hubTab : "Dashboard";
        for (let i = 0; i < destinations.length; i++) {
            if (destinations[i].name === tab)
                return i;
        }
        return 0;
    }

    function rowY(index) {
        return index * (rowH + rowGap) + (index >= groupAfter ? groupGap : 0);
    }

    function focusRow(index) {
        const n = destinations.length;
        if (n <= 0)
            return;
        const item = rows.itemAt(((index % n) + n) % n);
        if (item)
            item.forceActiveFocus();
    }

    implicitWidth: Theme.railW

    Rectangle {
        id: indicator
        width: root.width
        height: root.rowH
        radius: 12
        color: Theme.accentContainer
        y: root.rowY(root.selectedIndex)
        Behavior on y {
            enabled: !Motion.reduceMotion
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        x: 8
        width: Math.max(1, root.width - 16)
        height: 1
        y: root.rowY(root.groupAfter) - root.groupGap / 2 - 0.5
        color: Theme.hairline
    }

    Repeater {
        id: rows
        model: root.destinations
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool current: root.selectedIndex === index
            width: root.width
            height: root.rowH
            y: root.rowY(index)
            activeFocusOnTab: true
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.name
            Accessible.selected: current
            Accessible.onPressAction: activate()

            function activate() {
                forceActiveFocus();
                if (root.state)
                    root.state.selectTab(modelData.name, true);
            }

            StateLayer {
                radius: 12
                ink: row.current ? Theme.accentContainerInk : Theme.fg
                hovered: mouse.containsMouse
                pressed: mouse.pressed
                focused: row.activeFocus
            }

            Symbol {
                anchors.centerIn: parent
                name: row.modelData.icon
                size: 20
                tint: row.current ? Theme.accentContainerInk : Theme.muted
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.activate()
            }

            Keys.onReturnPressed: activate()
            Keys.onSpacePressed: activate()
            Keys.onDownPressed: root.focusRow(index + 1)
            Keys.onUpPressed: root.focusRow(index - 1)
        }
    }
}
