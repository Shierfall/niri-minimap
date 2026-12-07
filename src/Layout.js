.pragma library

// Shared helpers for turning niri windows into columns and keeping a ListModel
// in sync (so delegates animate instead of being recreated).

// windows: niri Window objects on one workspace
// returns { columns: [[window, ...], ...] (left→right, each top→bottom), floating: n }
function columns(windows) {
    const tiled = windows.filter(w => !w.is_floating && w.layout && w.layout.pos_in_scrolling_layout);
    const byCol = {};
    for (const w of tiled) {
        const c = w.layout.pos_in_scrolling_layout[0];
        (byCol[c] = byCol[c] || []).push(w);
    }
    const cols = Object.keys(byCol)
        .map(Number)
        .sort((a, b) => a - b)
        .map(c => byCol[c].sort((a, b) => a.layout.pos_in_scrolling_layout[1] - b.layout.pos_in_scrolling_layout[1]));
    return { columns: cols, floating: windows.length - tiled.length };
}

// next: { wid: {wid, ...roles} }. Removes, updates and appends rows in place.
function syncModel(model, next) {
    next = Object.assign({}, next);
    for (let i = model.count - 1; i >= 0; i--)
        if (!next[model.get(i).wid])
            model.remove(i);
    for (let i = 0; i < model.count; i++) {
        const id = model.get(i).wid;
        const n = next[id];
        for (const k in n)
            if (model.get(i)[k] !== n[k])
                model.setProperty(i, k, n[k]);
        delete next[id];
    }
    for (const id in next)
        model.append(next[id]);
}

// "Page — Mozilla Firefox" → "Page" when the part after the last separator names
// the app. The icon next to the title already says which app it is.
const TITLE_SEPARATORS = [" — ", " – ", " - ", " | "];
const GENERIC_ID_PARTS = { org: 1, com: 1, net: 1, io: 1, app: 1, desktop: 1, gnome: 1, kde: 1, github: 1 };
function shortTitle(title, appId) {
    if (!title)
        return "";
    const parts = (appId || "").toLowerCase().split(/[.\-_ ]+/)
        .filter(t => t.length >= 3 && !GENERIC_ID_PARTS[t]);
    if (!parts.length)
        return title;
    for (const sep of TITLE_SEPARATORS) {
        const i = title.lastIndexOf(sep);
        if (i <= 0)
            continue;
        const tail = title.slice(i + sep.length).toLowerCase();
        if (parts.some(t => tail.includes(t)))
            return title.slice(0, i);
    }
    return title;
}
