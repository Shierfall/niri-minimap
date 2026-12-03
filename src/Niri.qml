import QtQuick
import Quickshell
import Quickshell.Io

// Mirrors niri's state by listening to `niri msg --json event-stream`.
// State objects are always replaced (never mutated in place) so QML bindings update.
Scope {
    id: root

    property var windows: ({})      // id -> niri Window object
    property var workspaces: []     // niri Workspace objects
    property bool overviewOpen: false
    property int revision: 0        // bumps on every relevant change

    // Emitted for "meaningful" changes (focus, workspaces, windows opening,
    // closing, moving, resizing, urgency). Not emitted for title-only updates.
    signal activity()

    readonly property var focusedWorkspace: workspaces.find(w => w.is_focused) ?? null
    readonly property string focusedOutput: focusedWorkspace?.output ?? ""
    readonly property var focusedWindow: {
        for (const k in windows)
            if (windows[k].is_focused)
                return windows[k];
        return null;
    }

    function windowsOn(workspaceId) {
        const out = [];
        for (const k in windows)
            if (windows[k].workspace_id === workspaceId)
                out.push(windows[k]);
        return out;
    }

    function outputWorkspaces(output) {
        return workspaces.filter(w => w.output === output).sort((a, b) => a.idx - b.idx);
    }

    function focusWindow(id) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
    }

    function focusWorkspace(idx) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(idx)]);
    }

    function copyWindows() {
        const m = {};
        for (const k in windows)
            m[k] = Object.assign({}, windows[k]);
        return m;
    }

    function handle(ev) {
        const type = Object.keys(ev)[0];
        const d = ev[type];
        let meaningful = true;

        switch (type) {
        case "WorkspacesChanged":
            workspaces = d.workspaces;
            break;
        case "WorkspaceActivated": {
            const target = workspaces.find(w => w.id === d.id);
            if (!target)
                return;
            workspaces = workspaces.map(w => {
                const n = Object.assign({}, w);
                if (n.output === target.output)
                    n.is_active = n.id === d.id;
                if (d.focused)
                    n.is_focused = n.id === d.id;
                return n;
            });
            break;
        }
        case "WorkspaceActiveWindowChanged":
            workspaces = workspaces.map(w => w.id === d.workspace_id ? Object.assign({}, w, { active_window_id: d.active_window_id }) : w);
            break;
        case "WorkspaceUrgencyChanged":
            workspaces = workspaces.map(w => w.id === d.id ? Object.assign({}, w, { is_urgent: d.urgent }) : w);
            break;
        case "WindowsChanged": {
            const m = {};
            for (const w of d.windows)
                m[w.id] = w;
            windows = m;
            break;
        }
        case "WindowOpenedOrChanged": {
            const old = windows[d.window.id];
            meaningful = !old
                || old.workspace_id !== d.window.workspace_id
                || old.is_floating !== d.window.is_floating
                || old.is_focused !== d.window.is_focused
                || old.is_urgent !== d.window.is_urgent;
            const m = copyWindows();
            if (d.window.is_focused)
                for (const k in m)
                    m[k].is_focused = false;
            m[d.window.id] = d.window;
            windows = m;
            break;
        }
        case "WindowClosed": {
            const m = copyWindows();
            delete m[d.id];
            windows = m;
            break;
        }
        case "WindowFocusChanged": {
            const m = copyWindows();
            for (const k in m)
                m[k].is_focused = m[k].id === d.id;
            windows = m;
            break;
        }
        case "WindowUrgencyChanged": {
            if (!windows[d.id])
                return;
            const m = copyWindows();
            m[d.id].is_urgent = d.urgent;
            windows = m;
            break;
        }
        case "WindowLayoutsChanged": {
            const m = copyWindows();
            for (const [id, layout] of d.changes)
                if (m[id])
                    m[id].layout = layout;
            windows = m;
            break;
        }
        case "OverviewOpenedOrClosed":
            overviewOpen = d.is_open;
            return;
        default:
            return;
        }
        revision++;
        if (meaningful)
            activity();
    }

    Process {
        id: stream
        running: true
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                if (!line)
                    return;
                try {
                    root.handle(JSON.parse(line));
                } catch (e) {
                    console.warn("niri-minimap: bad event:", e);
                }
            }
        }
        onExited: (code, status) => {
            console.warn("niri-minimap: event-stream exited (" + code + "), reconnecting…");
            reconnect.start();
        }
    }

    Timer {
        id: reconnect
        interval: 1500
        onTriggered: stream.running = true
    }
}
