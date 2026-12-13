import Quickshell
import Quickshell.Wayland
import QtQuick

Item {
    id: tx

    property bool closing: false
    property string style: "shoji-split"
    property string mark: "墨"
    property string themeName: "Sumi-Ink"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color veilColor: "#D807070A"
    property color veilDeep: "#F0050507"
    property color textColor: "#f4f1ea"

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

                    property bool entered: false
                    readonly property bool active: entered && !tx.closing
                    readonly property color softAccent: Qt.rgba(tx.accentColor.r, tx.accentColor.g, tx.accentColor.b, 0.24)
                    readonly property color glowEdge: Qt.rgba(tx.accentColor.r, tx.accentColor.g, tx.accentColor.b, 0.92)
                    readonly property color faintLine: Qt.rgba(tx.textColor.r, tx.textColor.g, tx.textColor.b, 0.14)

                    Component.onCompleted: enterTrigger.restart()

                    Timer {
                        id: enterTrigger
                        interval: 16
                        repeat: false
                        onTriggered: stage.entered = true
                    }

                    // ── 01. SHOJI-SPLIT: Dual Smoked-Glass Shutters Meeting & Parting ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "shoji-split"

                        Rectangle {
                            id: shojiLeft
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.ceil(parent.width / 2)
                            x: stage.active ? 0 : -width
                            color: tx.veilColor
                            Behavior on x { NumberAnimation { duration: tx.closing ? 250 : 210; easing.type: Easing.OutExpo } }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 1
                                color: stage.glowEdge
                                opacity: stage.active ? 0.85 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                            }
                        }

                        Rectangle {
                            id: shojiRight
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.ceil(parent.width / 2)
                            x: stage.active ? Math.floor(parent.width / 2) : parent.width
                            color: tx.veilColor
                            Behavior on x { NumberAnimation { duration: tx.closing ? 250 : 210; easing.type: Easing.OutExpo } }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                width: 1
                                color: stage.glowEdge
                                opacity: stage.active ? 0.85 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                            }
                        }
                    }

                    // ── 02. INK-SLASH: Diagonal Blade Curtain with Razor Accent Edge ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "ink-slash"

                        Rectangle {
                            readonly property real diagLen: Math.ceil(Math.hypot(stage.width, stage.height)) + 160
                            width: diagLen
                            height: diagLen
                            anchors.centerIn: parent
                            rotation: -24
                            color: tx.veilColor
                            opacity: stage.active ? 1.0 : 0.0
                            transform: Translate {
                                x: stage.entered ? (tx.closing ? stage.width * 0.65 : 0) : -stage.width * 0.65
                                Behavior on x { NumberAnimation { duration: tx.closing ? 260 : 220; easing.type: Easing.OutExpo } }
                            }
                            Behavior on opacity { NumberAnimation { duration: 200 } }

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

                    // ── 03. IRIS-BLOOM: Expanding Organic Obsidian Aperture Ring ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "iris-bloom"

                        Rectangle {
                            readonly property real fullDiam: Math.ceil(Math.hypot(stage.width, stage.height)) + 80
                            width: fullDiam
                            height: fullDiam
                            radius: fullDiam / 2
                            anchors.centerIn: parent
                            color: tx.veilColor
                            border.width: 2
                            border.color: stage.glowEdge
                            scale: stage.entered ? (tx.closing ? 1.18 : 1.0) : 0.06
                            opacity: stage.active ? 1.0 : 0.0

                            Behavior on scale { NumberAnimation { duration: tx.closing ? 270 : 240; easing.type: Easing.OutExpo } }
                            Behavior on opacity { NumberAnimation { duration: tx.closing ? 230 : 180; easing.type: Easing.OutCubic } }
                        }

                        // Subtle inner concentric accent halo
                        Rectangle {
                            width: 220
                            height: 220
                            radius: 110
                            anchors.centerIn: parent
                            color: "transparent"
                            border.width: 1
                            border.color: stage.glowEdge
                            scale: stage.entered ? (tx.closing ? 1.55 : 1.0) : 0.45
                            opacity: stage.active ? 0.55 : 0.0

                            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }
                    }

                    // ── 04. HORIZON-CURTAIN: Top-Docked Crown Veil Drop & Lift ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "horizon-curtain"

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: parent.height
                            y: stage.entered ? (tx.closing ? -height : 0) : -height
                            color: tx.veilColor
                            opacity: stage.active ? 1.0 : 0.0
                            Behavior on y { NumberAnimation { duration: tx.closing ? 250 : 210; easing.type: Easing.OutExpo } }
                            Behavior on opacity { NumberAnimation { duration: 190 } }

                            // Luminous gradient leading edge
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
                        visible: tx.style === "rail-sweep"

                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: stage.entered ? (tx.closing ? width : 0) : -width
                            color: tx.veilColor
                            opacity: stage.active ? 1.0 : 0.0
                            Behavior on x { NumberAnimation { duration: tx.closing ? 260 : 210; easing.type: Easing.OutExpo } }
                            Behavior on opacity { NumberAnimation { duration: 200 } }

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
                        visible: tx.style === "venetian-slats"

                        Repeater {
                            model: 6

                            delegate: Item {
                                id: slatHost
                                required property int index
                                readonly property real slatH: Math.ceil(stage.height / 6) + 1
                                x: 0
                                y: index * Math.floor(stage.height / 6)
                                width: stage.width
                                height: slatH
                                clip: true

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: parent.height
                                    y: stage.entered ? (tx.closing ? -height : 0) : height
                                    color: (slatHost.index % 2 === 0) ? tx.veilColor : tx.veilDeep
                                    Behavior on y {
                                        NumberAnimation {
                                            duration: tx.closing ? (190 + (5 - slatHost.index) * 26) : (165 + slatHost.index * 24)
                                            easing.type: Easing.OutExpo
                                        }
                                    }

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
                        visible: tx.style === "frame-collapse"

                        Rectangle {
                            anchors.fill: parent
                            color: tx.veilColor
                            opacity: stage.active ? 0.62 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }

                        // Top cinema bar
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: stage.active ? Math.round(stage.height * 0.28) : 0
                            color: tx.veilDeep
                            Behavior on height { NumberAnimation { duration: tx.closing ? 240 : 200; easing.type: Easing.OutExpo } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: stage.glowEdge
                                opacity: stage.active ? 0.7 : 0.0
                            }
                        }

                        // Bottom cinema bar
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: stage.active ? Math.round(stage.height * 0.28) : 0
                            color: tx.veilDeep
                            Behavior on height { NumberAnimation { duration: tx.closing ? 240 : 200; easing.type: Easing.OutExpo } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 1
                                color: stage.glowEdge
                                opacity: stage.active ? 0.7 : 0.0
                            }
                        }

                        // Left side wing
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: stage.active ? Math.round(stage.width * 0.22) : 0
                            color: tx.veilDeep
                            Behavior on width { NumberAnimation { duration: tx.closing ? 240 : 200; easing.type: Easing.OutExpo } }
                        }

                        // Right side wing
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: stage.active ? Math.round(stage.width * 0.22) : 0
                            color: tx.veilDeep
                            Behavior on width { NumberAnimation { duration: tx.closing ? 240 : 200; easing.type: Easing.OutExpo } }
                        }
                    }

                    // ── 08. DIAGONAL-RIBBON: 3 Staggered Tilted Silk-Glass Bands ──
                    Item {
                        anchors.fill: parent
                        visible: tx.style === "diagonal-ribbon"

                        Repeater {
                            model: 3

                            delegate: Rectangle {
                                id: ribbon
                                required property int index
                                readonly property real bandW: Math.ceil(stage.width * 0.56)
                                readonly property real bandH: Math.ceil(Math.hypot(stage.width, stage.height)) + 260
                                width: bandW
                                height: bandH
                                anchors.verticalCenter: parent.verticalCenter
                                rotation: -15
                                x: {
                                    var targetX = (index - 1) * Math.round(stage.width * 0.34) + Math.round((stage.width - bandW) / 2);
                                    if (!stage.entered) return targetX - stage.width * 0.72;
                                    if (tx.closing) return targetX + stage.width * 0.72;
                                    return targetX;
                                }
                                color: index === 1 ? tx.veilDeep : tx.veilColor
                                opacity: stage.active ? 0.96 : 0.0

                                Behavior on x {
                                    NumberAnimation {
                                        duration: tx.closing ? (210 + (2 - ribbon.index) * 35) : (185 + ribbon.index * 38)
                                        easing.type: Easing.OutExpo
                                    }
                                }
                                Behavior on opacity { NumberAnimation { duration: 190 } }

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    width: ribbon.index === 1 ? 2 : 1
                                    color: stage.glowEdge
                                    opacity: 0.75
                                }
                            }
                        }
                    }

                    // ── CENTER EDITORIAL EMBLEM (Kanji Seal · Hairline · Theme Title) ──
                    Column {
                        id: emblemCol
                        anchors.centerIn: parent
                        spacing: 10
                        opacity: stage.active ? 1.0 : 0.0
                        scale: stage.entered ? (tx.closing ? 1.06 : 1.0) : 0.88

                        Behavior on opacity { NumberAnimation { duration: tx.closing ? 180 : 200; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 72
                            height: 72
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

                        // Expanding accent rule
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: stage.active ? 84 : 0
                            height: 2
                            radius: 1
                            color: tx.accentColor
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutExpo } }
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
