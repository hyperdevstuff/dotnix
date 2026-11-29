pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.WindowManager
import Quickshell.Io

// Compositor seam. niri-backed via NDJSON event stream (niri msg --json event-stream).
// Adapted from amanhex/Ukishima Singletons/WmGeneric.qml (MIT) event-stream pattern.
// niri-only in practice; everything talks to this object.
Singleton {
    id: root

    readonly property bool available: true
    readonly property string compositor: Quickshell.env("NIRI_SOCKET") ? "niri" : "generic"

    // Live state from niri's event stream.
    property var workspacesData: []
    property var windowsData: []
    property bool overviewOpen: false

    // Restart the event stream if it exits.
    Timer {
        id: restartTimer
        interval: 1000
        repeat: false
        onTriggered: { eventProc.running = true; }
    }

    Process {
        id: eventProc
        running: root.compositor === "niri"
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: (line) => root.handleEventLine(line)
        }
        onExited: {
            restartTimer.start();
        }
    }

    function handleEventLine(line) {
        if (!line) return;
        const l = String(line).trim();
        if (l.length === 0) return;
        let ev;
        try { ev = JSON.parse(l); }
        catch (e) { console.warn("Compositor: malformed event:", e); return; }
        if (!ev || typeof ev !== "object") return;

        if (ev.WorkspacesChanged && ev.WorkspacesChanged.workspaces) {
            root.workspacesData = ev.WorkspacesChanged.workspaces;
        } else if (ev.WindowsChanged && ev.WindowsChanged.windows) {
            root.windowsData = ev.WindowsChanged.windows;
        } else if (ev.WorkspaceActivated) {
            root.applyWorkspaceActivated(ev.WorkspaceActivated);
        } else if (ev.OverviewOpenedOrClosed) {
            root.overviewOpen = !!ev.OverviewOpenedOrClosed.is_open;
        } else if (ev.WindowOpenedOrChanged && ev.WindowOpenedOrChanged.window) {
            root.upsertWindow(ev.WindowOpenedOrChanged.window);
        } else if (ev.WindowClosed && ev.WindowClosed.id !== undefined) {
            root.removeWindow(ev.WindowClosed.id);
        } else if (ev.WindowFocusChanged) {
            root.setFocusedWindow(ev.WindowFocusChanged.id);
        } else if (ev.WindowUrgencyChanged && ev.WindowUrgencyChanged.id !== undefined) {
            root.setWindowUrgent(ev.WindowUrgencyChanged.id, !!ev.WindowUrgencyChanged.urgent);
        } else if (ev.WorkspaceActiveWindowChanged) {
            root.applyWorkspaceActiveWindow(ev.WorkspaceActiveWindowChanged);
        } else if (ev.WorkspaceUrgencyChanged && ev.WorkspaceUrgencyChanged.id !== undefined) {
            root.setWorkspaceUrgent(ev.WorkspaceUrgencyChanged.id, !!ev.WorkspaceUrgencyChanged.urgent);
        }
        // KeyboardLayoutsChanged / ConfigLoaded / CastsChanged are acknowledged
        // but not consumed by this seam.
    }

    // niri only sends a full WorkspacesChanged snapshot at startup; afterwards
    // focus moves arrive as small WorkspaceActivated events.
    function applyWorkspaceActivated(event) {
        const id = event.id;
        const focused = !!event.focused;
        const target = root.workspaceById(id);
        const output = target ? String(target.output || "") : "";
        const list = [];
        const source = root.workspacesData || [];
        for (let i = 0; i < source.length; i++) {
            const w = source[i];
            if (!w) continue;
            const copy = Object.assign({}, w);
            if (w.id === id) {
                copy.is_active = true;
                copy.is_focused = focused;
            } else if (focused && output.length > 0 && String(w.output || "") === output) {
                copy.is_active = false;
                copy.is_focused = false;
            }
            list.push(copy);
        }
        root.workspacesData = list;
    }

    function workspaceById(id) {
        const list = root.workspacesData || [];
        for (let i = 0; i < list.length; i++)
            if (list[i] && list[i].id === id) return list[i];
        return null;
    }

    readonly property var windows: {
        const out = [];
        const ws = root.windowsData || [];
        for (let i = 0; i < ws.length; i++) {
            const w = ws[i];
            if (!w) continue;
            const wr = root.workspaceById(w.workspace_id);
            const output = wr ? String(wr.output || "") : "";
            const screens = output ? [output] : [];
            out.push({
                id: String(w.id),
                appId: String(w.app_id || ""),
                title: String(w.title || ""),
                pid: w.pid,
                workspaceId: w.workspace_id,
                workspace: { id: w.workspace_id, name: wr && wr.name ? String(wr.name) : (wr ? String(wr.idx) : ""), raw: wr },
                active: !!w.is_focused,
                activated: !!w.is_focused,
                minimized: false,
                fullscreen: false,
                isFloating: !!w.is_floating,
                isUrgent: !!w.is_urgent,
                layout: w.layout || null,
                screens: screens,
                raw: w
            });
        }
        return out;
    }

    function focusedScreen() {
        // Prefer the focused workspace's output.
        const list = root.workspacesData || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && w.is_focused) return String(w.output || "");
        }
        const t = ToplevelManager.activeToplevel;
        const own = t && t.screens && t.screens.length > 0 ? t.screens[0] : null;
        if (own && own.name) return String(own.name);
        const s = Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
        return s && s.name ? String(s.name) : "";
    }

    function screenFor(output) {
        for (let i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i] && Quickshell.screens[i].name === output)
                return Quickshell.screens[i];
        return null;
    }

    // Position 1 is niri's always-empty workspace above the first one
    // (layout.empty-workspace-above-first). notchD treats it as home.
    readonly property bool homeFocused: {
        const list = root.workspacesData || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && w.is_focused) return w.idx === 1;
        }
        return false;
    }

    function workspaceLabel(w) {
        if (!w) return "";
        if (w.name) return String(w.name);
        return (w.idx === 1) ? "home" : String(w.idx);
    }

    function workspacesFor(output) {
        const out = [];
        const list = root.workspacesData || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (!w || String(w.output) !== String(output)) continue;
            out.push({
                id: String(w.id),
                idx: w.idx,
                name: root.workspaceLabel(w),
                output: String(w.output || ""),
                isUrgent: !!w.is_urgent,
                isActive: !!w.is_active,
                isFocused: !!w.is_focused,
                activeWindowId: w.active_window_id,
                raw: { id: w.id, idx: w.idx, name: w.name, active: !!w.is_active, focused: !!w.is_focused }
            });
        }
        out.sort(function (a, b) {
            const ia = (a.idx != null) ? a.idx : 0;
            const ib = (b.idx != null) ? b.idx : 0;
            if (ia !== ib) return ia - ib;
            return String(a.name).localeCompare(String(b.name));
        });
        return out;
    }

    function activateWorkspace(ws) {
        if (!ws) return;
        const raw = ws.raw || {};
        let ref = null;
        if (raw.name) ref = String(raw.name);
        else if (raw.idx != null) ref = String(raw.idx);
        else if (ws.idx != null) ref = String(ws.idx);
        else ref = String(ws.name || "");
        if (root.compositor === "niri" && ref) {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", ref]);
            return;
        }
        if (ws.raw && ws.raw.canActivate) ws.raw.activate();
    }

    function activeWorkspaceName(output) {
        const list = root.workspacesFor(output);
        for (let i = 0; i < list.length; i++)
            if (list[i].raw && list[i].raw.active) return list[i].name;
        return "";
    }

    function focusedWorkspaceName() {
        const list = root.workspacesData || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && w.is_focused)
                return root.workspaceLabel(w);
        }
        const output = root.focusedScreen();
        return output ? root.activeWorkspaceName(output) : "";
    }

    function fullscreenOn(output) {
        // niri event stream does not expose fullscreen; fall back to active toplevel.
        const t = ToplevelManager.activeToplevel;
        return !!(t && t.fullscreen);
    }

    // ---------------------------------------------------------------
    // Incremental niri event-stream handling (window + workspace level).
    // niri emits small deltas after the initial full snapshots; these
    // helpers keep windowsData / workspacesData live.
    // ---------------------------------------------------------------

    function cloneList(a) {
        const out = [];
        const s = a || [];
        for (let i = 0; i < s.length; i++) {
            const w = s[i];
            if (w) out.push(w);
        }
        return out;
    }

    // niri WindowOpenedOrChanged {window}: upsert by id; when the incoming
    // window reports itself focused, clear is_focused on the others.
    function upsertWindow(w) {
        if (!w || w.id === undefined || w.id === null) return;
        const id = String(w.id);
        const list = cloneList(root.windowsData);
        const next = [];
        let found = false;
        for (let i = 0; i < list.length; i++) {
            const cur = list[i];
            if (String(cur.id) === id) {
                found = true;
                next.push(Object.assign({}, cur, w, { is_focused: !!w.is_focused }));
            } else {
                next.push(!!w.is_focused ? Object.assign({}, cur, { is_focused: false }) : cur);
            }
        }
        if (!found) next.push(Object.assign({}, w, { is_focused: !!w.is_focused }));
        root.windowsData = next;
    }

    // niri WindowClosed {id}: drop the window.
    function removeWindow(id) {
        if (id === undefined || id === null) return;
        const next = [];
        const list = root.windowsData || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && String(w.id) !== String(id)) next.push(w);
        }
        root.windowsData = next;
    }

    // niri WindowFocusChanged {id|null}: null clears focus everywhere.
    function setFocusedWindow(id) {
        const list = root.windowsData || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            const focused = id !== null && id !== undefined && !!w && String(w.id) === String(id);
            if (w) next.push(Object.assign({}, w, { is_focused: focused }));
            else next.push(w);
        }
        root.windowsData = next;
    }

    // niri WindowUrgencyChanged {id, urgent}.
    function setWindowUrgent(id, urgent) {
        const list = root.windowsData || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && id !== null && id !== undefined && String(w.id) === String(id)) {
                next.push(Object.assign({}, w, { is_urgent: !!urgent }));
            } else {
                next.push(w);
            }
        }
        root.windowsData = next;
    }

    // niri WorkspaceActiveWindowChanged {workspace_id, active_window_id}.
    function applyWorkspaceActiveWindow(ev) {
        if (!ev) return;
        const list = root.workspacesData || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && String(w.id) === String(ev.workspace_id)) {
                next.push(Object.assign({}, w, { active_window_id: ev.active_window_id }));
            } else {
                next.push(w);
            }
        }
        root.workspacesData = next;
    }

    // niri WorkspaceUrgencyChanged {id, urgent}.
    function setWorkspaceUrgent(id, urgent) {
        const list = root.workspacesData || [];
        const next = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w && id !== null && id !== undefined && String(w.id) === String(id)) {
                next.push(Object.assign({}, w, { is_urgent: !!urgent }));
            } else {
                next.push(w);
            }
        }
        root.workspacesData = next;
    }

    // -----------------------------------------------------------
    // niri window / overview actions (same execDetached seam as
    // activateWorkspace).
    // -----------------------------------------------------------

    function focusWindow(id) {
        if (root.compositor !== "niri") return false;
        if (id === undefined || id === null || id === "") return false;
        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
        return true;
    }

    function closeWindow(id) {
        if (root.compositor !== "niri") return false;
        if (id === undefined || id === null || id === "") return false;
        Quickshell.execDetached(["niri", "msg", "action", "close-window", "--id", String(id)]);
        return true;
    }

    function toggleOverview() {
        if (root.compositor !== "niri") return false;
        Quickshell.execDetached(["niri", "msg", "action", "toggle-overview"]);
        return true;
    }

    // Windows currently on one workspace, as the overview grid expects:
    // items from Compositor.windows carry String(workspaceId).
    function windowsForWorkspace(wsId) {
        const sid = String(wsId === undefined || wsId === null ? "" : wsId);
        const list = root.windows || [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (!w) continue;
            if (String(w.workspaceId) === sid) out.push(w);
        }
        return out;
    }

    // App icon path via the desktop entry, "" when nothing resolves.
    function appIconFor(appId) {
        const id = String(appId === undefined || appId === null ? "" : appId);
        if (id.length === 0) return "";
        let entry = null;
        try {
            entry = DesktopEntries.heuristicLookup(id) || DesktopEntries.byId(id) || null;
        } catch (e) {
            entry = null;
        }
        if (entry) {
            const icon = entry.icon;
            if (icon) {
                const p = Quickshell.iconPath(String(icon), true);
                if (p && p.length > 0) return p;
            }
        }
        const fallback = Quickshell.iconPath(id, true);
        return fallback && fallback.length > 0 ? fallback : "";
    }
}
