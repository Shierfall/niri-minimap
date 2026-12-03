#!/usr/bin/env bash
# Install niri-minimap as a Quickshell config.
#
#   ./install.sh          copy src/ to ~/.config/quickshell/niri-minimap (standalone install)
#   ./install.sh --link   symlink instead, so edits in src/ apply live (for development)
#
# Re-running a copy install updates the code but keeps your existing Config.js.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
target="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/niri-minimap"
mode="copy"
[ "${1:-}" = "--link" ] && mode="link"

for dep in qs niri; do
    command -v "$dep" >/dev/null || { echo "error: '$dep' not found in PATH" >&2; exit 1; }
done

mkdir -p "$(dirname "$target")"

if [ "$mode" = "link" ]; then
    if [ -e "$target" ] && [ ! -L "$target" ]; then
        echo "error: $target exists and is not a symlink; move it away first" >&2
        exit 1
    fi
    ln -sfn "$here/src" "$target"
    echo "linked $target -> $here/src"
else
    saved_config=""
    if [ -L "$target" ]; then
        rm "$target"
    elif [ -f "$target/Config.js" ]; then
        saved_config="$(mktemp)"
        cp "$target/Config.js" "$saved_config"
    fi
    defaults="$target/.Config.defaults.js"   # the defaults the user's Config.js started from
    old_defaults="$(mktemp)"
    if [ -f "$defaults" ]; then cp "$defaults" "$old_defaults"; else : > "$old_defaults"; fi

    mkdir -p "$target"
    cp -r "$here/src/." "$target/"
    cp "$here/src/Config.js" "$defaults"

    if [ -n "$saved_config" ]; then
        # Three-way merge of single-line `var name = value;` settings: start from the new
        # Config.js and keep a user's line only where it differs from the old default
        # (or where no old defaults are known). New options and new defaults come through.
        cp "$saved_config" "$target/Config.js.old"
        awk '
            function key(line,   p) {
                if (match(line, /^var [A-Za-z_][A-Za-z0-9_]* = /) && index(line, ";")) {
                    split(line, p, " "); return p[2]
                }
                return ""
            }
            FILENAME == ARGV[1] { k = key($0); if (k != "") def[k] = $0; next }
            FILENAME == ARGV[2] { k = key($0); if (k != "") usr[k] = $0; next }
            {
                k = key($0)
                if (k != "" && (k in usr) && (!(k in def) || usr[k] != def[k])) { print usr[k]; next }
                print
            }
        ' "$old_defaults" "$saved_config" "$here/src/Config.js" > "$target/Config.js"
        rm -f "$saved_config" "$old_defaults"
        echo "updated $target (your changed settings were kept;"
        echo "         previous file saved as Config.js.old)"
    else
        echo "installed to $target"
    fi
fi

cat <<'EOF'

Add this to ~/.config/niri/config.kdl:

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

Start it now with:  qs -c niri-minimap -d
EOF
