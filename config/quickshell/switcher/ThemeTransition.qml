import Quickshell
import Quickshell.Wayland
import QtQuick

Item {
    id: tx

    property string style: "shoji-split"
    property string mark: "墨"
    property string themeName: "Sumi-Ink"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color veilColor: "#E407070A"
    property color veilDeep: "#F5050507"
    property color textColor: "#f4f1ea"

    signal peakReached()
    signal finished()

    // Single normalized timeline: 0.0 -> 1.0 (enter), hold at 1.0, 1.0 -> 2.0 (exit)
    // Driven purely by SequentialAnimation (no Behavior on x/y/width/height) so
    // Wayland's initial 0x0 -> WxH surface configure never triggers resize glitches.
    property real progress: 0.0
    property bool animStarted: false

    readonly property real enterT: Math.max(0.0, Math.min(1.0, progress))
    readonly property real exitT: Math.max(0.0, Math.min(1.0, progress - 1.0))
    readonly property real coverT: enterT * (1.0 - exitT)

    function tryStart() {
        if (!tx.animStarted) {
            tx.animStarted = true;
            masterAnim.start();
        }
    }

    // Fallback safety in case screen configure signal arrives before binding
    Timer {
        interval: 60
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
            duration: 360
            easing.type: Easing.OutExpo
        }

        ScriptAction {
            script: tx.peakReached()
        }

        PauseAnimation {
            duration: 420
        }

        NumberAnimation {
            target: tx
            property: "progress"
            from: 1.0
            to: 2.0
            duration: 440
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

                // Click-through overlay so user input is never blocked mid-transition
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
                    readonly property color glowEdge: Qt.rgba(tx.accentColor.r, tx.accentColor.g, tx.accentColor.b, 0.92)
                    readonly property color softAccent: Qt.rgba(tx.accentColor.r, tx.accentColor.g, tx.accentColor.b, 0.28)

                    onWidthChanged: if (width > 0 && height > 0) tx.tryStart()
                    onHeightChanged: if (width > 0 && height > 0) tx.tryStart()

                    // ── 01. SHOJI-SPLIT: Dual Smoked-Glass Shutters Meeting & Parting ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "shoji-split" && stage.w > 0

                        readonly property real halfW: Math.ceil(stage.w / 2)
                        readonly property real offset: halfW * (1.0 - tx.enterT + tx.exitT)

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.halfW
                            x: -parent.offset
                            color: tx.veilColor

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 2
                                color: stage.glowEdge
                                opacity: tx.coverT
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.halfW
                            x: Math.floor(stage.w / 2) + parent.offset
                            color: tx.veilColor

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                width: 2
                                color: stage.glowEdge
                                opacity: tx.coverT
                            }
                        }
                    }

                    // ── 02. INK-SLASH: Diagonal Blade Sweep Across Screen ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "ink-slash" && stage.w > 0

                        readonly property real bandW: Math.ceil(stage.w * 1.35)
                        readonly property real bandH: Math.ceil(stage.h * 1.65)
                        readonly property real travel: stage.w * 1.35

                        Rectangle {
                            width: parent.bandW
                            height: parent.bandH
                            anchors.verticalCenter: parent.verticalCenter
                            rotation: -16
                            x: Math.round((stage.w - width) / 2) + (-parent.travel * (1.0 - tx.enterT)) + (parent.travel * tx.exitT)
                            color: tx.veilColor

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 3
                                color: stage.glowEdge
                            }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                width: 2
                                color: stage.glowEdge
                            }
                        }
                    }

                    // ── 03. IRIS-BLOOM: Expanding Organic Obsidian Aperture ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "iris-bloom" && stage.w > 0

                        readonly property real fullDiam: Math.ceil(Math.hypot(stage.w, stage.h)) + 60

                        Rectangle {
                            width: parent.fullDiam
                            height: parent.fullDiam
                            radius: parent.fullDiam / 2
                            anchors.centerIn: parent
                            color: tx.veilColor
                            border.width: 2
                            border.color: stage.glowEdge
                            scale: 0.04 + 0.96 * tx.enterT + 0.14 * tx.exitT
                            opacity: Math.min(1.0, tx.enterT * 1.4) * (1.0 - tx.exitT)
                        }

                        Rectangle {
                            width: 210
                            height: 210
                            radius: 105
                            anchors.centerIn: parent
                            color: "transparent"
                            border.width: 1
                            border.color: stage.glowEdge
                            scale: 0.45 + 0.55 * tx.enterT + 0.55 * tx.exitT
                            opacity: 0.65 * tx.coverT
                        }
                    }

                    // ── 04. HORIZON-CURTAIN: Top-Docked Crown Veil Drop & Lift ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "horizon-curtain" && stage.h > 0

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: stage.h
                            y: -stage.h * (1.0 - tx.enterT + tx.exitT)
                            color: tx.veilColor

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 0.25; color: tx.accentColor }
                                    GradientStop { position: 0.50; color: tx.textColor }
                                    GradientStop { position: 0.75; color: tx.accentColor }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }
                        }
                    }

                    // ── 05. RAIL-SWEEP: Left-to-Right Studio Curtain Sweep ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "rail-sweep" && stage.w > 0

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: stage.w
                            x: (-stage.w * (1.0 - tx.enterT)) + (stage.w * tx.exitT)
                            color: tx.veilColor

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 3
                                color: stage.glowEdge
                            }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                width: 2
                                color: stage.glowEdge
                            }
                        }
                    }

                    // ── 06. VENETIAN-SLATS: 6 Staggered Architectural Louvers ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "venetian-slats" && stage.h > 0

                        Repeater {
                            model: 6

                            delegate: Item {
                                id: slatHost
                                required property int index
                                readonly property real slatH: Math.ceil(stage.h / 6) + 1
                                // Smooth per-slat stagger computed purely from enterT / exitT
                                readonly property real inFrac: Math.max(0.0, Math.min(1.0, (tx.enterT - index * 0.06) / 0.68))
                                readonly property real outFrac: Math.max(0.0, Math.min(1.0, (tx.exitT - (5 - index) * 0.06) / 0.68))
                                x: 0
                                y: index * Math.floor(stage.h / 6)
                                width: stage.w
                                height: slatH
                                clip: true

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: parent.height
                                    y: parent.height * (1.0 - slatHost.inFrac) - parent.height * slatHost.outFrac
                                    color: (slatHost.index % 2 === 0) ? tx.veilColor : tx.veilDeep

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 1
                                        color: stage.softAccent
                                    }
                                }
                            }
                        }
                    }

                    // ── 07. FRAME-COLLAPSE: 4-Edge Cinema Letterbox Aperture ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "frame-collapse" && stage.w > 0

                        readonly property real f: tx.coverT

                        Rectangle {
                            anchors.fill: parent
                            color: tx.veilColor
                            opacity: 0.72 * parent.f
                        }

                        // Top bar
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Math.round(stage.h * 0.30 * parent.f)
                            color: tx.veilDeep

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: stage.glowEdge
                                opacity: parent.f
                            }
                        }

                        // Bottom bar
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Math.round(stage.h * 0.30 * parent.f)
                            color: tx.veilDeep

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 1
                                color: stage.glowEdge
                                opacity: parent.f
                            }
                        }

                        // Left wing
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: Math.round(stage.w * 0.24 * parent.f)
                            color: tx.veilDeep
                        }

                        // Right wing
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: Math.round(stage.w * 0.24 * parent.f)
                            color: tx.veilDeep
                        }
                    }

                    // ── 08. DIAGONAL-RIBBON: 3 Staggered Tilted Silk-Glass Bands ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "diagonal-ribbon" && stage.w > 0

                        Repeater {
                            model: 3

                            delegate: Rectangle {
                                id: ribbon
                                required property int index
                                readonly property real bandW: Math.ceil(stage.w * 0.54)
                                readonly property real bandH: Math.ceil(stage.h * 1.55)
                                readonly property real inFrac: Math.max(0.0, Math.min(1.0, (tx.enterT - index * 0.09) / 0.80))
                                readonly property real outFrac: Math.max(0.0, Math.min(1.0, (tx.exitT - (2 - index) * 0.09) / 0.80))
                                readonly property real targetX: (index - 1) * Math.round(stage.w * 0.33) + Math.round((stage.w - bandW) / 2)
                                readonly property real travel: stage.w * 1.05

                                width: bandW
                                height: bandH
                                anchors.verticalCenter: parent.verticalCenter
                                rotation: -14
                                x: targetX - travel * (1.0 - inFrac) + travel * outFrac
                                color: index === 1 ? tx.veilDeep : tx.veilColor

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    width: ribbon.index === 1 ? 2 : 1
                                    color: stage.glowEdge
                                    opacity: 0.78
                                }
                            }
                        }
                    }

                    // ── CENTER EDITORIAL EMBLEM (Kanji Seal · Expanding Rule · Name) ──
                    Column {
                        anchors.centerIn: parent
                        spacing: 11
                        opacity: Math.max(0.0, Math.min(1.0, (tx.enterT - 0.15) / 0.75)) * (1.0 - Math.min(1.0, tx.exitT * 1.45))
                        scale: 0.90 + 0.10 * tx.enterT + 0.06 * tx.exitT

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 74
                            height: 74
                            radius: tx.themeName === "Sumi-Ink" ? 4 : 18
                            color: tx.veilDeep
                            border.width: 1
                            border.color: stage.glowEdge

                            Text {
                                anchors.centerIn: parent
                                text: tx.mark
                                color: tx.accentColor
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 34
                                font.bold: true
                            }
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.round(88 * tx.coverT)
                            height: 2
                            radius: 1
                            color: tx.accentColor
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tx.themeName.toUpperCase()
                            color: tx.textColor
                            font.family: "Inter"
                            font.pixelSize: 12
                            font.bold: true
                            font.letterSpacing: 3.2
                        }
                    }
                }
            }
        }
    }
}
