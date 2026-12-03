#!/usr/bin/env bash
# Records assets/demo.gif for the README.
#
# It switches to an empty workspace, opens a few harmless windows (the project's
# own files in kitty/alacritty + a calculator), drives niri and the minimap through a
# short scripted tour while wf-recorder captures the screen, converts the clip to
# a GIF, then closes the windows and puts you back where you were.
#
# Don't touch the keyboard or mouse while it runs (~25 s). With DankMaterialShell,
# Do Not Disturb is switched on for the recording and restored afterwards.
#
# Needs: niri, qs (with niri-minimap running), wf-recorder, ffmpeg, kitty, alacritty, python3
# Optional: gnome-calculator (only used if it isn't already open)
#
# Options (env vars):
#   OUTPUT=eDP-1      output to record (default: focused output)
#   REGION=corner     "corner" = bottom-right area around the minimap (default),
#                     "full" = whole output minus CROP_TOP
#   CORNER_W=720 CORNER_H=440   size of the corner region (logical px)
#   CROP_TOP=46       logical px to cut off the top in "full" mode (your bar)
#   GIF_WIDTH=720     width of the resulting GIF
#   KEEP_MP4=path     also keep the raw recording (to re-encode without re-recording)
#   GIF_FPS=15
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out_gif="$here/assets/demo.gif"
tmp="$(mktemp -d)"
CROP_TOP="${CROP_TOP:-46}"
GIF_WIDTH="${GIF_WIDTH:-720}"
REGION="${REGION:-corner}"
CORNER_W="${CORNER_W:-720}"
CORNER_H="${CORNER_H:-440}"
GIF_FPS="${GIF_FPS:-15}"

for dep in niri qs wf-recorder ffmpeg kitty alacritty python3; do
    command -v "$dep" >/dev/null || { echo "error: '$dep' not found" >&2; exit 1; }
done
qs -c niri-minimap ipc call minimap getMode >/dev/null 2>&1 \
    || { echo "error: niri-minimap isn't running (qs -c niri-minimap -d)" >&2; exit 1; }

json() { python3 -c "import json,sys; d=json.load(sys.stdin); $1"; }
mm()   { qs -c niri-minimap ipc call minimap "$@" >/dev/null; }
act()  { niri msg action "$@" >/dev/null; }

# ── remember where we were ────────────────────────────────────────────────────
orig_ws_idx="$(niri msg --json workspaces | json 'print(next(w["idx"] for w in d if w["is_focused"]))')"
orig_mode="$(qs -c niri-minimap ipc call minimap getMode)"
output="${OUTPUT:-$(niri msg --json workspaces | json 'print(next(w["output"] for w in d if w["is_focused"]))')}"
read -r out_w out_h < <(niri msg --json outputs | json "l=d['$output']['logical']; print(l['width'], l['height'])")

# ── empty workspace (niri always keeps one at the end of each output) ────────
demo_ws_idx="$(niri msg --json workspaces | json "
ws=sorted([w for w in d if w['output']=='$output'], key=lambda w: w['idx'])
print(next(w['idx'] for w in ws if w['active_window_id'] is None))")"
act focus-workspace "$demo_ws_idx"
demo_ws_id="$(niri msg --json workspaces | json 'print(next(w["id"] for w in d if w["is_focused"]))')"
sleep 0.4

# ── silence notifications (DankMaterialShell) so nothing private pops up ─────
dnd_was_on=""
if command -v dms >/dev/null; then
    dnd_was_on="$(dms ipc call notifications getDoNotDisturb 2>/dev/null || true)"
    [ "$dnd_was_on" = "false" ] && dms ipc call notifications enableDoNotDisturbIndefinitely >/dev/null 2>&1
fi

cleanup() {
    set +e
    [ "$dnd_was_on" = "false" ] && dms ipc call notifications toggleDoNotDisturb >/dev/null 2>&1
    pkill -INT -f "wf-recorder.*$tmp" 2>/dev/null
    for id in $(niri msg --json windows | json "print(' '.join(str(w['id']) for w in d if w['workspace_id']==$demo_ws_id))"); do
        act close-window --id "$id"
    done
    sleep 0.5
    # safety net: any demo terminal that ignored the close request
    pkill -f -- "--directory $here --title" 2>/dev/null
    pkill -f -- "--working-directory $here --title" 2>/dev/null
    act focus-workspace "$orig_ws_idx"
    case "$orig_mode" in full|compact|off) mm setMode "$orig_mode" ;; esac
    rm -rf "$tmp"
}
trap cleanup EXIT

wait_windows() {  # wait until the demo workspace has $1 windows
    for _ in $(seq 50); do
        n="$(niri msg --json windows | json "print(sum(1 for w in d if w['workspace_id']==$demo_ws_id))")"
        [ "$n" -ge "$1" ] && return 0
        sleep 0.1
    done
    echo "warning: expected $1 windows, have $n" >&2
}

view() {  # open a project file read-only in a terminal with a readable title
    # relative path + working dir, so less shows "src/Config.js", not your home path
    if [ "${2:-kitty}" = alacritty ]; then
        act spawn -- alacritty --working-directory "$here" --title "$1" -e less -R "$1"
    else
        act spawn -- kitty -o confirm_os_window_close=0 --directory "$here" --title "$1" less -R "$1"
    fi
}

# ── stage the scene ───────────────────────────────────────────────────────────
# (only harmless content: the project's own files and a calculator)
mm close
view README.md;                      wait_windows 1
view src/Config.js alacritty;        wait_windows 2
if command -v gnome-calculator >/dev/null && ! pgrep -f "^gnome-calculator" >/dev/null; then
    act spawn -- gnome-calculator
else
    view install.sh alacritty
fi
wait_windows 3
act set-column-width "33%"
view src/shell.qml;                  wait_windows 4
view src/Minimap.qml;                wait_windows 5
act consume-or-expel-window-left     # stack Minimap.qml under shell.qml
view src/CompactBar.qml;             wait_windows 6
act set-column-width "66%"
sleep 1.2

# ── record ────────────────────────────────────────────────────────────────────
if [ "$REGION" = full ]; then
    geom="0,${CROP_TOP} ${out_w}x$((out_h - CROP_TOP))"
else
    geom="$((out_w - CORNER_W)),$((out_h - CORNER_H)) ${CORNER_W}x${CORNER_H}"
fi
wf-recorder -o "$output" -g "$geom" -r 30 -c libx264 -p preset=veryfast -p crf=18 \
    -f "$tmp/demo.mp4" >"$tmp/wf.log" 2>&1 &
rec_pid=$!
sleep 1.0

# columns: 1 README | 2 Config.js | 3 calculator | 4 shell.qml / Minimap.qml | 5 CompactBar.qml
mm full;                        sleep 1.5
act focus-column-left;          sleep 0.9   # into the stacked column
act focus-window-up;            sleep 0.9
act focus-column-left;          sleep 0.8
act focus-column-left;          sleep 0.8
act focus-column-left;          sleep 1.0
mm compact;                     sleep 1.6   # morph into the pill
for _ in 1 2 3; do act focus-column-right; sleep 0.9; done
view src/Layout.js
wait_windows 7;                 sleep 1.4   # new window pops into the strip
act close-window;               sleep 1.2
act focus-column-first;         sleep 1.0
mm full;                        sleep 1.5
# idle: let auto-dim dim it and fade it out
sleep "${IDLE_TAIL:-6.5}"

kill -INT "$rec_pid"; wait "$rec_pid" 2>/dev/null || true

# ── convert ───────────────────────────────────────────────────────────────────
mkdir -p "$(dirname "$out_gif")"
filters="fps=${GIF_FPS},scale=${GIF_WIDTH}:-1:flags=lanczos"
ffmpeg -loglevel error -y -i "$tmp/demo.mp4" -vf "$filters,palettegen=max_colors=160:stats_mode=diff" "$tmp/palette.png"
ffmpeg -loglevel error -y -i "$tmp/demo.mp4" -i "$tmp/palette.png" \
    -lavfi "$filters[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" "$out_gif"

[ -n "${KEEP_MP4:-}" ] && cp "$tmp/demo.mp4" "$KEEP_MP4"
echo "wrote $out_gif ($(du -h "$out_gif" | cut -f1))"
