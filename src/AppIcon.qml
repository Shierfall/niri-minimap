import QtQuick
import Quickshell
import Quickshell.Widgets
import "Config.js" as Config

// App icon from the desktop entry, with a coloured letter-avatar fallback.
Item {
    id: root

    property string appId: ""
    property real size: 24

    // reading applications.values makes this re-run once desktop entries have
    // loaded (at startup a lookup can run before they're ready)
    readonly property var entry: {
        DesktopEntries.applications.values;
        return appId ? DesktopEntries.heuristicLookup(appId) : null;
    }
    readonly property string iconSource: {
        const name = entry?.icon || appId;
        return name ? Quickshell.iconPath(name, true) : "";
    }
    readonly property string label: (entry?.name || appId || "?").replace(/^org\.|^com\./, "")

    implicitWidth: size
    implicitHeight: size

    IconImage {
        anchors.fill: parent
        source: root.iconSource
        visible: root.iconSource !== ""
        asynchronous: true
    }

    Rectangle {
        anchors.fill: parent
        visible: root.iconSource === ""
        radius: width * 0.32
        color: Config.alpha(Config.colorFor(root.appId), 0.22)
        border.width: 1
        border.color: Config.alpha(Config.colorFor(root.appId), 0.55)

        Text {
            anchors.centerIn: parent
            text: root.label.charAt(0).toUpperCase()
            color: Config.colorFor(root.appId)
            font.family: Theme.fontFamily
            font.pixelSize: root.size * 0.5
            font.weight: Font.DemiBold
        }
    }
}
