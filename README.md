# niri-minimap

A minimap for [niri](https://github.com/YaLTeR/niri). It sits in the bottom-right corner of your screen and shows the columns on your current workspace, drawn to scale.

![The full view following focus across columns, morphing into the compact pill as windows open and close, then dimming and fading out when idle](assets/demo.gif)

I wrote it because once a workspace gets past five or six columns I lose track of where I am, and scrolling back and forth to find a window gets old fast. With this I can see the whole strip at a glance.

It's a [Quickshell](https://quickshell.org) config written in QML.

## Two views

The toggle key cycles through full, compact and off.

The full view is a 400×210 panel. Every window gets a tile with its icon and title, and the focused one has a ring around it, like niri's focus ring. Under the map, one line shows the focused window's title, which column you're on, and a dot for each workspace (click one to switch). When the workspace is wider than the panel, the tiles shrink so more columns fit, and past that the strip scrolls to keep the focused column in the middle.

The compact view is a slim pill that fits every column at once, however many you have open. Each block shows its app icon. The focused one is filled with the accent colour and underlined, and a counter like `3/12` tells you which column you're on. Hover a block to see its window title. When you switch windows with the keyboard, the new title pops up above the pill for a second and a half.

Switching between the two morphs one glass card into the other while the contents crossfade.

## What else it does

- It listens to `niri msg --json event-stream`, so it updates instantly and never polls.
- Windows stacked in one column show up stacked.
- Urgent windows turn red.
- Clicking a tile or block focuses that window. Clicking a workspace pill switches workspace.
- The full view counts floating windows, since they aren't part of the strip.
- Titles drop the app name at the end ("… — Mozilla Firefox"). The icon already tells you that.
- It hides while niri's overview is open.
- After 5 seconds of nothing happening it dims to 50%, and after 7 it fades out. Changing focus, workspaces or windows brings it back, and so does hovering it or pressing the toggle key. Title changes don't count. Otherwise a terminal with a spinner in its title would keep it awake forever.
- If you run DankMaterialShell, it uses your DMS colours and font and follows them live, including light/dark switches. Without DMS it uses Catppuccin Mocha and your system font.

## Requirements

- A niri version that reports window layout over IPC (the `layout` field in `niri msg --json windows`). I use niri 26.04. Blur needs a niri build with `ext-background-effect` support, and 26.04 has it.
- Quickshell (`qs`). Tested with 0.3.2.
- DankMaterialShell is optional.

## Install

```sh
git clone https://github.com/<you>/niri-minimap
cd niri-minimap
./install.sh
```

`install.sh` copies `src/` into `~/.config/quickshell/niri-minimap` and prints the niri snippet below. Run it again after pulling to update. It keeps every setting you changed in `Config.js`, adds new options with their defaults, and saves your previous file as `Config.js.old`.

If you're working on the code, `./install.sh --link` symlinks `src/` instead, so your edits apply straight away.

### niri config

```kdl
spawn-at-startup "qs" "-c" "niri-minimap" "-d"

binds {
    Mod+Shift+M hotkey-overlay-title="Toggle minimap" { spawn "qs" "-c" "niri-minimap" "ipc" "call" "minimap" "toggle"; }
}

// blur the windows behind the panel, not just the wallpaper
// (the panel requests blur itself and drops it while dimmed)
layer-rule {
    match namespace="^niri-minimap$"
    background-effect { xray false; }
}
```

You need the layer rule for the blur to look right. Without `xray false`, niri blurs only the wallpaper behind the panel and ignores your windows. The panel requests blur itself, so it can turn it off while dimmed and let you see through.

## IPC

```sh
qs -c niri-minimap ipc call minimap toggle            # cycle through Config.modes
qs -c niri-minimap ipc call minimap full
qs -c niri-minimap ipc call minimap compact
qs -c niri-minimap ipc call minimap close
qs -c niri-minimap ipc call minimap open              # back to the last visible mode
qs -c niri-minimap ipc call minimap setMode compact   # full | compact | off
qs -c niri-minimap ipc call minimap getMode
qs -c niri-minimap ipc call minimap isVisible
```

## Configuration

All settings live in `~/.config/quickshell/niri-minimap/Config.js`. Quickshell doesn't reload that file when you save it, so restart the panel afterwards:

```sh
qs -c niri-minimap kill; qs -c niri-minimap -d
```

### Colours

| Option              | Default          | What it does |
|---------------------|------------------|--------------|
| `theme`             | `"auto"`         | `"auto"` follows DankMaterialShell's live colours, light and dark included, and falls back to the built-in palette if DMS isn't installed. `"static"` always uses the built-in palette. |
| `dmsColorsPath`     | `""`             | Location of DMS's colour file. Empty means `$XDG_CACHE_HOME/dms/dms-colors.json`. |
| `accent`            | `"#cba6f7"`      | Accent colour for `"static"`, and for `"auto"` when DMS isn't there. |
| `accentOverride`    | `""`             | Forces an accent whatever the theme says. Empty means use the theme's accent. |
| `palette`           | Catppuccin Mocha | The built-in colours. |
| `backgroundOpacity` | `0.82`           | How opaque the glass card is. |
| `blur`              | `true`           | Blur whatever is behind the panel. |

`accentOverride` is for when your niri focus ring isn't the colour DMS thinks it is. I use DMS's Catppuccin theme with a muted `#907ea3` ring, so I set `accentOverride = "#907ea3"` and the minimap matches my window borders.

### Modes

| Option                | Default                      | What it does |
|-----------------------|------------------------------|--------------|
| `modes`               | `["full", "compact", "off"]` | What the toggle key cycles through, in order. Drop one to skip it. |
| `startMode`           | `"off"`                      | Mode on launch. |
| `compactHeight`       | `40`                         | Height of the pill. |
| `compactMaxWidth`     | `360`                        | Widest the pill gets. Blocks shrink to fit. |
| `compactScale`        | `0.05`                       | Block width per pixel of window width, before shrinking. |
| `compactMinTile`      | `5`                          | When blocks would get narrower than this, they all switch to equal widths. |
| `compactIcons`        | `true`                       | Show app icons in blocks that are big enough. |
| `compactLabelOnHover` | `true`                       | Show the window title above the pill on hover. |
| `compactLabelOnFocus` | `true`                       | Show the title briefly when focus changes. |
| `compactLabelMs`      | `1500`                       | How long that focus label stays up. |

### Auto-dim

| Option        | Default | What it does |
|---------------|---------|--------------|
| `autoDim`     | `true`  | Set to `false` to keep the panel fully visible. |
| `dimAfterMs`  | `5000`  | Idle time before dimming. |
| `dimOpacity`  | `0.5`   | Opacity while dimmed. |
| `hideAfterMs` | `7000`  | Idle time before it fades out completely. `0` means it only dims. |
| `dimFadeMs`   | `700`   | Length of the dim and fade-out animations. |

Once the panel has faded out completely, the toggle key brings it back instead of switching mode. While it's only dimmed, the key switches mode as usual.

### Everything else

Size and position: `width`, `height`, `marginRight`, `marginBottom`, `radius`.
Animation speed: `animMs` for tiles and colours, `morphMs` for the full/compact morph and for opening and closing.
Font: `fontFamily`. Leave it empty to use DMS's font (or the system font without DMS).
Behaviour: `hideInOverview`, `clickToFocus`.

## Limitations

- niri doesn't expose its scroll position over IPC, so the full view can't mark exactly which part of the strip is on screen. It centres on the focused column instead.
- Tiles show icons, not live thumbnails. Quickshell's `ScreencopyView` can't capture individual windows on niri yet.
- I mostly run it in dark mode. Light mode follows DMS and looked fine when I checked it, but it hasn't had much use.

## License

MIT
