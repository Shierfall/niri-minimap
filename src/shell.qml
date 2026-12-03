// niri-minimap — a toggleable minimap of your current niri workspace.
// Run:     qs -c niri-minimap -d
// Cycle:   qs -c niri-minimap ipc call minimap toggle   (full → compact → off)

import QtQuick
import Quickshell
import Quickshell.Io
import "Config.js" as Config

ShellRoot {
    id: root

    // "full" | "compact" | "off"
    property string mode: Config.modes.indexOf(Config.startMode) >= 0 ? Config.startMode : "off"
    property string lastVisibleMode: Config.modes.find(m => m !== "off") ?? "full"
    property bool dimmed: false
    property bool idleHidden: false
    // true only while a mode change is applied with the panel hidden, so the card
    // and views jump to the new mode instead of morphing in front of you
    property bool snap: false

    readonly property bool shown: mode !== "off"
    readonly property bool effectiveShown: shown && !idleHidden && !(Config.hideInOverview && niriState.overviewOpen)
    // (blur has no fade of its own: switch it on a third of the way into the fade-in,
    //  so the glass arrives already tinted instead of as a bare frosted flash)
    readonly property bool blurOn: Config.blur && effectiveShown && !dimmed && stage.opacity > 0.3

    function setMode(m) {
        if (m !== "full" && m !== "compact" && m !== "off")
            return;
        if (m !== "off")
            lastVisibleMode = m;
        // panel hidden → jump straight to the new mode instead of morphing
        snap = stage.opacity < 0.05;
        mode = m;
        snap = false;
        wake();
    }

    // next mode in Config.modes
    function cycle() {
        const list = Config.modes.length ? Config.modes : ["full", "off"];
        const i = list.indexOf(mode);
        setMode(list[(i + 1) % list.length]);
    }

    // Reset the auto-dim countdown and bring the panel back to full opacity.
    function wake() {
        dimmed = false;
        idleHidden = false;
        dimTimer.stop();
        hideTimer.stop();
        if (Config.autoDim && shown && !stageHover.hovered) {
            dimTimer.restart();
            if (Config.hideAfterMs > 0)
                hideTimer.restart();
        }
    }

    Component.onCompleted: wake()

    Timer {
        id: dimTimer
        interval: Config.dimAfterMs
        onTriggered: root.dimmed = true
    }

    Timer {
        id: hideTimer
        interval: Config.hideAfterMs
        onTriggered: root.idleHidden = true
    }

    Niri {
        id: niriState
        onActivity: root.wake()
    }


    IpcHandler {
        target: "minimap"

        // Cycle modes. If the panel has fully auto-faded, bring it back instead.
        function toggle(): void {
            if (root.shown && root.idleHidden)
                root.wake();
            else
                root.cycle();
        }
        function open(): void { root.setMode(root.shown ? root.mode : root.lastVisibleMode); }
        function close(): void { root.setMode("off"); }
        function full(): void { root.setMode("full"); }
        function compact(): void { root.setMode("compact"); }
        function setMode(mode: string): void { root.setMode(mode); }
        function getMode(): string { return root.mode; }
        function isVisible(): bool { return root.shown && !root.idleHidden; }
    }

    // ── the panel ────────────────────────────────────────────────────────────
    // One surface with one glass card that morphs between the full panel and the
    // compact pill, while the two views crossfade on top of it.
    readonly property string visibleMode: mode !== "off" ? mode : lastVisibleMode

    Panel {
        niri: niriState
        wantVisible: root.effectiveShown
        blurOn: root.blurOn
        view: morphCard
        viewRadius: morphCard.radius
        fader: stage
        implicitWidth: Math.max(Config.width, Config.compactMaxWidth)
        implicitHeight: Math.max(Config.height, Config.compactHeight + Config.compactLabelSpace)

        Item {
            id: stage
            anchors.fill: parent

            // open / close / dim apply to everything at once
            opacity: !root.effectiveShown ? 0 : root.dimmed ? Config.dimOpacity : 1
            scale: root.effectiveShown || root.idleHidden ? 1 : 0.95
            transformOrigin: Item.BottomRight
            Behavior on opacity {
                NumberAnimation {
                    duration: root.dimmed || root.idleHidden ? Config.dimFadeMs : Config.morphMs * 0.7
                    easing.type: root.dimmed || root.idleHidden ? Easing.InOutQuad : Easing.OutCubic
                }
            }
            Behavior on scale { NumberAnimation { duration: Config.morphMs; easing.type: Easing.OutQuint } }

            HoverHandler {
                id: stageHover
                onHoveredChanged: root.wake()
            }

            // shared glass card
            Rectangle {
                id: morphCard

                readonly property bool isFull: root.visibleMode === "full"

                anchors.right: parent.right
                anchors.bottom: parent.bottom
                readonly property real targetW: isFull ? Config.width : compactView.cardWidth
                readonly property real targetH: isFull ? Config.height : Config.compactHeight
                readonly property real targetR: isFull ? Config.radius : Config.compactHeight / 2
                // set imperatively (no bindings) so only settle() decides between snap and morph
                Component.onCompleted: {
                    width = targetW;
                    height = targetH;
                    radius = targetR;
                }

                function settle() {
                    morphAnim.stop();
                    if (root.snap) {
                        width = targetW;
                        height = targetH;
                        radius = targetR;
                        return;
                    }
                    morphW.to = targetW;
                    morphH.to = targetH;
                    morphR.to = targetR;
                    morphAnim.start();
                }
                onTargetWChanged: settle()
                onTargetHChanged: settle()
                onTargetRChanged: settle()

                ParallelAnimation {
                    id: morphAnim
                    NumberAnimation { id: morphW; target: morphCard; property: "width"; duration: Config.morphMs; easing.type: Easing.InOutCubic }
                    NumberAnimation { id: morphH; target: morphCard; property: "height"; duration: Config.morphMs; easing.type: Easing.InOutCubic }
                    NumberAnimation { id: morphR; target: morphCard; property: "radius"; duration: Config.morphMs; easing.type: Easing.InOutCubic }
                }

                color: Config.alpha(Theme.pal.base, Config.backgroundOpacity)
                border.width: 1
                border.color: Config.alpha(Theme.accent, 0.35)

                // accent wash along the top edge
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Config.alpha(Theme.accent, 0.11) }
                        GradientStop { position: Math.min(0.6, 18 / Math.max(1, morphCard.height) + 0.25); color: "transparent" }
                    }
                }
            }

            Minimap {
                id: fullView
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Config.width
                height: Config.height
                niri: niriState
                drawCard: false
                shown: root.visibleMode === "full"
                animate: !root.snap
            }

            CompactBar {
                id: compactView
                anchors.fill: parent
                niri: niriState
                drawCard: false
                shown: root.visibleMode === "compact"
                animate: !root.snap
            }
        }
    }
}
