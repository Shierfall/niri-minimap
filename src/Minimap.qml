import QtQuick
import "Config.js" as Config
import "Layout.js" as Layout

// The panel: header (workspace + switcher), strip of columns, footer (focused window).
Item {
    id: root

    required property var niri
    property bool shown: false
    property bool drawCard: true    // false when hosted on the shared morphing card
    property bool animate: true     // false = jump straight to the new state

    readonly property var pal: Theme.pal
    readonly property var ws: niri.focusedWorkspace
    readonly property var outputWs: ws ? niri.outputWorkspaces(ws.output) : []
    property int columnCount: 0
    property int focusedColumn: 0
    property int floatingCount: 0
    property real stripWidth: 0

    // ── mode crossfade (dimming is handled by the shared stage in shell.qml) ──
    // Driven imperatively: onShownChanged runs synchronously with the mode change,
    // so `animate` is reliably honoured (a Behavior would apply it too late).
    // no binding here: a binding would snap `fade` the instant `shown` changes,
    // overriding the animation below
    property real fade: 0
    Component.onCompleted: fade = shown ? 1 : 0
    opacity: fade
    visible: fade > 0.001     // faded-out view must not catch clicks
    scale: 0.97 + 0.03 * fade
    transformOrigin: Item.BottomRight

    function applyFade() {
        fadeAnim.stop();
        if (!animate) {
            fade = shown ? 1 : 0;
            return;
        }
        // fading in: wait until the card has grown enough to hold the full panel
        fadePause.duration = shown ? Config.morphMs * 0.5 : 0;
        fadeStep.duration = shown ? Config.morphMs * 0.5 : Config.morphMs * 0.35;
        fadeStep.to = shown ? 1 : 0;
        fadeAnim.start();
    }
    Connections {
        target: root
        function onShownChanged() { root.applyFade(); }
    }
    SequentialAnimation {
        id: fadeAnim
        PauseAnimation { id: fadePause }
        NumberAnimation { id: fadeStep; target: root; property: "fade"; easing.type: Easing.OutCubic }
    }

    // ── layout computation ───────────────────────────────────────────────────
    ListModel { id: tiles }

    function rebuild() {
        const wins = ws ? niri.windowsOn(ws.id) : [];
        const grouped = Layout.columns(wins);
        const cols = grouped.columns;
        floatingCount = grouped.floating;
        columnCount = cols.length;

        const gap = Config.tileGap;
        const H = Math.max(1, strip.parent.height);

        // one scale for the whole workspace so proportions stay true
        let s = Infinity;
        for (const arr of cols) {
            const sum = arr.reduce((a, w) => a + w.layout.tile_size[1], 0);
            s = Math.min(s, (H - (arr.length - 1) * gap) / sum);
        }
        if (!isFinite(s) || s <= 0)
            s = 0.1;

        const next = {};
        let x = 0, fx = 0, fw = 0, fcol = 0;
        cols.forEach((arr, i) => {
            const colW = Math.max(...arr.map(w => w.layout.tile_size[0])) * s;
            const colH = arr.reduce((a, w) => a + w.layout.tile_size[1] * s, 0) + (arr.length - 1) * gap;
            let y = (H - colH) / 2;
            for (const w of arr) {
                const h = w.layout.tile_size[1] * s;
                next[w.id] = {
                    wid: w.id, tx: x, ty: y, tw: colW, th: h,
                    appId: w.app_id ?? "", title: w.title ?? "",
                    focused: !!w.is_focused, urgent: !!w.is_urgent
                };
                if (w.is_focused) { fx = x; fw = colW; fcol = i + 1; }
                y += h + gap;
            }
            x += colW + gap;
        });
        stripWidth = Math.max(0, x - gap);
        focusedColumn = fcol;

        Layout.syncModel(tiles, next);

        // keep the focused column in view
        const viewW = strip.parent.width;
        if (stripWidth <= viewW)
            strip.x = (viewW - stripWidth) / 2;
        else
            strip.x = -Math.max(0, Math.min(stripWidth - viewW, fx + fw / 2 - viewW / 2));
    }

    Connections {
        target: root.niri
        function onRevisionChanged() { root.rebuild(); }
    }
    onShownChanged: if (shown) rebuild()

    // ── card ─────────────────────────────────────────────────────────────────
    Rectangle {
        id: card
        visible: root.drawCard
        anchors.fill: parent
        radius: Config.radius
        color: Config.alpha(root.pal.base, Config.backgroundOpacity)
        border.width: 1
        border.color: Config.alpha(Theme.accent, 0.35)

        // accent wash in the top-left corner
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Config.alpha(Theme.accent, 0.12) }
                GradientStop { position: 0.35; color: "transparent" }
            }
        }
    }

    // ── header ───────────────────────────────────────────────────────────────
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Config.padding }
        height: 22

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: Theme.accent
                Rectangle {
                    anchors.centerIn: parent
                    width: 16; height: 16; radius: 8
                    color: "transparent"
                    border.width: 1
                    border.color: Config.alpha(Theme.accent, 0.4)
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "WORKSPACE"
                color: root.pal.overlay1
                font.family: Config.fontFamily
                font.pixelSize: 10
                font.letterSpacing: 2
                font.weight: Font.DemiBold
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.ws ? (root.ws.name || root.ws.idx) : "–"
                color: root.pal.text
                font.family: Config.fontFamily
                font.pixelSize: 14
                font.weight: Font.Bold
            }
        }

        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 10

            // floating-window chip
            Rectangle {
                visible: root.floatingCount > 0
                anchors.verticalCenter: parent.verticalCenter
                height: 16
                width: floatText.implicitWidth + 12
                radius: 8
                color: Config.alpha(root.pal.surface0, 0.9)
                border.width: 1
                border.color: Config.alpha(root.pal.surface2, 0.8)
                Text {
                    id: floatText
                    anchors.centerIn: parent
                    text: "⧉ " + root.floatingCount
                    color: root.pal.subtext0
                    font.family: Config.fontFamily
                    font.pixelSize: 9
                }
            }

            // workspace switcher pills
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: root.outputWs
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool active: modelData.is_active
                        readonly property bool occupied: modelData.active_window_id !== null && modelData.active_window_id !== undefined
                        anchors.verticalCenter: parent.verticalCenter
                        height: 6
                        width: active ? 20 : 6
                        radius: 3
                        color: modelData.is_urgent ? root.pal.red
                             : active ? Theme.accent
                             : occupied ? root.pal.overlay0 : root.pal.surface1
                        Behavior on width { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Config.animMs } }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.niri.focusWorkspace(parent.modelData.idx)
                        }
                    }
                }
            }
        }
    }

    // ── strip ────────────────────────────────────────────────────────────────
    Rectangle {
        id: well
        anchors {
            left: parent.left; right: parent.right
            top: header.bottom; bottom: footer.top
            leftMargin: Config.padding; rightMargin: Config.padding
            topMargin: 10; bottomMargin: 10
        }
        radius: 12
        color: Config.alpha(root.pal.crust, 0.55)
        border.width: 1
        border.color: Config.alpha(root.pal.surface0, 0.8)

        Item {
            id: viewport
            anchors.fill: parent
            anchors.margins: 9
            clip: true
            onWidthChanged: root.rebuild()
            onHeightChanged: root.rebuild()

            Item {
                id: strip
                height: parent.height
                width: root.stripWidth
                Behavior on x { NumberAnimation { duration: Config.animMs + 60; easing.type: Easing.OutCubic } }

                Repeater {
                    model: tiles
                    delegate: Tile {
                        onClicked: w => root.niri.focusWindow(w)
                    }
                }
            }
        }

        // edge fades when the strip overflows
        Rectangle {
            visible: strip.x < -1
            anchors { left: viewport.left; top: viewport.top; bottom: viewport.bottom }
            width: 22
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Config.alpha(root.pal.crust, 0.6) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Rectangle {
            visible: strip.x + root.stripWidth > viewport.width + 1
            anchors { right: viewport.right; top: viewport.top; bottom: viewport.bottom }
            width: 22
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Config.alpha(root.pal.crust, 0.6) }
            }
        }

        // scroll position indicator
        Rectangle {
            readonly property real ratio: root.stripWidth > 0 ? Math.min(1, viewport.width / root.stripWidth) : 1
            visible: ratio < 1
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            height: 2
            radius: 1
            width: Math.max(16, (parent.width - 24) * ratio)
            x: 12 + (parent.width - 24 - width) * (root.stripWidth > viewport.width ? (-strip.x) / (root.stripWidth - viewport.width) : 0)
            color: Config.alpha(Theme.accent, 0.6)
        }

        Text {
            anchors.centerIn: parent
            visible: tiles.count === 0
            text: "empty workspace"
            color: root.pal.overlay0
            font.family: Config.fontFamily
            font.pixelSize: 11
            font.italic: true
        }
    }

    // ── footer ───────────────────────────────────────────────────────────────
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Config.padding }
        height: 18

        readonly property var fw: root.niri.focusedWindow

        AppIcon {
            id: footIcon
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            visible: !!footer.fw
            appId: footer.fw?.app_id ?? ""
            size: 15
        }

        Text {
            anchors {
                left: footer.fw ? footIcon.right : parent.left; leftMargin: footer.fw ? 8 : 0
                right: colText.left; rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            text: footer.fw?.title ?? "no focused window"
            elide: Text.ElideRight
            color: footer.fw ? root.pal.subtext1 : root.pal.overlay0
            font.family: Config.fontFamily
            font.pixelSize: 11
        }

        Text {
            id: colText
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: root.columnCount > 0
            textFormat: Text.StyledText
            text: "<font color='" + Theme.accent + "'>" + (root.focusedColumn || "–") + "</font> / " + root.columnCount
            color: root.pal.overlay1
            font.family: Config.monoFontFamily
            font.pixelSize: 11
        }
    }
}
