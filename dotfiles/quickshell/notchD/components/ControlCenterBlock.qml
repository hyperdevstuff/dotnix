import QtQuick
import Quickshell
import ".."
import "../services" as Services

// The dux control centre, rebuilt inside notchD's dashboard.
//
// dux lays its control centre out as one flat grid of half-width tiles
// (ControlCenterContent.qml → CcTileGrid): no section headings, no card
// groups, just 196 × 56 tiles whose leading icon box carries the state. The
// column count follows the available width, so the same tiles read the same
// way on a narrow and a wide sheet. We do exactly that with a Flow: every
// child is one cell, and the grid re-wraps when the dashboard narrows.
//
// Media and notifications have their own hub tabs, so this block owns the
// whole Dashboard body instead of sharing a three-column row.
Item {
    id: root

    property var state: null

    signal detailsRequested(string kind)
    signal wallpapersRequested

    readonly property real gap: 8
    readonly property real cell: 196
    // dux's CcMetrics derives columns from the sheet width; two is the floor so
    // a tile is never narrower than its icon box plus two words.
    readonly property int columns: Math.max(2, Math.min(4, Math.floor((width + gap) / (cell + gap))))
    readonly property real cellWidth: Math.max(1, (width - gap * (columns - 1)) / columns)
    readonly property real rowHeight: 56
    readonly property real actionHeight: 48

    implicitHeight: content.implicitHeight

    function openDetails(kind) {
        if (kind && kind.length > 0)
            root.detailsRequested(kind);
    }

    Column {
        id: content
        width: parent.width
        spacing: root.gap

        // dux's default sheet starts with the sliders in the top band, then
        // the connectivity tiles, then the rest — the same order here.
        Flow {
            width: parent.width
            spacing: root.gap

            CcSliderRow {
                width: root.cellWidth
                height: root.rowHeight
                title: "Brightness"
                symbol: "light_mode"
                value: Services.System.brightness
                onMoved: value => Services.System.setBrightness(value)
            }
            CcSliderRow {
                width: root.cellWidth
                height: root.rowHeight
                title: "Volume"
                symbol: Services.System.volumeMuted ? "volume_off" : "volume_up"
                value: Services.System.volume
                muted: Services.System.volumeMuted
                canToggle: true
                onToggled: Services.System.toggleMute()
                onMoved: value => Services.System.setVolume(value)
            }
            CcSliderRow {
                width: root.cellWidth
                height: root.rowHeight
                title: "Microphone"
                symbol: Services.System.micMuted ? "mic_off" : "mic"
                value: Services.System.micVolume
                muted: Services.System.micMuted
                canToggle: true
                onToggled: Services.System.toggleMicMute()
                onMoved: value => Services.System.setMicVolume(value)
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Wi-Fi"
                subtitle: Services.Network.wifiEnabled ? (Services.Network.currentSsid || "On") : "Off"
                symbol: Services.Network.wifiEnabled ? "wifi" : "wifi_off"
                available: Services.Network.available
                checked: Services.Network.wifiEnabled
                detailKind: "wifi"
                onToggled: Services.Network.toggleWifi()
                onDetailsRequested: kind => root.openDetails(kind)
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Bluetooth"
                subtitle: Services.Bluetooth.enabled ? (Services.Bluetooth.connectedName || "On") : "Off"
                symbol: Services.Bluetooth.enabled ? "bluetooth" : "bluetooth_disabled"
                available: Services.Bluetooth.available
                checked: Services.Bluetooth.enabled
                detailKind: "bluetooth"
                onToggled: Services.Bluetooth.toggle()
                onDetailsRequested: kind => root.openDetails(kind)
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Sound"
                subtitle: Services.System.sinkName || (Services.System.volumeMuted ? "Muted" : "Speakers")
                symbol: Services.System.volumeMuted ? "volume_off" : "volume_up"
                checked: !Services.System.volumeMuted
                detailKind: "audio"
                onToggled: Services.System.toggleMute()
                onDetailsRequested: kind => root.openDetails(kind)
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Night light"
                subtitle: Services.System.nightLight ? Services.System.nightLightText : "Off"
                symbol: "dark_mode"
                checked: Services.System.nightLight
                onToggled: Services.System.setNightLight(!Services.System.nightLight)
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Do not disturb"
                subtitle: Services.Notifications.dnd ? "On" : "Off"
                symbol: "notifications"
                checked: Services.Notifications.dnd
                onToggled: Services.Notifications.dnd = !Services.Notifications.dnd
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Keep awake"
                subtitle: Services.KeepAwake.active ? Services.KeepAwake.remainingText : "Off"
                symbol: "coffee"
                checked: Services.KeepAwake.active
                onToggled: {
                    if (Services.KeepAwake.active)
                        Services.KeepAwake.stop();
                    else
                        Services.KeepAwake.start(30);
                }
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Game mode"
                subtitle: Services.GameMode.active ? "On" : "Ready"
                symbol: "play_arrow"
                checked: Services.GameMode.active
                onToggled: Services.GameMode.toggle()
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Battery"
                subtitle: Services.System.batteryReady ? (Services.System.batteryPercent + "%" + (Services.System.batteryCharging ? " · Charging" : "")) : "No battery"
                symbol: Services.System.batteryCharging ? "battery_charging_full" : "battery_full"
                available: Services.System.batteryReady
                detailKind: "battery"
                onDetailsRequested: kind => root.openDetails(kind)
            }
            CcTile {
                width: root.cellWidth
                height: root.rowHeight
                title: "Display"
                subtitle: Services.System.brightnessText
                symbol: "brightness_6"
                detailKind: "display"
                onDetailsRequested: kind => root.openDetails(kind)
            }
        }

        // dux's 1×1 action tiles (settings/lock/power) sit in the same grid;
        // here they are the four things the dashboard can open directly.
        Row {
            width: parent.width
            spacing: root.gap
            readonly property real actionWidth: Math.max(1, (width - root.gap * 3) / 4)

            CcTile {
                width: parent.actionWidth
                height: root.actionHeight
                title: "Wallpapers"
                symbol: "wallpaper"
                onToggled: root.wallpapersRequested()
            }
            CcTile {
                width: parent.actionWidth
                height: root.actionHeight
                title: "Clipboard"
                symbol: "content_paste"
                onToggled: if (root.state)
                    root.state.selectTab("Clipboard", true)
            }
            CcTile {
                width: parent.actionWidth
                height: root.actionHeight
                title: "Capture"
                symbol: "photo_camera"
                onToggled: {
                    if (root.state)
                        root.state.collapse();
                    Quickshell.execDetached(["notchd-screenshot"]);
                }
            }
            CcTile {
                width: parent.actionWidth
                height: root.actionHeight
                title: "Power"
                symbol: "power_settings_new"
                onToggled: root.openDetails("session")
            }
        }

        // The tray lives at the bottom of the control centre, on the same grid
        // line as the window list, so the dashboard ends in the same place dux
        // ends its sheet.
        Row {
            width: parent.width
            height: 34
            spacing: root.gap
            WindowsTile {
                id: windowsRow
                width: Math.min(120, Math.max(88, Math.round(parent.width * 0.16)))
                height: parent.height
                state: root.state
            }
            TrayStrip {
                width: Math.max(60, parent.width - windowsRow.width - root.gap)
                height: parent.height
                state: root.state
            }
        }
    }
}
