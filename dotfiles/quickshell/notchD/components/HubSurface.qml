import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."
import "../services" as Services

FocusScope {
    id: root
    property var state: null
    signal wallpapersRequested
    signal settingRequested(string key, real value)
    readonly property real requiredWidth: 980
    readonly property string tab: state ? state.hubTab : "Dashboard"
    readonly property bool secondary: ["Calendar", "Tray", "Appearance", "Activity", "Limits", "Clipboard", "Workspaces"].indexOf(tab) >= 0
    readonly property var pageSources: ({
            "Workspaces": "WorkspaceOverview.qml",
            "Media": "MediaPage.qml",
            "Performance": "PerformanceSurface.qml",
            "Calendar": "CalendarSurface.qml",
            "Tray": "TraySurface.qml",
            "Appearance": "AppearanceSurface.qml",
            "Activity": "ActivitySurface.qml",
            "Clipboard": "ClipboardSurface.qml",
            "Limits": "UsageSurface.qml"
        })
    HubRail {
        visible: Theme.railNavigation
        width: Theme.railW
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.top: parent.top
        anchors.topMargin: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        state: root.state
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        anchors.leftMargin: 16 + (Theme.railNavigation ? Theme.railW + 16 : 0)
        spacing: 12
        HubHeader {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            state: root.state
            title: root.tab
        }
        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            // Two page slots so a tab change crossfades: the outgoing page keeps
            // its item and fades while the incoming one builds. Dux hosts every
            // tab this way; two slots are enough here because only the previous
            // page ever needs to stay alive.
            property int front: 0
            property string slot0: ""
            property string slot1: ""
            readonly property bool dashboardShown: root.tab === "Dashboard"
            function slotTab(slot) {
                return slot === 0 ? slot0 : slot1;
            }
            function setSlotTab(slot, name) {
                if (slot === 0)
                    slot0 = name;
                else
                    slot1 = name;
            }
            function showPage(name) {
                if (slotTab(front) === name)
                    return;
                const target = 1 - front;
                setSlotTab(target, name);
                front = target;
                retireTimer.restart();
            }
            function wirePage(item, name) {
                if (!item)
                    return;
                if (item.state !== undefined)
                    item.state = root.state;
                if (item.refresh)
                    item.refresh();
                if (["Calendar", "Clipboard", "Appearance", "Activity", "Tray", "Workspaces"].indexOf(name) >= 0)
                    item.forceActiveFocus();
                if (item.closeRequested)
                    item.closeRequested.connect(function () {
                        if (root.state)
                            root.state.collapse();
                    });
                if (item.settingRequested)
                    item.settingRequested.connect(function (key, value) {
                        root.settingRequested(key, value);
                    });
            }
            readonly property string tabName: root.tab
            onTabNameChanged: {
                if (tabName === "Dashboard")
                    retireTimer.restart();
                else
                    showPage(tabName);
            }
            Component.onCompleted: if (tabName !== "Dashboard")
                showPage(tabName)
            Timer {
                id: retireTimer
                interval: Math.max(240, Motion.enter + 90)
                onTriggered: {
                    if (stage.dashboardShown) {
                        if (pageA.opacity <= 0.001)
                            stage.slot0 = "";
                        if (pageB.opacity <= 0.001)
                            stage.slot1 = "";
                        if (pageA.opacity > 0.001 || pageB.opacity > 0.001)
                            retireTimer.restart();
                    } else {
                        const outSlot = 1 - stage.front;
                        const outLoader = outSlot === 0 ? pageA : pageB;
                        if (outLoader.opacity <= 0.001)
                            stage.setSlotTab(outSlot, "");
                        else
                            retireTimer.restart();
                    }
                }
            }
            Row {
                id: dashboard
                anchors.fill: parent
                spacing: 16
                enabled: stage.dashboardShown
                opacity: stage.dashboardShown ? 1 : 0
                visible: opacity > 0.001
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.enter
                        easing.type: Easing.OutCubic
                    }
                }
                readonly property bool wide: width >= 760
                readonly property real mediaWidth: Math.floor((width - 32) * 0.26)
                readonly property real controlsWidth: Math.floor((width - 32) * 0.44)
                onVisibleChanged: if (visible)
                    Services.GameMode.refresh()
                MediaSurface {
                    visible: dashboard.wide
                    width: dashboard.mediaWidth
                    height: parent.height
                    state: root.state
                }
                Flickable {
                    width: dashboard.wide ? dashboard.controlsWidth : dashboard.width
                    height: parent.height
                    contentWidth: width
                    contentHeight: controls.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: controls
                        width: parent.width
                        spacing: 8
                        NotchSlider {
                            width: parent.width
                            implicitHeight: 40
                            label: "Volume"
                            glyph: Services.System.volumeMuted ? "\uf026" : "\uf028"
                            value: Services.System.volume
                            muted: Services.System.volumeMuted
                            canToggle: true
                            onMoved: value => Services.System.setVolume(value)
                            onToggled: Services.System.toggleMute()
                        }
                        NotchSlider {
                            width: parent.width
                            implicitHeight: 40
                            label: "Brightness"
                            glyph: "\uf185"
                            value: Services.System.brightness
                            onMoved: value => Services.System.setBrightness(value)
                        }
                        NotchSlider {
                            width: parent.width
                            implicitHeight: 40
                            label: "Microphone"
                            glyph: Services.System.micMuted ? "\uf131" : "\uf130"
                            value: Services.System.micVolume
                            muted: Services.System.micMuted
                            canToggle: true
                            onMoved: value => Services.System.setMicVolume(value)
                            onToggled: Services.System.toggleMicMute()
                        }
                        Grid {
                            width: parent.width
                            columns: 4
                            spacing: 6
                            readonly property real cellW: Math.max(1, (width - spacing * 3) / 4)
                            CcToggle {
                                width: parent.cellW
                                title: "Wi-Fi"
                                symbol: Services.Network.wifiEnabled ? "wifi" : "wifi_off"
                                checked: Services.Network.wifiEnabled
                                onToggled: Services.Network.toggleWifi()
                                onDetailsRequested: if (root.state)
                                    root.state.openFlyout("wifi")
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "Bluetooth"
                                symbol: "bluetooth"
                                checked: Services.Bluetooth.enabled
                                onToggled: Services.Bluetooth.toggle()
                                onDetailsRequested: if (root.state)
                                    root.state.openFlyout("bluetooth")
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "Audio"
                                symbol: Services.System.volumeMuted ? "volume_off" : "volume_up"
                                checked: !Services.System.volumeMuted
                                onToggled: Services.System.toggleMute()
                                onDetailsRequested: if (root.state)
                                    root.state.openFlyout("audio")
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "Night light"
                                symbol: "dark_mode"
                                checked: Services.System.nightLight
                                onToggled: Services.System.setNightLight(!Services.System.nightLight)
                                onDetailsRequested: if (root.state)
                                    root.state.openFlyout("display")
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "Mic"
                                symbol: Services.System.micMuted ? "mic_off" : "mic"
                                checked: !Services.System.micMuted
                                onToggled: Services.System.toggleMicMute()
                                onDetailsRequested: if (root.state)
                                    root.state.openFlyout("audio")
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "DND"
                                symbol: "notifications"
                                checked: Services.Notifications.dnd
                                onToggled: Services.Notifications.dnd = !Services.Notifications.dnd
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "Keep awake"
                                symbol: "coffee"
                                checked: Services.KeepAwake.active
                                onToggled: {
                                    if (Services.KeepAwake.active)
                                        Services.KeepAwake.stop();
                                    else
                                        Services.KeepAwake.start(30);
                                }
                                onDetailsRequested: if (root.state)
                                    root.state.selectTab("Activity", true)
                            }
                            CcToggle {
                                width: parent.cellW
                                title: "Game mode"
                                symbol: "play_arrow"
                                checked: Services.GameMode.active
                                onToggled: Services.GameMode.toggle()
                            }
                        }
                        Grid {
                            width: parent.width
                            columns: 4
                            spacing: 6
                            Repeater {
                                model: [
                                    {
                                        name: "Walls",
                                        symbol: "wallpaper",
                                        action: "walls"
                                    },
                                    {
                                        name: "Clipboard",
                                        symbol: "content_paste",
                                        action: "Clipboard"
                                    },
                                    {
                                        name: "Capture",
                                        symbol: "photo_camera",
                                        action: "capture"
                                    },
                                    {
                                        name: "Power",
                                        symbol: "power_settings_new",
                                        action: "session"
                                    }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: Math.max(1, (controls.width - 18) / 4)
                                    height: 36
                                    radius: 12
                                    color: utilityMouse.pressed ? Theme.surfacePress : utilityMouse.containsMouse || activeFocus ? Theme.surfaceHover : Theme.surface
                                    border.color: activeFocus ? Theme.accent : "transparent"
                                    activeFocusOnTab: true
                                    Accessible.role: Accessible.Button
                                    Accessible.name: modelData.name
                                    Accessible.onPressAction: activate()
                                    function activate() {
                                        if (!root.state)
                                            return;
                                        if (modelData.action === "walls")
                                            root.wallpapersRequested();
                                        else if (modelData.action === "capture") {
                                            root.state.collapse();
                                            Quickshell.execDetached(["notchd-screenshot"]);
                                        } else if (modelData.action === "session")
                                            root.state.openFlyout("session");
                                        else
                                            root.state.selectTab(modelData.action, true);
                                    }
                                    Keys.onReturnPressed: activate()
                                    Keys.onSpacePressed: activate()
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5
                                        Symbol {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: modelData.symbol
                                            size: 16
                                            tint: Theme.muted
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.name
                                            color: Theme.muted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.max(11, Math.round(11 * Theme.textScale))
                                        }
                                    }
                                    MouseArea {
                                        id: utilityMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: parent.activate()
                                    }
                                }
                            }
                        }
                        Row {
                            width: parent.width
                            height: 30
                            spacing: 8
                            WindowsTile {
                                id: windowsTile
                                width: Math.min(136, Math.max(108, Math.round(parent.width * 0.36)))
                                height: 30
                                state: root.state
                            }
                            TrayStrip {
                                width: Math.max(60, parent.width - windowsTile.width - 8)
                                height: 30
                                state: root.state
                            }
                        }
                        MediaSurface {
                            visible: !dashboard.wide
                            width: parent.width
                            height: visible ? 340 : 0
                            state: root.state
                        }
                        Loader {
                            visible: !dashboard.wide
                            active: visible && root.tab === "Dashboard"
                            width: parent.width
                            height: visible ? 300 : 0
                            source: "NotificationCenter.qml"
                        }
                    }
                }
                Loader {
                    visible: dashboard.wide
                    active: visible && root.tab === "Dashboard"
                    width: dashboard.width - dashboard.mediaWidth - dashboard.controlsWidth - 32
                    height: parent.height
                    source: "NotificationCenter.qml"
                }
            }
            // Two page slots. `front` owns the pointer; the other one keeps its
            // item alive while it fades out, then is released. Loaders resolve
            // synchronously, so the incoming page is built before its fade
            // starts and the pane never dips to empty.
            Loader {
                id: pageA
                readonly property int slot: 0
                anchors.fill: parent
                z: stage.front === slot ? 1 : 0
                active: stage.slot0 !== "" && (!stage.dashboardShown || opacity > 0.001)
                source: stage.slot0 !== "" ? (root.pageSources[stage.slot0] ?? "") : ""
                opacity: stage.front === slot && !stage.dashboardShown ? 1 : 0
                enabled: stage.front === slot && !stage.dashboardShown
                visible: opacity > 0.001
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.enter
                        easing.type: Easing.OutCubic
                    }
                }
                onLoaded: stage.wirePage(item, stage.slot0)
            }
            Loader {
                id: pageB
                readonly property int slot: 1
                anchors.fill: parent
                z: stage.front === slot ? 1 : 0
                active: stage.slot1 !== "" && (!stage.dashboardShown || opacity > 0.001)
                source: stage.slot1 !== "" ? (root.pageSources[stage.slot1] ?? "") : ""
                opacity: stage.front === slot && !stage.dashboardShown ? 1 : 0
                enabled: stage.front === slot && !stage.dashboardShown
                visible: opacity > 0.001
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.enter
                        easing.type: Easing.OutCubic
                    }
                }
                onLoaded: stage.wirePage(item, stage.slot1)
            }
            ActionButton {
                visible: root.secondary && !Theme.railNavigation
                x: 0
                y: 0
                implicitWidth: 36
                implicitHeight: 36
                symbol: "arrow_back"
                Accessible.name: "Back to dashboard"
                onClicked: if (root.state)
                    root.state.back()
            }
        }
    }
}
