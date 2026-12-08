// awww owns the wallpaper and its transitions. During overview, render a
// blurred copy above awww in niri's backdrop, behind the workspace stack.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "services" as Services

Scope {
    id: root

    readonly property bool active: Services.Compositor.overviewOpen
    property var pathsByOutput: ({})
    property bool wallpaperConfirmed: false

    Component.onCompleted: wallpaperQuery.running = true

    Connections {
        target: Services.Compositor
        function onOverviewOpenChanged() {
            if (root.active) {
                // Refresh paths in case awww was changed outside wp.
                wallpaperQuery.running = true;
            }
        }
    }

    Connections {
        target: Theme
        function onPalettesChanged() {
            wallpaperQuery.running = true;
        }
    }

    Process {
        id: wallpaperQuery
        command: ["timeout", "-k", "0.2", "1", "awww", "query", "--json"]
        stdout: StdioCollector {
            id: queryOutput
        }
        onExited: code => {
            if (code !== 0)
                return;
            const paths = {};
            try {
                for (const outputs of Object.values(JSON.parse(queryOutput.text))) {
                    for (const output of outputs) {
                        if (output.displaying?.image)
                            paths[output.name] = output.displaying.image;
                    }
                }
            } catch (error) {
                console.warn("Could not read overview wallpapers:", error);
                return;
            }
            root.pathsByOutput = paths;
            root.wallpaperConfirmed = true;
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: win.wallpaperReady && (win.showBlur || win.amount > 0.001)
            color: "transparent"
            focusable: false
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "notchd-wallpaper"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            property bool wallpaperReady: false
            readonly property bool showBlur: root.active && root.wallpaperConfirmed && win.wallpaperReady
            property real amount: win.showBlur ? 0.85 : 0
            Behavior on amount {
                NumberAnimation {
                    duration: Motion.reduceMotion ? 0 : Motion.backdrop
                    easing.type: Easing.OutCubic
                }
            }

            Image {
                id: wallpaper
                anchors.fill: parent
                visible: false
                asynchronous: true
                retainWhileLoading: true
                cache: false
                // Decode while the layer is unmapped so overview can fade in
                // without waiting on a cold image load.
                source: Services.WallpaperCatalog.fileUrl(root.pathsByOutput[win.screen?.name])
                sourceSize: Qt.size(win.screen?.width ?? 0, win.screen?.height ?? 0)
                fillMode: Image.PreserveAspectCrop
                onStatusChanged: win.wallpaperReady = status === Image.Ready || (status === Image.Loading && win.visible)
            }

            MultiEffect {
                anchors.fill: parent
                source: wallpaper
                blurEnabled: true
                blurMax: 64
                blur: win.amount
                opacity: Math.min(1, win.amount / 0.16)
                autoPaddingEnabled: false
            }
        }
    }
}
