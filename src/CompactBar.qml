import QtQuick
import "Config.js" as Config
import "Layout.js" as Layout

// Compact mode: a slim pill that fits *every* column of the workspace at once,
// so you can always see where you are, however many windows are open.
Item {
    id: root

    required property var niri
    property bool shown: false
    property bool drawCard: true    // false when hosted on the shared morphing card
    property bool animate: true     // false = jump straight to the new state
    readonly property alias card: card
    // width the pill wants (unanimated), used to drive the morph
    readonly property real cardWidth: 10 + badge.width + 10 + (columnCount > 0 ? stripWidth : emptySlotWidth) + 10 + counter.implicitWidth + 14
    readonly property real emptySlotWidth: 40

    readonly property var pal: Theme.pal
    readonly property var ws: niri.focusedWorkspace
    property int columnCount: 0
    property int focusedColumn: 0
    property real stripWidth: 0
    property real focusX: 0
    property real focusW: 0
    property var blockInfo: ({})       // wid -> { x, w, title, appId }

    // title label: shown for the hovered block, or briefly for the focused one
    property int hoverWid: -1
    property bool peeking: false
    readonly property var focusedWin: niri.focusedWindow
    readonly property int labelWid: hoverWid >= 0 && Config.compactLabelOnHover ? hoverWid
                                  : peeking && focusedWin ? focusedWin.id : -1
    readonly property var labelInfo: labelWid >= 0 ? (blockInfo[labelWid] ?? null) : null

    onFocusedWinChanged: peek()
    function peek() {
        if (!Config.compactLabelOnFocus || !shown)
            return;
        peeking = true;
        peekTimer.restart();
    }
    Timer {
        id: peekTimer
        interval: Config.compactLabelMs
        onTriggered: root.peeking = false
    }

    readonly property real stripHeight: Config.compactHeight - 20
    // horizontal space left for the strip once badge, counter and padding are placed
    // horizontal space left for the strip. Reserves a fixed width for the counter
    // (measured from "88/88") instead of its live width: the live width depends on
    // rebuild() output, which would feed back into rebuild() (binding loop).
    readonly property real stripMax: Config.compactMaxWidth - (10 + badge.width + 10 + 10 + counterMetrics.width + 14)
    TextMetrics {
        id: counterMetrics
        font.family: Config.monoFontFamily
        font.pixelSize: 11
        text: "88/88"
    }

    // ── mode crossfade (dimming is handled by the shared stage in shell.qml) ──
    // Driven imperatively: onShownChanged runs synchronously with the mode change,
    // so `animate` is reliably honoured (a Behavior would apply it too late).
    // no binding here: a binding would snap `fade` the instant `shown` changes,
    // overriding the animation below
    property real fade: 0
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
        // fading in: the pill sits inside the shrinking card, so it can start early
        fadePause.duration = shown ? Config.morphMs * 0.15 : 0;
        fadeStep.duration = shown ? Config.morphMs * 0.75 : Config.morphMs * 0.35;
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

    ListModel { id: blocks }

    function rebuild() {
        const grouped = Layout.columns(ws ? niri.windowsOn(ws.id) : []);
        const cols = grouped.columns;
        columnCount = cols.length;

        const n = cols.length;
        const widths = cols.map(arr => Math.max(...arr.map(w => w.layout.tile_size[0])));
        const sumW = widths.reduce((a, b) => a + b, 0);
        let gap = Config.compactGap;

        // proportional widths, shrunk to fit; fall back to equal widths if needed
        let px;
        const s = Math.min(Config.compactScale, (stripMax - (n - 1) * gap) / Math.max(1, sumW));
        px = widths.map(w => Math.max(Config.compactMinTile, w * s));
        if (px.reduce((a, b) => a + b, 0) + (n - 1) * gap > stripMax) {
            if ((stripMax - (n - 1) * gap) / n < 3)
                gap = 1;
            const each = Math.max(2, (stripMax - (n - 1) * gap) / Math.max(1, n));
            px = widths.map(() => each);
        }

        const next = {};
        const info = {};
        let x = 0, fcol = 0;
        cols.forEach((arr, i) => {
            const w = px[i];
            const colFocused = arr.some(win => win.is_focused);
            const vgap = 2;
            const sumH = arr.reduce((a, win) => a + win.layout.tile_size[1], 0);
            const avail = stripHeight - (arr.length - 1) * vgap;
            let y = 0;
            for (const win of arr) {
                const h = avail * win.layout.tile_size[1] / sumH;
                next[win.id] = {
                    wid: win.id, tx: x, ty: y, tw: w, th: h,
                    focused: !!win.is_focused, colFocused: colFocused,
                    urgent: !!win.is_urgent,
                    appId: win.app_id ?? ""
                };
                info[win.id] = { x: x, w: w, title: win.title ?? "", appId: win.app_id ?? "" };
                y += h + vgap;
            }
            if (colFocused) {
                fcol = i + 1;
                focusX = x;
                focusW = w;
            }
            x += w + gap;
        });
        stripWidth = Math.max(0, x - gap);
        focusedColumn = fcol;
        blockInfo = info;

        Layout.syncModel(blocks, next);
    }

    Connections {
        target: root.niri
        function onRevisionChanged() { root.rebuild(); }
    }
    onShownChanged: if (shown) { rebuild(); peek(); }
    onStripMaxChanged: rebuild()
    Component.onCompleted: { fade = shown ? 1 : 0; rebuild(); }

    // ── title label (floats above the pill) ──────────────────────────────────
    Rectangle {
        id: label

        // keep showing the last content while fading out
        property var info: null
        readonly property bool active: root.labelInfo !== null && root.shown
        onActiveChanged: if (active) info = root.labelInfo
        Connections {
            target: root
            function onLabelInfoChanged() { if (root.labelInfo) label.info = root.labelInfo; }
        }

        readonly property real anchorX: info ? card.x + strip.x + info.x + info.w / 2 : 0
        x: Math.max(0, Math.min(root.width - width, anchorX - width / 2))
        y: card.y - height - 6
        Behavior on x {
            enabled: label.opacity > 0
            NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic }
        }

        width: Math.min(Config.compactLabelMaxWidth, labelRow.implicitWidth + 20)
        height: 24
        radius: height / 2
        color: Config.alpha(root.pal.base, 0.96)
        border.width: 1
        border.color: Config.alpha(Theme.accent, 0.4)

        opacity: active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }

        Row {
            id: labelRow
            anchors.centerIn: parent
            spacing: 7

            AppIcon {
                anchors.verticalCenter: parent.verticalCenter
                appId: label.info?.appId ?? ""
                size: 14
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Config.compactLabelMaxWidth - 20 - 14 - 7)
                text: label.info?.title ?? ""
                elide: Text.ElideRight
                color: root.pal.text
                font.family: Config.fontFamily
                font.pixelSize: 11
            }
        }
    }

    // ── card ─────────────────────────────────────────────────────────────────
    Rectangle {
        id: card

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Config.compactHeight
        width: root.cardWidth
        Behavior on width { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }

        radius: height / 2
        color: root.drawCard ? Config.alpha(root.pal.base, Config.backgroundOpacity) : "transparent"
        border.width: root.drawCard ? 1 : 0
        border.color: Config.alpha(Theme.accent, 0.35)

        Rectangle {
            visible: root.drawCard
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Config.alpha(Theme.accent, 0.10) }
                GradientStop { position: 0.6; color: "transparent" }
            }
        }

        // workspace badge
        Rectangle {
            id: badge
            anchors { left: parent.left; leftMargin: 7; verticalCenter: parent.verticalCenter }
            width: Config.compactHeight - 14
            height: width
            radius: width / 2
            color: Config.alpha(Theme.accent, 0.18)
            border.width: 1
            border.color: Config.alpha(Theme.accent, 0.6)

            Text {
                anchors.centerIn: parent
                text: root.ws ? (root.ws.name || root.ws.idx) : "–"
                color: root.pal.text
                font.family: Config.fontFamily
                font.pixelSize: 11
                font.weight: Font.Bold
            }
        }

        // strip of columns
        Item {
            id: strip
            anchors { left: badge.right; leftMargin: 10; verticalCenter: parent.verticalCenter; verticalCenterOffset: -2 }
            width: root.stripWidth
            height: root.stripHeight

            Repeater {
                model: blocks
                delegate: Rectangle {
                    id: block
                    required property int wid
                    required property real tx
                    required property real ty
                    required property real tw
                    required property real th
                    required property bool focused
                    required property bool colFocused
                    required property bool urgent
                    required property string appId

                    x: tx; y: ty; width: tw; height: th
                    Behavior on x { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }

                    radius: Math.min(4, width / 2, height / 2)
                    color: urgent ? root.pal.red
                         : focused ? Theme.accent
                         : colFocused ? Config.alpha(Theme.accent, 0.45)
                         : blockMouse.containsMouse ? root.pal.overlay0
                         : Config.alpha(root.pal.surface1, 0.95)
                    Behavior on color { ColorAnimation { duration: Config.animMs } }

                    // app icon, when the block is big enough to hold one
                    AppIcon {
                        readonly property real fit: Math.min(14, block.height - 4, block.width - 4)
                        anchors.centerIn: parent
                        visible: Config.compactIcons && fit >= 9
                        appId: block.appId
                        size: Math.max(9, fit)
                        opacity: block.focused || blockMouse.containsMouse ? 1 : 0.75
                    }

                    // soft glow around the focused window
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -2
                        radius: parent.radius + 2
                        color: "transparent"
                        border.width: 2
                        border.color: Config.alpha(Theme.accent, 0.35)
                        visible: block.focused
                    }

                    MouseArea {
                        id: blockMouse
                        anchors.fill: parent
                        anchors.margins: -1
                        hoverEnabled: true
                        cursorShape: Config.clickToFocus ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (Config.clickToFocus) root.niri.focusWindow(block.wid)
                        onContainsMouseChanged: {
                            if (containsMouse)
                                root.hoverWid = block.wid;
                            else if (root.hoverWid === block.wid)
                                root.hoverWid = -1;
                        }
                    }
                }
            }

            // "you are here" marker under the focused column
            Rectangle {
                visible: root.focusedColumn > 0
                y: parent.height + 3
                x: root.focusX + root.focusW / 2 - width / 2
                width: Math.max(6, root.focusW)
                height: 2
                radius: 1
                color: Theme.accent
                Behavior on x { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: Config.animMs; easing.type: Easing.OutCubic } }
            }

            // empty workspace: one faint outlined slot where the blocks would be
            Rectangle {
                visible: root.columnCount === 0
                width: root.emptySlotWidth
                height: parent.height
                radius: 4
                color: Config.alpha(root.pal.surface1, 0.25)
                border.width: 1
                border.color: Config.alpha(root.pal.overlay0, 0.55)
            }
        }

        // position counter
        Text {
            id: counter
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            textFormat: Text.StyledText
            text: root.columnCount === 0 ? "empty"
                : "<font color='" + Theme.accent + "'>" + (root.focusedColumn || "–") + "</font>"
                  + "<font color='" + root.pal.overlay0 + "'>/</font>" + root.columnCount
            color: root.columnCount === 0 ? root.pal.overlay0 : root.pal.overlay1
            font.family: Config.monoFontFamily
            font.pixelSize: 11
        }
    }
}
