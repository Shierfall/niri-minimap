.pragma library

// ─── niri-minimap configuration ──────────────────────────────────────────────
// Edit these values, then restart: `qs -c niri-minimap kill; qs -c niri-minimap -d`

// Built-in palette (Catppuccin Mocha), used when not following DMS
var palette = {
    crust:    "#11111b",
    mantle:   "#181825",
    base:     "#1e1e2e",
    surface0: "#313244",
    surface1: "#45475a",
    surface2: "#585b70",
    overlay0: "#6c7086",
    overlay1: "#7f849c",
    overlay2: "#9399b2",
    subtext0: "#a6adc8",
    subtext1: "#bac2de",
    text:     "#cdd6f4",
    lavender: "#b4befe",
    blue:     "#89b4fa",
    sapphire: "#74c7ec",
    sky:      "#89dceb",
    teal:     "#94e2d5",
    green:    "#a6e3a1",
    yellow:   "#f9e2af",
    peach:    "#fab387",
    maroon:   "#eba0ac",
    red:      "#f38ba8",
    mauve:    "#cba6f7",
    pink:     "#f5c2e7",
    flamingo: "#f2cdcd",
    rosewater:"#f5e0dc"
};

// Colour source:
//   "auto"   = follow DankMaterialShell's live theme (incl. light/dark) when it's
//              installed, otherwise use the palette below
//   "static" = always use the palette and accent below
var theme = "auto";
var dmsColorsPath = "";       // "" = $XDG_CACHE_HOME/dms/dms-colors.json

// Highlight colour for the focused window / active workspace (used by "static",
// and by "auto" when DMS isn't available).
var accent = "#cba6f7";

// Force an accent regardless of theme, e.g. to match your niri focus ring
// while still following DMS for everything else. "" = use the theme's accent.
var accentOverride = "";

// Panel geometry (logical pixels)
var width = 400;
var height = 210;
var marginRight = 18;
var marginBottom = 18;
var radius = 18;
var padding = 14;
var tileGap = 4;

// Compact mode: a slim pill that fits every column at once
var compactHeight = 40;
var compactMaxWidth = 360;    // the pill never grows wider than this
var compactScale = 0.05;      // px per logical px of window width (before shrink-to-fit)
var compactMinTile = 5;       // narrowest a column block gets before switching to equal widths
var compactGap = 3;
var compactIcons = true;          // app icons inside blocks (when they fit)
var compactLabelOnHover = true;   // show window title above the pill on hover
var compactLabelOnFocus = true;   // briefly show the title when focus changes
var compactLabelMs = 1500;        // how long the focus label stays
var compactLabelMaxWidth = 320;
var compactLabelSpace = 32;       // room reserved above the pill for the label

// Panel background opacity (0..1). Below 1 lets niri blur show through
// (see the layer-rule in README).
var backgroundOpacity = 0.82;

// Blur what's behind the panel (needs a compositor with ext-background-effect,
// e.g. niri 26.04+). Automatically switched off while the panel is dimmed.
var blur = true;

// Behaviour
// Modes the toggle key cycles through, in order. Remove one to skip it,
// e.g. ["compact", "off"]. Valid: "full", "compact", "off".
var modes = ["full", "compact", "off"];
var startMode = "off";        // mode on launch
var hideInOverview = true;    // hide while niri's overview is open
var clickToFocus = true;      // click a tile to focus that window

// Auto-dim: fade the panel out when nothing is happening.
// "Activity" = focus / workspace / window open, close, move or resize, or the
// mouse hovering the panel. Title-only changes don't count.
// Once fully faded the panel unmaps; any activity or the toggle key brings it back.
var autoDim = true;           // false = always stay fully visible
var dimAfterMs = 5000;        // go to dimOpacity after this long
var dimOpacity = 0.5;
var hideAfterMs = 7000;       // fade to 0% after this long (0 = never fully hide)
var dimFadeMs = 700;          // duration of the dim / hide fades

// Animation
var animMs = 260;
var morphMs = 420;            // full <-> compact morph and open / close

// Font. "" = DankMaterialShell's font when theme is "auto" (so the minimap
// matches your bar), otherwise the system default.
var fontFamily = "";

// ─── helpers ─────────────────────────────────────────────────────────────────

// "#rrggbb" + 0..1 → "#aarrggbb"
function alpha(hex, a) {
    var v = Math.round(Math.max(0, Math.min(1, a)) * 255).toString(16);
    if (v.length < 2) v = "0" + v;
    return "#" + v + hex.replace("#", "").slice(-6);
}

// Stable colour per app for letter avatars
var avatarColors = [palette.mauve, palette.blue, palette.teal, palette.green,
                    palette.peach, palette.pink, palette.sapphire, palette.yellow,
                    palette.lavender, palette.maroon];

function colorFor(key) {
    var h = 0;
    for (var i = 0; i < key.length; i++) h = (h * 31 + key.charCodeAt(i)) >>> 0;
    return avatarColors[h % avatarColors.length];
}
