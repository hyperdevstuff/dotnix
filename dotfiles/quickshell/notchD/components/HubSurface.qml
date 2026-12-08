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
    readonly property bool secondary: ["Calendar", "Tray", "Appearance", "Activity", "Clipboard", "Workspaces"].indexOf(tab) >= 0
    readonly property var pageSources: ({
            "Workspaces": "WorkspaceOverview.qml",
            "Media": "MediaPage.qml",
            "Performance": "PerformanceSurface.qml",
            "Calendar": "CalendarSurface.qml",
            "Tray": "TraySurface.qml",
            "Appearance": "AppearanceSurface.qml",
            "Activity": "ActivitySurface.qml",
            "Clipboard": "ClipboardSurface.qml"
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
            // The dux control centre owns the whole dashboard. It is a
            // Flickable so a narrow hub can still reach the last row; at the
            // hub's normal width every row fits without scrolling.
            Flickable {
                id: dashboard
                anchors.fill: parent
                enabled: stage.dashboardShown
                opacity: stage.dashboardShown ? 1 : 0
                visible: opacity > 0.001
                contentWidth: width
                contentHeight: ccBlock.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.enter
                        easing.type: Easing.OutCubic
                    }
                }
                onVisibleChanged: if (visible)
                    Services.GameMode.refresh()
                ControlCenterBlock {
                    id: ccBlock
                    width: dashboard.width
                    state: root.state
                    onDetailsRequested: kind => {
                        if (root.state)
                            root.state.openFlyout(kind);
                    }
                    onWallpapersRequested: root.wallpapersRequested()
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
