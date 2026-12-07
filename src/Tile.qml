import QtQuick
import "Config.js" as Config

// One window in the minimap strip: a plain window, with a focus ring around the
// active one like niri draws. Geometry comes from the ListModel roles and
// animates whenever niri's layout changes.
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
    readonly property bool roomy: width > 56 && height > 40

    // the strip leaves this much room around every tile so rings aren't clipped
    readonly property int ringWidth: 2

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

    // focus ring: drawn just outside the window, the way niri draws its own
    Rectangle {
        anchors.fill: parent
        anchors.margins: -tile.ringWidth
        radius: body.radius + tile.ringWidth
        color: "transparent"
        border.width: tile.ringWidth
        border.color: tile.urgent ? tile.pal.red : Theme.accent
        opacity: tile.focused || tile.urgent ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Config.animMs } }
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: Math.min(5, Math.min(width, height) / 4)
        clip: true

        color: tile.focused ? Config.alpha(tile.pal.surface1, 0.95)
             : tile.hovered ? Config.alpha(tile.pal.surface1, 0.75)
             : Config.alpha(tile.pal.surface0, 0.85)
        Behavior on color { ColorAnimation { duration: Config.animMs } }

        Column {
            anchors.centerIn: parent
            spacing: 5
            width: parent.width - 10

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                appId: tile.appId
                size: Math.max(12, Math.min(26, tile.height * 0.42, tile.width * 0.42))
                opacity: tile.focused || tile.hovered ? 1 : 0.8
            }

            Text {
                visible: tile.roomy
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: tile.title
                elide: Text.ElideRight
                color: tile.focused ? tile.pal.text : tile.pal.subtext0
                font.family: Theme.fontFamily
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
