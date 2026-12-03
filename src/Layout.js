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
