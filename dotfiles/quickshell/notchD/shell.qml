//@ pragma UseQApplication
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Polkit
import QtQuick
import "services" as Services
import "components" as Components

ShellRoot {
    id: shell

    WallpaperFx {}

    // Cross-restart settings. JsonAdapter keeps the QML side declarative;
    // FileView writes atomically and reloads if the file changes on disk.
    //
    // A stable path is deliberate: Quickshell.statePath() is keyed by the
    // config path, which changes every time home-manager rebuilds the store
    // symlink. Keeping settings under ~/.local/state/notchD means module order
    // and visibility survive system rebuilds as well as restarts.
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")

    FileView {
        id: settingsFile
        path: shell.stateHome + "/notchD/settings.json"
        blockLoading: true
        // notchD is the only writer. Watching the file would reload our own
        // writes and race with rapid module edits (toggle, then move).
        watchChanges: false
        // Coalesce rapid edits into one atomic write of the final state.
        onAdapterUpdated: saveTimer.restart()
        onLoaded: shell.applySettings()
        onLoadFailed: error => {
            // First run: seed defaults so the next launch has a file to read.
            // Defer until the failed read has fully unwound.
            if (error === FileViewError.FileNotFound)
                Qt.callLater(() => settingsFile.writeAdapter());
        }

        JsonAdapter {
            id: settings
            property string style: "pill"   // pill | notch
            property bool hidden: false
            property string modulesOrder: "wifi,bluetooth,battery,audio,display,session"
            property string modulesEnabled: "wifi,bluetooth,battery,audio,display,session"
            property bool nightLight: false
            property int nightLightTemp: 3500
            property real surfaceOpacity: 1.0
            property bool use12HourClock: false
            property bool reduceMotion: false
            property real textScale: 1.0
        }
    }

    Timer {
        id: saveTimer
        interval: 180
        onTriggered: settingsFile.writeAdapter()
    }

    readonly property var primaryScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    // Global light/dark mode. `wp` writes the effective mode here after
    // matugen runs (auto follows the wallpaper; `wp theme light|dark` forces
    // it). notchD follows the same file as the rest of the desktop.
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    FileView {
        path: shell.configHome + "/wallpapers/theme"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: {
            const value = text().trim();
            Theme.modePreference = ["light", "dark", "auto"].indexOf(value) >= 0 ? value : "auto";
        }
    }

    FileView {
        id: modeView
        path: shell.configHome + "/matugen/generated/mode"
        watchChanges: true
        onFileChanged: reload()
        onTextChanged: shell.applyThemeMode()
    }

    function applyThemeMode() {
        const m = String(modeView.text()).trim();
        if (m === "light" || m === "dark")
            Theme.dark = m === "dark";
    }

    Component.onCompleted: {
        applyThemeMode();
        applySettings();
        Services.KeepAwake.window = win;
    }

    function applySettings() {
        if (settingsFile.loaded) {
            if (settings.modulesOrder.length > 0)
                Modules.orderCsv = settings.modulesOrder;
            if (settings.modulesEnabled.length > 0)
                Modules.enabledCsv = settings.modulesEnabled;
            Theme.notchMode = settings.style === "notch";
            Theme.surfaceOpacity = Math.max(0.7, Math.min(1, settings.surfaceOpacity));
            Theme.use12HourClock = settings.use12HourClock;
            Theme.textScale = Math.max(1, Math.min(1.2, settings.textScale));
            Motion.reduceMotion = settings.reduceMotion;
            Services.System.nightLightTemp = Math.max(Services.System.nightLightMin, Math.min(Services.System.nightLightMax, settings.nightLightTemp));
            Services.System.setNightLight(settings.nightLight);
        }
    }

    function setAppearance(key, value) {
        if (!isFinite(value))
            return;
        if (key === "clock12")
            settings.use12HourClock = value !== 0;
        else if (key === "reduceMotion")
            settings.reduceMotion = value !== 0;
        else if (key === "textScale")
            settings.textScale = Math.max(1, Math.min(1.2, value));
        else if (key === "opacity")
            settings.surfaceOpacity = Math.max(0.7, Math.min(1, value));
        else if (key === "notch")
            settings.style = value ? "notch" : "pill";
    }

    // Keep Theme's shape flag in sync with the persisted style so panels and
    // the flyout inner corners can react without every file reading settings.
    Connections {
        target: settings
        function onStyleChanged() {
            Theme.notchMode = settings.style === "notch";
        }
        function onSurfaceOpacityChanged() {
            Theme.surfaceOpacity = Math.max(0.7, Math.min(1, settings.surfaceOpacity));
        }
        function onUse12HourClockChanged() {
            Theme.use12HourClock = settings.use12HourClock;
        }
        function onTextScaleChanged() {
            Theme.textScale = Math.max(1, Math.min(1.2, settings.textScale));
        }
        function onReduceMotionChanged() {
            Motion.reduceMotion = settings.reduceMotion;
        }
    }

    // Night light is a tint, not a gamma ramp, so it is plain state. Persist
    // both the enabled flag and the Kelvin value.
    Connections {
        target: Services.System
        function onNightLightChanged() {
            settings.nightLight = Services.System.nightLight;
        }
        function onNightLightTempChanged() {
            settings.nightLightTemp = Services.System.nightLightTemp;
        }
    }

    // Persist registry changes as they happen.
    Connections {
        target: Modules
        function onOrderCsvChanged() {
            settings.modulesOrder = Modules.orderCsv;
        }
        function onEnabledCsvChanged() {
            settings.modulesEnabled = Modules.enabledCsv;
        }
    }

    IslandState {
        id: islandState
        hidden: settings.hidden
        onHiddenChanged: settings.hidden = hidden
    }

    // Native session lock, idle actions and the shell services.
    LockScreen {
        id: lockScreen
    }

    Connections {
        target: Services.Session
        function onLockRequested() {
            if (!lockScreen.locked)
                lockScreen.lock();
        }
    }

    Connections {
        target: Services.Idle
        function onLockRequested() {
            if (!lockScreen.locked)
                lockScreen.lock();
        }
        function onDisplayOffRequested() {
            Services.Session.powerOffMonitors();
        }
        function onSuspendRequested() {
            if (!lockScreen.locked)
                lockScreen.lock();
        }
    }

    // Wait for the compositor to confirm the lock, then recheck eligibility.
    readonly property bool idleSuspendReady: Services.Idle.suspendDue && lockScreen.locked && lockScreen.secure
    onIdleSuspendReadyChanged: if (idleSuspendReady) Qt.callLater(suspendIfStillIdle)
    function suspendIfStillIdle() {
        if (idleSuspendReady)
            Services.Session.suspend();
    }

    // Now playing is a passive live activity: the idle pill shows a compact
    // album-art indicator and updates in place. It must never auto-expand the
    // media card or request keyboard focus when a track changes; expanded
    // media stays user-initiated (Mod+Alt+M, the hub chip, or the IPC call).

    // Right-click on the empty desktop: wallpaper actions.
    DesktopMenu {
        id: desktopMenu
        screen: shell.primaryScreen
    }

    // Desktop home widgets: small stat squares on the wallpaper. They live on
    // a bottom layer behind normal windows and are only mapped on the home
    // workspace (position 1). Mod+Alt+H toggles them.
    HomeWidgets {
        id: homeWidgets
        screen: shell.primaryScreen
    }

    // Native org.freedesktop.Notifications server + top-right cards. Lives in
    // this process, so no extra daemon and no extra idle CPU. Hidden while
    // locked (privacy) and while the side flyout is open (both sit right).
    NotificationPopups {
        id: notificationPopups
        screen: shell.primaryScreen
        suppressed: lockScreen.locked || islandState.mode === "hub" || islandState.mode === "flyout" || islandState.mode === "media" || islandState.mode === "runner"
    }

    // ------------------------------------------------------------- polkit
    PolkitAgent {
        id: polkitAgent
        onAuthenticationRequestStarted: {
            if (wallpaperLoader.item)
                wallpaperLoader.item.shown = false;
            islandState.openAuth();
        }
        onIsActiveChanged: {
            if (polkitAgent.isActive)
                islandState.openAuth();
            else if (islandState.mode === "auth")
                islandState.closeAuth();
        }
    }

    Timer {
        id: authCloseTimer
        interval: 450
        onTriggered: if (islandState.mode === "auth")
            islandState.closeAuth()
    }

    Connections {
        target: polkitAgent.flow
        ignoreUnknownSignals: true
        function onIsCompletedChanged() {
            if (polkitAgent.flow && polkitAgent.flow.isCompleted)
                authCloseTimer.restart();
        }
    }

    function dismissTop() {
        if (islandState.mode === "auth") {
            if (polkitAgent.flow)
                polkitAgent.flow.cancelAuthenticationRequest();
            else
                islandState.back();
            return;
        }
        if (islandState.mode === "runner")
            islandState.closeRunner();
        else
            islandState.back();
    }

    function runAction(action, value) {
        if (islandState.mode !== "runner" || lockScreen.locked)
            return;
        islandState.closeRunner();
        islandState.collapse();
        if (["calendar", "tray", "appearance", "activity", "workspaces"].indexOf(action) >= 0) {
            islandState.selectTab(({
                    calendar: "Calendar",
                    tray: "Tray",
                    appearance: "Appearance",
                    activity: "Activity",
                    workspaces: "Workspaces"
                })[action]);
        } else if (action === "screenshot") {
            Quickshell.execDetached(["notchd-screenshot"]);
        } else if (action === "rebuild" && value === "switch") {
            const flake = Quickshell.env("HOME") + "/dotnix#LOQ";
            Quickshell.execDetached(["kitty", "--hold", "--title", "NixOS rebuild (LOQ)", "-e",
                "sudo", "nixos-rebuild", "switch", "--flake", flake]);
        } else if (action === "wallpaper") {
            wallpaperLoader.active = true;
            if (wallpaperLoader.item)
                wallpaperLoader.item.shown = true;
        } else if (action === "theme" || action === "scheme" || action === "variant")
            Quickshell.execDetached(["wp", action, String(value)]);
        else if (action === "transparency") {
            const n = value === "opaque" ? 1 : value === "translucent" ? 0.85 : Number(value);
            if (isFinite(n))
                settings.surfaceOpacity = Math.max(0.7, Math.min(1, n));
        } else if (action === "lock")
            Services.Session.lock();
        else if (action === "sleep")
            Services.Session.suspend();
        else if (action === "reboot" && value === "confirm")
            Services.Session.reboot();
        else if (action === "shutdown" && value === "confirm")
            Services.Session.poweroff();
    }

    // Workspace OSD: only after the first event-stream snapshot, so startup
    // does not flash a card.
    property string lastWorkspaceName: ""

    Connections {
        target: Services.Compositor
        function onWorkspacesDataChanged() {
            const name = Services.Compositor.focusedWorkspaceName();
            if (shell.lastWorkspaceName.length > 0 && name.length > 0 && name !== shell.lastWorkspaceName)
                islandState.showOsd("workspace");
            shell.lastWorkspaceName = name;
        }
    }

    // --------------------------------------------------------------- overlay
    // Night light tint. Full screen, click-through, overlay layer. An empty
    // mask keeps all pointer input, and keyboard focus stays off, so this is
    // purely a visual filter. It sits below the island window.
    PanelWindow {
        id: nightLightWin
        screen: shell.primaryScreen
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        color: "transparent"
        aboveWindows: true
        focusable: false
        exclusiveZone: 0
        visible: Services.System.nightLightAlpha > 0.001
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "notchD-nightlight"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {}

        Components.NightLight {
            anchors.fill: parent
        }
    }

    PanelWindow {
        id: win
        screen: shell.primaryScreen
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Math.min(560, shell.primaryScreen ? shell.primaryScreen.height : 560)
        color: "transparent"
        aboveWindows: true
        // WlrLayershell.keyboardFocus below is the sole focus authority.
        exclusiveZone: 0
        visible: !islandState.hidden && !lockScreen.locked
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "notchD"
        WlrLayershell.keyboardFocus: islandState.keyboardInteractive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            Region {
                x: notch.x + notch.maskX
                y: notch.y + notch.maskY
                width: notch.maskW
                height: notch.maskH
                radius: Math.round(notch.surfaceRadius)
                topLeftRadius: Math.round(notch.maskTopLeft)
                topRightRadius: Math.round(notch.maskTopRight)
                bottomLeftRadius: Math.round(notch.maskBottomLeft)
                bottomRightRadius: Math.round(notch.maskBottomRight)
            }
            Region {
                x: notch.x + notch.mask2X
                y: notch.y + notch.mask2Y
                width: notch.mask2W
                height: notch.mask2H
                radius: Math.round(Theme.radius)
                topLeftRadius: Math.round(notch.mask2TopLeft)
                topRightRadius: Math.round(notch.mask2TopRight)
                bottomLeftRadius: Math.round(notch.mask2BottomLeft)
                bottomRightRadius: Math.round(notch.mask2BottomRight)
            }
        }

        NotchD {
            id: notch
            x: Math.round((win.width - notch.hubW) / 2)
            y: Theme.topGap
            state: islandState
            screen: shell.primaryScreen
            polkitFlow: polkitAgent.flow
            notchMode: Theme.notchMode
            onWallpapersRequested: {
                if (lockScreen.locked)
                    return;
                islandState.collapse();
                wallpaperLoader.active = true;
                if (wallpaperLoader.item)
                    wallpaperLoader.item.shown = true;
            }
            onRunnerActionRequested: (action, value) => shell.runAction(action, value)
            onSettingRequested: (key, value) => shell.setAppearance(key, value)
        }
    }

    Loader {
        id: wallpaperLoader
        active: false
        source: "WallpaperPicker.qml"
        onLoaded: if (item) {
            item.screen = shell.primaryScreen;
            item.shown = !lockScreen.locked;
        }
        Connections {
            target: wallpaperLoader.item
            ignoreUnknownSignals: true
            function onCloseRequested() {
                wallpaperLoader.item.shown = false;
            }
        }
    }
    Connections {
        target: lockScreen
        function onLockedChanged() {
            if (lockScreen.locked && wallpaperLoader.item)
                wallpaperLoader.item.shown = false;
        }
    }

    // Dismiss layer: full screen, mask subtracts both island surfaces so
    // clicks inside reach the island and clicks anywhere else step back.
    PanelWindow {
        id: dismissWin
        screen: shell.primaryScreen
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        color: "transparent"
        aboveWindows: true
        focusable: false
        exclusiveZone: 0
        visible: islandState.interactive && !lockScreen.locked
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "notchD-dismiss"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        mask: Region {
            width: dismissWin.width
            height: dismissWin.height
            Region {
                x: notch.x + notch.maskX
                y: notch.y + notch.maskY
                width: notch.maskW
                height: notch.maskH
                radius: Math.round(notch.surfaceRadius)
                topLeftRadius: Math.round(notch.maskTopLeft)
                topRightRadius: Math.round(notch.maskTopRight)
                bottomLeftRadius: Math.round(notch.maskBottomLeft)
                bottomRightRadius: Math.round(notch.maskBottomRight)
                intersection: Intersection.Subtract
            }
            Region {
                x: notch.x + notch.mask2X
                y: notch.y + notch.mask2Y
                width: notch.mask2W
                height: notch.mask2H
                radius: Math.round(Theme.radius)
                topLeftRadius: Math.round(notch.mask2TopLeft)
                topRightRadius: Math.round(notch.mask2TopRight)
                bottomLeftRadius: Math.round(notch.mask2BottomLeft)
                bottomRightRadius: Math.round(notch.mask2BottomRight)
                intersection: Intersection.Subtract
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: shell.dismissTop()
        }
    }

    // ----------------------------------------------------------------- IPC
    IpcHandler {
        target: "notchD"

        function toggle() {
            islandState.setHidden(!islandState.hidden);
        }
        function hide() {
            islandState.setHidden(true);
        }
        function show() {
            islandState.setHidden(false);
        }
        function expand() {
            islandState.openHub();
        }
        function collapse() {
            islandState.collapse();
        }
        function back() {
            islandState.back();
        }
        function toggleExpanded() {
            islandState.toggleExpanded();
        }
        function peek(s: string) {
            islandState.peek(s, 0);
        }

        function openHub() {
            islandState.openHub();
        }
        function openTab(tab: string) {
            if (["Dashboard", "Workspaces", "Media", "Performance", "Limits", "Clipboard", "Calendar", "Tray", "Appearance", "Activity"].indexOf(tab) >= 0 && !lockScreen.locked)
                islandState.selectTab(tab);
        }
        function openWorkspaces() {
            if (!lockScreen.locked)
                islandState.selectTab("Workspaces");
        }
        function openAppearance() {
            if (!lockScreen.locked)
                islandState.selectTab("Appearance");
        }
        function openActivity() {
            if (!lockScreen.locked)
                islandState.selectTab("Activity");
        }
        function setAppearance(key: string, value: real) {
            shell.setAppearance(key, value);
        }
        function keepAwake(minutes: int) {
            if (!lockScreen.locked)
                Services.KeepAwake.start(minutes);
        }
        function stopKeepAwake() {
            Services.KeepAwake.stop();
        }

        function openCalendar() {
            if (!lockScreen.locked)
                islandState.selectTab("Calendar");
        }
        function openTray() {
            if (!lockScreen.locked)
                islandState.selectTab("Tray");
        }
        function openRunner() {
            if (!lockScreen.locked)
                islandState.openRunner();
        }
        function toggleRunner() {
            if (!lockScreen.locked)
                islandState.toggleRunner();
        }
        function toggleCommandPalette() {
            if (!lockScreen.locked)
                islandState.toggleRunner("> ");
        }
        function closeRunner() {
            islandState.closeRunner();
        }
        function openClipboard() {
            islandState.openHub();
            islandState.hubTab = "Clipboard";
        }
        function openWallpapers() {
            if (lockScreen.locked)
                return;
            islandState.collapse();
            wallpaperLoader.active = true;
            if (wallpaperLoader.item)
                wallpaperLoader.item.shown = true;
        }
        function closeWallpapers() {
            if (wallpaperLoader.item)
                wallpaperLoader.item.shown = false;
        }
        function toggleWallpapers() {
            if (wallpaperLoader.item && wallpaperLoader.item.shown)
                closeWallpapers();
            else
                openWallpapers();
        }
        function openFlyout(kind: string) {
            islandState.openFlyout(kind);
        }
        function openWifi() {
            islandState.openFlyout("wifi");
        }
        function openBluetooth() {
            islandState.openFlyout("bluetooth");
        }
        function openAudio() {
            islandState.openFlyout("audio");
        }
        function openBattery() {
            islandState.openFlyout("battery");
        }
        function openDisplay() {
            islandState.openFlyout("display");
        }
        function openSession() {
            islandState.openFlyout("session");
        }
        function openSettings() {
            islandState.openFlyout("settings");
        }

        // ------------------------------------------------------------ media
        function openMedia() {
            islandState.openMedia();
        }
        function closeMedia() {
            islandState.closeMedia();
        }
        function mediaPeek() {
            if (Services.Media.hasPlayer)
                islandState.peekMedia(4200);
        }
        function mediaPlayPause() {
            Services.Media.playPause();
            if (Services.Media.hasPlayer)
                islandState.peekMedia(2400);
        }
        function mediaNext() {
            Services.Media.next();
            if (Services.Media.hasPlayer)
                islandState.peekMedia(2400);
        }
        function mediaPrevious() {
            Services.Media.previous();
            if (Services.Media.hasPlayer)
                islandState.peekMedia(2400);
        }

        // ----------------------------------------------------- notifications
        function notificationHistory(): string {
            return JSON.stringify(Services.Notifications.history.map(n => ({
                        key: n.key,
                        appName: n.appName
                    })));
        }
        function removeNotification(key: int) {
            Services.Notifications.removeHistory(key);
        }
        function toggleDnd() {
            Services.Notifications.dnd = !Services.Notifications.dnd;
        }
        function dismissNotifications() {
            Services.Notifications.dismissAll();
        }

        // ------------------------------------------------------------ osd
        function showVolume() {
            Services.System.refreshVolume();
            islandState.showOsd("volume");
        }
        function showMic() {
            islandState.showOsd("mic");
        }
        function showBrightness() {
            Services.System.refreshBrightness();
            islandState.showOsd("brightness");
        }
        function showBattery() {
            islandState.showOsd("battery");
        }
        function showWorkspace() {
            islandState.showOsd("workspace");
        }
        function showNightLight() {
            islandState.showOsd("nightlight");
        }
        function setNightLightTemp(k: int) {
            Services.System.setNightLightTemp(k);
            islandState.showOsd("nightlight");
        }
        function nightLightWarmer() {
            Services.System.stepNightLightTemp(-100);
            islandState.showOsd("nightlight");
        }
        function nightLightCooler() {
            Services.System.stepNightLightTemp(100);
            islandState.showOsd("nightlight");
        }
        function showOsd(kind: string, title: string, text: string) {
            islandState.showOsd(kind, {
                title: title,
                text: text
            });
        }

        // ---------------------------------------------------------- actions
        function volumeUp() {
            Services.System.setVolume(Services.System.volume + 0.05);
            islandState.showOsd("volume");
        }
        function volumeDown() {
            Services.System.setVolume(Services.System.volume - 0.05);
            islandState.showOsd("volume");
        }
        function toggleMute() {
            Services.System.toggleMute();
            islandState.showOsd("volume");
        }
        function toggleMic() {
            Services.System.toggleMicMute();
            islandState.showOsd("mic");
        }
        function brightnessUp() {
            Services.System.stepBrightness(0.05);
            islandState.showOsd("brightness");
        }
        function brightnessDown() {
            Services.System.stepBrightness(-0.05);
            islandState.showOsd("brightness");
        }
        function toggleNightLight() {
            Services.System.toggleNightLight();
            islandState.showOsd("nightlight");
        }

        // ------------------------------------------------------------- lock
        function lock() {
            if (!lockScreen.locked)
                lockScreen.lock();
        }
        function unlock() {
            if (lockScreen.locked)
                lockScreen.unlock();
        }

        // ---------------------------------------------------------- modules
        function enableModule(id: string) {
            Modules.setEnabled(id, true);
        }
        function disableModule(id: string) {
            Modules.setEnabled(id, false);
        }
        function toggleModule(id: string) {
            Modules.toggle(id);
        }
        function moveModule(id: string, delta: int) {
            Modules.move(id, delta);
        }

        function toggleStyle() {
            settings.style = (settings.style === "notch") ? "pill" : "notch";
        }
        function setStyle(s: string) {
            if (s === "pill" || s === "notch")
                settings.style = s;
        }

        function openDesktopMenu() {
            desktopMenu.menuOpen = true;
        }
        function closeDesktopMenu() {
            desktopMenu.menuOpen = false;
        }

        function toggleHome() {
            homeWidgets.enabled = !homeWidgets.enabled;
        }
        function showHome() {
            homeWidgets.enabled = true;
        }
        function hideHome() {
            homeWidgets.enabled = false;
        }

        function setTheme(mode: string) {
            Quickshell.execDetached(["wp", "theme", mode]);
            islandState.showOsd("theme");
        }
        function toggleTheme() {
            setTheme(Theme.dark ? "light" : "dark");
        }

        function status(): string {
            return JSON.stringify({
                style: settings.style,
                hidden: islandState.hidden,
                locked: lockScreen.locked,
                mode: islandState.mode,
                hubTab: islandState.hubTab,
                runnerFocused: notch.runnerFocused,
                surfaceOpacity: Theme.surfaceOpacity,
                hubWidth: notch.hubW,
                surfaceWidth: notch.surfaceW,
                surfaceHeight: notch.surfaceH,
                surfaceCenter: notch.x + notch.surfaceX + notch.surfaceW / 2,
                screenCenter: win.width / 2,
                surfaceMoving: notch.surfaceMoving,
                hubMin: Math.round(notch.minHubW),
                flyout: islandState.flyoutKind,
                hubIndex: islandState.hubIndex,
                hubKinds: islandState.hubKinds,
                interactive: islandState.interactive,
                desktopMenu: desktopMenu.menuOpen,
                home: homeWidgets.enabled,
                theme: Theme.dark ? "dark" : "light",
                media: Services.Media.hasPlayer,
                playbackActive: Services.Idle.playbackActive,
                idleSuspendArmed: Services.Idle.suspendArmed,
                mediaMode: islandState.mode === "media",
                use12HourClock: Theme.use12HourClock,
                textScale: Theme.textScale,
                reduceMotion: Motion.reduceMotion,
                keepAwake: Services.KeepAwake.active,
                keepAwakeRemaining: Services.KeepAwake.remainingSeconds,
                microphoneActive: Services.Privacy.microphoneActive,
                cameraActive: Services.Privacy.cameraActive,
                screenSharing: Services.Privacy.screenActive,
                trayItems: Services.Tray.count,
                trayAttention: Services.Tray.attentionCount,
                notifications: Services.Notifications.count,
                notificationHistory: Services.Notifications.historyCount,
                notificationPopups: Services.Notifications.popups.length,
                dnd: Services.Notifications.dnd,
                modules: Modules.enabledIds,
                moduleOrder: Modules.order,
                nightLight: Services.System.nightLight,
                nightLightTemp: Services.System.nightLightTemp,
                nightLightAlpha: Math.round(Services.System.nightLightAlpha * 1000) / 1000,
                polkitActive: polkitAgent.isActive,
                polkitRegistered: polkitAgent.isRegistered
            });
        }
    }
}
