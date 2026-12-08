import QtQuick
import ".."

// Tray icon with a normalized source and a fallback chain.
// (a) real icon image when it loads; (b) centered single uppercase letter tile
// when the image isn't Ready and the item has a usable label
// (tooltipTitle || title || id); (c) `grid_view` Symbol otherwise.
// No font is ever rendered smaller than 11px (notchD Theme rule).
Item {
    id: root

    property var item: null
    property int iconSize: 18
    property color fallbackTint: Theme.muted

    implicitWidth: root.iconSize
    implicitHeight: root.iconSize

    // Normalize tray icon sources. SNI icons may be theme names, file paths,
    // absolute paths, or "name?path=/dir" payloads. Normalize to a URL Image can load.
    function normalize(icon) {
        if (icon === undefined || icon === null)
            return "";
        const value = String(icon).trim();
        if (value === "")
            return "";
        if (value.includes("?path=")) {
            const parts = value.split("?path=");
            const name = parts[0].substring(parts[0].lastIndexOf("/") + 1);
            const dir = parts[1];
            if (dir)
                return "file://" + dir + "/" + name;
        }
        if (value.startsWith("/"))
            return "file://" + value;
        return value;
    }

    readonly property string source: root.normalize(root.item ? root.item.icon : "")

    // Usable label for the letter tile: tooltipTitle || title || id, trimmed.
    readonly property string label: {
        if (!root.item)
            return "";
        const candidates = [root.item.tooltipTitle, root.item.title, root.item.id];
        for (let i = 0; i < candidates.length; ++i) {
            const value = candidates[i];
            if (value === undefined || value === null)
                continue;
            const text = String(value).trim();
            if (text.length > 0)
                return text;
        }
        return "";
    }
    readonly property bool hasUsableLabel: root.label.length > 0
    readonly property string letter: root.hasUsableLabel ? root.label.charAt(0).toUpperCase() : ""
    readonly property int letterPixelSize: Math.max(11, Math.round(root.iconSize * 0.65))

    Image {
        id: appIcon
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        source: root.source
        sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
        visible: status === Image.Ready
    }

    // Fallback (a): clean centered single uppercase letter tile.
    Rectangle {
        id: letterTile
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        radius: Math.max(4, Math.round(root.iconSize * 0.25))
        color: Theme.surface
        border.color: Theme.hairline
        border.width: 1
        visible: appIcon.status !== Image.Ready && root.hasUsableLabel

        Text {
            anchors.fill: parent
            anchors.margins: 1
            text: root.letter
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: root.letterPixelSize
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }

    // Fallback (b): generic symbol when no image and no usable label.
    Symbol {
        anchors.centerIn: parent
        name: "grid_view"
        size: root.iconSize
        tint: root.fallbackTint
        visible: appIcon.status !== Image.Ready && !root.hasUsableLabel
    }
}
