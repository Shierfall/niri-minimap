import QtQuick
import "Config.js" as Config

// One window in the minimap strip. Geometry comes from the ListModel roles
// and animates whenever niri's layout changes.
Item {
    id: tile

    required property int wid
    required property real tx
    required property real ty
    required property real tw
    required property real th
    required property string appId
    required property string title
    required property bool focused
    required property bool urgent

    signal clicked(int wid)

    readonly property var pal: Theme.pal
    readonly property bool hovered: mouse.containsMouse
    readonly property bool roomy: width > 64 && height > 46

    x: tx
    y: ty
    width: tw
    height: th

    Behavior on x { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
    Behavior on y { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }

    // pop in when a window opens
    opacity: 0
    scale: 0.85
    Component.onCompleted: { opacity = 1; scale = 1; }
    Behavior on opacity { NumberAnimation { duration: Config.animMs } }
    Behavior on scale { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutBack } }

    // soft outer glow ring on the focused window
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: body.radius + 3
        color: "transparent"
        border.width: 3
        border.color: Config.alpha(tile.urgent ? tile.pal.red : Theme.accent, 0.28)
        opacity: tile.focused || tile.urgent ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Config.animMs } }
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: Math.min(9, Math.min(width, height) / 4)
        clip: true

        color: tile.focused ? Config.alpha(Theme.accent, 0.30)
             : tile.hovered ? Config.alpha(tile.pal.surface1, 0.95)
             : Config.alpha(tile.pal.surface0, 0.90)
        Behavior on color { ColorAnimation { duration: Config.animMs } }

        border.width: tile.focused ? 1.5 : 1
        border.color: tile.urgent ? tile.pal.red
                    : tile.focused ? Theme.accent
                    : tile.hovered ? tile.pal.overlay0
                    : Config.alpha(tile.pal.surface2, 0.7)
        Behavior on border.color { ColorAnimation { duration: Config.animMs } }

        // subtle sheen across the top
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Config.alpha("#ffffff", tile.focused ? 0.10 : 0.05) }
                GradientStop { position: 0.45; color: "transparent" }
            }
        }

        // faux title-bar: three tiny dots, only when the tile is big enough
        Row {
            visible: tile.roomy
            anchors { left: parent.left; top: parent.top; leftMargin: 7; topMargin: 6 }
            spacing: 3
            Repeater {
                model: 3
                Rectangle {
                    width: 4; height: 4; radius: 2
                    color: tile.focused ? Config.alpha(Theme.accent, 0.9 - index * 0.25)
                                        : Config.alpha(tile.pal.overlay0, 0.7 - index * 0.2)
                }
            }
        }

        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: tile.roomy ? 3 : 0
            spacing: 4
            width: parent.width - 10

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                appId: tile.appId
                size: Math.max(12, Math.min(26, tile.height * 0.42, tile.width * 0.42))
                opacity: tile.focused || tile.hovered ? 1 : 0.85
            }

            Text {
                visible: tile.roomy
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: tile.title
                elide: Text.ElideRight
                color: tile.focused ? tile.pal.text : tile.pal.subtext0
                font.family: Config.fontFamily
                font.pixelSize: 9
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Config.clickToFocus ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (Config.clickToFocus) tile.clicked(tile.wid)
    }
}
