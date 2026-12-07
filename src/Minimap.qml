import QtQuick
import QtQuick.Effects
import "Config.js" as Config
import "Layout.js" as Layout

// The full view: the strip of columns as a map, with one caption line under it
// (focused window, column position, workspaces).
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
    property real bandBottom: 0    // lowest tile edge, for the scroll indicator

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
        const pad = 3;    // room around the tiles for the focus ring
        const H = Math.max(1, viewport.height - 2 * pad);

        // One scale for the whole workspace so proportions stay true. Start where
        // the tallest column fills the map's height, then shrink (down to minFill
        // of that) so more columns fit side by side.
        const minFill = 0.6;
        let sH = Infinity;
        for (const arr of cols) {
            const sum = arr.reduce((a, w) => a + w.layout.tile_size[1], 0);
            sH = Math.min(sH, (H - (arr.length - 1) * gap) / sum);
        }
        const sumW = cols.reduce((a, arr) => a + Math.max(...arr.map(w => w.layout.tile_size[0])), 0);
        const sW = (viewport.width - 2 * pad - (cols.length - 1) * gap) / Math.max(1, sumW);
        let s = Math.min(sH, Math.max(sW, sH * minFill));
        if (!isFinite(s) || s <= 0)
            s = 0.1;

        const next = {};
        let x = pad, fx = 0, fw = 0, fcol = 0, bottom = 0;
        cols.forEach((arr, i) => {
            const colW = Math.max(...arr.map(w => w.layout.tile_size[0])) * s;
            const colH = arr.reduce((a, w) => a + w.layout.tile_size[1] * s, 0) + (arr.length - 1) * gap;
            let y = pad + (H - colH) / 2;
            for (const w of arr) {
                const h = w.layout.tile_size[1] * s;
                next[w.id] = {
                    wid: w.id, tx: x, ty: y, tw: colW, th: h,
                    appId: w.app_id ?? "", title: Layout.shortTitle(w.title ?? "", w.app_id ?? ""),
                    focused: !!w.is_focused, urgent: !!w.is_urgent
                };
                if (w.is_focused) { fx = x; fw = colW; fcol = i + 1; }
                y += h + gap;
            }
            bottom = Math.max(bottom, y - gap);
            x += colW + gap;
        });
        stripWidth = cols.length ? x - gap + pad : 0;
        focusedColumn = fcol;
        bandBottom = bottom;

        Layout.syncModel(tiles, next);

        // keep the focused column in view
        const viewW = viewport.width;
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
        border.color: Config.alpha(root.pal.surface2, 0.6)
    }

    // ── map ──────────────────────────────────────────────────────────────────
    Item {
        id: map
        anchors {
            left: parent.left; right: parent.right
            top: parent.top; bottom: caption.top
            leftMargin: Config.padding; rightMargin: Config.padding
            topMargin: Config.padding; bottomMargin: 12
        }

        Item {
            id: viewport
            anchors.fill: parent
            clip: true
            // fade the strip out at whichever edge it overflows
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: fadeMask
                // maps mask alpha 0..1 linearly(ish) to visibility 0..1;
                // the default (0, 0) would make any alpha above 0 fully visible
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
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

        // alpha mask for the viewport (opaque = visible)
        Item {
            id: fadeMask
            anchors.fill: viewport
            visible: false
            layer.enabled: true

            Rectangle {
                id: fadeMaskRect
                readonly property real edge: Math.min(0.5, 28 / Math.max(1, width))
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: strip.x < -1 ? "transparent" : "white" }
                    GradientStop { position: fadeMaskRect.edge; color: "white" }
                    GradientStop { position: 1 - fadeMaskRect.edge; color: "white" }
                    GradientStop { position: 1; color: strip.x + root.stripWidth > viewport.width + 1 ? "transparent" : "white" }
                }
            }
        }

        // which part of the strip is in view (only when it overflows)
        Rectangle {
            readonly property real ratio: root.stripWidth > 0 ? Math.min(1, viewport.width / root.stripWidth) : 1
            readonly property real progress: root.stripWidth > viewport.width
                ? (-strip.x) / (root.stripWidth - viewport.width) : 0
            visible: ratio < 1
            y: Math.min(parent.height + 5, root.bandBottom + 7)
            Behavior on y { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
            height: 2
            radius: 1
            width: Math.max(16, parent.width * ratio)
            x: (parent.width - width) * progress
            color: Config.alpha(root.pal.overlay0, 0.7)
        }

        Text {
            anchors.centerIn: parent
            visible: tiles.count === 0
            text: "Empty workspace"
            color: root.pal.overlay0
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
    }

    // ── caption: focused window, column position, workspaces ─────────────────
    Item {
        id: caption
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: Config.padding; rightMargin: Config.padding
            bottomMargin: Config.padding - 2
        }
        height: 18

        readonly property var fw: root.niri.focusedWindow

        AppIcon {
            id: captionIcon
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            visible: !!caption.fw
            appId: caption.fw?.app_id ?? ""
            size: 15
        }

        Text {
            anchors {
                left: caption.fw ? captionIcon.right : parent.left; leftMargin: caption.fw ? 8 : 0
                right: meta.left; rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            // on an empty workspace the map already says so
            text: caption.fw ? Layout.shortTitle(caption.fw.title ?? "", caption.fw.app_id ?? "")
                : root.columnCount > 0 ? "No window focused" : ""
            elide: Text.ElideRight
            color: caption.fw ? root.pal.subtext1 : root.pal.overlay0
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Row {
            id: meta
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 12

            // floating windows (not part of the strip)
            Text {
                visible: root.floatingCount > 0
                anchors.verticalCenter: parent.verticalCenter
                text: "⧉ " + root.floatingCount
                color: root.pal.subtext0
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            // focused column / columns
            Text {
                visible: root.columnCount > 0
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.StyledText
                text: "<font color='" + Theme.accent + "'>" + (root.focusedColumn || "–") + "</font>"
                      + "<font color='" + root.pal.overlay0 + "'>/</font>" + root.columnCount
                color: root.pal.overlay1
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.features: { "tnum": 1 }
            }

            // workspaces on this output; the current one carries its number
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: root.outputWs
                    delegate: Rectangle {
                        id: pill
                        required property var modelData
                        readonly property bool active: modelData.is_active
                        readonly property bool occupied: modelData.active_window_id !== null && modelData.active_window_id !== undefined

                        anchors.verticalCenter: parent.verticalCenter
                        height: active ? 15 : 6
                        width: active ? Math.max(18, Math.min(wsLabel.implicitWidth, 60) + 10) : 6
                        radius: height / 2
                        color: modelData.is_urgent ? root.pal.red
                             : active ? Theme.accent
                             : occupied ? root.pal.overlay0 : root.pal.surface1
                        Behavior on width { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Config.animMs } }

                        Text {
                            id: wsLabel
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 60)
                            text: pill.modelData.name || pill.modelData.idx
                            elide: Text.ElideRight
                            color: root.pal.base
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            opacity: pill.active ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Config.animMs } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.niri.focusWorkspace(pill.modelData.idx)
                        }
                    }
                }
            }
        }
    }
}
