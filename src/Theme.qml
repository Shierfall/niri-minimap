pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "Config.js" as Config

// Live colour source for every component.
//
// theme = "auto":   use DankMaterialShell's current colours (dms-colors.json) when
//                   that file exists, and follow it live as DMS changes theme or
//                   switches light/dark. Falls back to Config.palette otherwise.
// theme = "static": always use Config.palette / Config.accent.
//
// Config.accentOverride (if set) wins over both.
//
// The font follows DMS's fontFamily the same way, unless Config.fontFamily is set.
Singleton {
    id: root

    property var dmsColors: null    // the active mode's colours from DMS, or null

    readonly property bool usingDms: Config.theme !== "static" && dmsColors !== null

    // Same keys as Config.palette, so components don't care where colours come from.
    readonly property var pal: {
        if (!usingDms)
            return Config.palette;
        const c = dmsColors;
        const p = Object.assign({}, Config.palette);  // keeps accent hues for app avatars
        p.base = c.surface ?? p.base;
        p.mantle = c.surface_container_low ?? p.mantle;
        p.crust = c.surface_container_lowest ?? p.crust;
        p.surface0 = c.surface_container_high ?? p.surface0;
        p.surface1 = c.surface_container_highest ?? p.surface1;
        p.surface2 = c.outline_variant ?? p.surface2;
        p.overlay0 = c.outline ?? p.overlay0;
        p.overlay1 = c.outline ?? p.overlay1;
        p.subtext0 = c.on_surface_variant ?? p.subtext0;
        p.subtext1 = c.on_surface_variant ?? p.subtext1;
        p.text = c.on_surface ?? p.text;
        p.red = c.error ?? p.red;
        return p;
    }

    readonly property string accent: Config.accentOverride
        || (usingDms && dmsColors.primary ? dmsColors.primary : Config.accent)

    // DMS's shell font, so the minimap matches the bar
    property string dmsFont: ""
    readonly property string fontFamily: Config.fontFamily
        || (Config.theme !== "static" ? dmsFont : "")

    // newer DMS keeps settings in ~/.config/dms, older versions in ~/.config/DankMaterialShell
    readonly property var dmsSettingsPaths: {
        const cfg = Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config");
        return [cfg + "/dms/settings.json", cfg + "/DankMaterialShell/settings.json"];
    }
    property int dmsSettingsTry: 0

    readonly property string dmsPath: {
        if (Config.dmsColorsPath)
            return Config.dmsColorsPath.replace(/^~/, Quickshell.env("HOME"));
        const cache = Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache");
        return cache + "/dms/dms-colors.json";
    }

    FileView {
        id: dmsFile
        path: Config.theme === "static" ? "" : root.dmsPath
        watchChanges: true
        blockLoading: false
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                const mode = d.mode === "light" ? "light" : "dark";
                root.dmsColors = d.colors?.[mode] ?? d.colors?.dark ?? null;
            } catch (e) {
                root.dmsColors = null;
            }
        }
        onLoadFailed: root.dmsColors = null
    }

    FileView {
        path: Config.theme === "static" || Config.fontFamily ? ""
            : (root.dmsSettingsPaths[root.dmsSettingsTry] ?? "")
        watchChanges: true
        blockLoading: false
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            try {
                root.dmsFont = JSON.parse(text()).fontFamily ?? "";
            } catch (e) {
                root.dmsFont = "";
            }
        }
        onLoadFailed: {
            root.dmsFont = "";
            if (root.dmsSettingsTry + 1 < root.dmsSettingsPaths.length)
                root.dmsSettingsTry++;
        }
    }
}
