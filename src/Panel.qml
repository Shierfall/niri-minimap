import QtQuick
import Quickshell
import Quickshell.Wayland
import "Config.js" as Config

// A bottom-right overlay layer surface. Input and blur are limited to `view`.
PanelWindow {
    id: panel

    required property var niri
    property bool wantVisible: false   // this view should be on screen
    property bool blurOn: false        // request background blur
    property Item view: null           // the visible card; drives blur + input regions
    property real viewRadius: Config.radius
    property Item fader: view          // stays mapped until this item has faded out
    default property alias content: holder.data

    // follow the focused output
    screen: {
        const name = niri.focusedOutput;
        for (const s of Quickshell.screens)
            if (s.name === name)
                return s;
        return Quickshell.screens[0] ?? null;
    }

    // stay mapped until the view's fade-out finishes
    visible: wantVisible || (fader !== null && fader.opacity > 0.01)

    anchors {
        right: true
        bottom: true
    }
    margins {
        right: Config.marginRight
        bottom: Config.marginBottom
    }
    color: "transparent"

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "niri-minimap"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // only the card takes input / gets blurred, not the empty part of the surface
    mask: Region {
        item: panel.view
    }

    BackgroundEffect.blurRegion: blurOn && view !== null ? blurRegion : null

    Region {
        id: blurRegion
        item: panel.view
        radius: panel.viewRadius
    }

    Item {
        id: holder
        anchors.fill: parent
    }
}
