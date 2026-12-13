import Quickshell
import Quickshell.Wayland
import QtQuick

Item {
    id: tx

    // Reveal styles (all enter via clean opaque matte dip so bar/terminal/Hyprland swaps are 100% hidden):
    //   "curtain-fade" | "shutter-part" | "lift-up" | "slide-right"
    property string style: "shutter-part"
    property string mark: "墨"
    property string themeName: "Sumi-Ink"
    property color accentColor: "#dc2626"
    property color veilColor: "#FF07070A"
    property color textColor: "#f4f1ea"

    signal peakReached()
    signal finished()

    // 0.0 -> 1.0: smooth opaque dip (260ms)
    // settle (60ms) -> peakReached() -> hold at 1.0 (540ms): swap bar + Hyprland + kitty + wall completely hidden
    // 1.0 -> 2.0: slow, smooth reveal into settled theme (540ms)
    property real progress: 0.0
    property bool animStarted: false

    readonly property real enterT: Math.max(0.0, Math.min(1.0, progress))
    readonly property real exitT: Math.max(0.0, Math.min(1.0, progress - 1.0))

    function tryStart() {
        if (!tx.animStarted) {
            tx.animStarted = true;
            masterAnim.start();
        }
    }

    Timer {
        interval: 40
        running: !tx.animStarted
        repeat: false
        onTriggered: tx.tryStart()
    }

    SequentialAnimation {
        id: masterAnim

        NumberAnimation {
            target: tx
            property: "progress"
            from: 0.0
            to: 1.0
            duration: 260
            easing.type: Easing.OutCubic
        }

        // Guarantee 100% opaque frame is committed on-screen before any swap runs
        PauseAnimation {
            duration: 60
        }

        ScriptAction {
            script: tx.peakReached()
        }

        PauseAnimation {
            duration: 540
        }

        NumberAnimation {
            target: tx
            property: "progress"
            from: 1.0
            to: 2.0
            duration: 540
            easing.type: Easing.InOutCubic
        }

        ScriptAction {
            script: tx.finished()
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: txWin
                required property var modelData
                screen: modelData

                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell-transition"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                mask: Region {}

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                Item {
                    id: stage
                    anchors.fill: parent
                    clip: true

                    readonly property real w: width
                    readonly property real h: height

                    onWidthChanged: if (width > 0 && height > 0) tx.tryStart()
                    onHeightChanged: if (width > 0 && height > 0) tx.tryStart()

                    // ── 01. CURTAIN-FADE: Pure Solid Matte Dip & Smooth Reveal ──
                    Rectangle {
                        anchors.fill: parent
                        visible: tx.style === "curtain-fade" && stage.w > 0
                        color: tx.veilColor
                        opacity: tx.enterT * (1.0 - tx.exitT)
                    }

                    // ── 02. SHUTTER-PART: Solid Veil Parts Cleanly Outward from Center ──
                    Item {
                        id: shutterGroup
                        anchors.fill: parent
                        visible: tx.style === "shutter-part" && stage.w > 0
                        opacity: tx.enterT

                        readonly property real halfW: Math.ceil(stage.w / 2)
                        readonly property real openPx: Math.round(halfW * tx.exitT)

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: shutterGroup.halfW
                            x: -shutterGroup.openPx
                            color: tx.veilColor

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 1
                                color: tx.accentColor
                                opacity: tx.exitT > 0.01 ? (1.0 - tx.exitT * 0.7) : 0.0
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: shutterGroup.halfW
                            x: Math.floor(stage.w / 2) + shutterGroup.openPx
                            color: tx.veilColor

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                width: 1
                                color: tx.accentColor
                                opacity: tx.exitT > 0.01 ? (1.0 - tx.exitT * 0.7) : 0.0
                            }
                        }
                    }

                    // ── 03. LIFT-UP: Solid Veil Lifts Smoothly Up Into Top Edge ──
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: stage.h
                        visible: tx.style === "lift-up" && stage.h > 0
                        y: -Math.round(stage.h * tx.exitT)
                        color: tx.veilColor
                        opacity: tx.enterT

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 2
                            color: tx.accentColor
                            opacity: tx.exitT > 0.01 ? 0.9 : 0.0
                        }
                    }

                    // ── 04. SLIDE-RIGHT: Solid Veil Sweeps Cleanly Off to the Right ──
                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: stage.w
                        visible: tx.style === "slide-right" && stage.w > 0
                        x: Math.round(stage.w * tx.exitT)
                        color: tx.veilColor
                        opacity: tx.enterT

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: 2
                            color: tx.accentColor
                            opacity: tx.exitT > 0.01 ? 0.9 : 0.0
                        }
                    }

                    // ── MINIMAL CENTER EMBLEM (Fades Out Cleanly Before/As Reveal Starts) ──
                    Column {
                        anchors.centerIn: parent
                        spacing: 10
                        opacity: tx.enterT * Math.max(0.0, 1.0 - tx.exitT * 3.2)
                        scale: 0.94 + 0.06 * tx.enterT

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tx.mark
                            color: tx.accentColor
                            font.family: "Noto Sans CJK JP"
                            font.pixelSize: 42
                            font.bold: true
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.round(56 * tx.enterT)
                            height: 2
                            radius: 1
                            color: tx.accentColor
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tx.themeName.toUpperCase()
                            color: tx.textColor
                            font.family: "Inter"
                            font.pixelSize: 11
                            font.bold: true
                            font.letterSpacing: 3.4
                        }
                    }
                }
            }
        }
    }
}
