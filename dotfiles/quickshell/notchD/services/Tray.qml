pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// Keep the status-notifier host alive even while the island is compact.
//
// One coherent source of truth for tray items. `items` is the full SNI set in
// stable id order so chips never jump as items register/unregister.
// Filter: "Active" means any status except Status.Passive (Active or
// NeedsAttention); Passive items are "Hidden in tray" and surfaced separately.
Singleton {
    id: root

    readonly property var items: {
        const list = SystemTray.items.values.slice();
        list.sort((a, b) => String(a?.id ?? "").localeCompare(String(b?.id ?? "")));
        return list;
    }
    readonly property var activeItems: items.filter(item => item && item.status !== Status.Passive)
    readonly property var passiveItems: items.filter(item => item && item.status === Status.Passive)
    readonly property int activeCount: activeItems.length
    readonly property int count: items.length
    readonly property bool needsAttention: items.some(item => item && item.status === Status.NeedsAttention)
    readonly property int attentionCount: items.filter(item => item && item.status === Status.NeedsAttention).length
}
