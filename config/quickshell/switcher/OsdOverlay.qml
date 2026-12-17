import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Item {
    id: osd

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#050507"
    property color tonalBg: "#0c0c10"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"

    property bool mounted: false
    property bool closing: false
    property string kind: "volume" // volume | brightness | mic
    property int value: 0
    property bool muted: false
    property string label: ""
    property int pulseSeq: 0

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property color pitchBg: "#F2040406"
    readonly property color dangerColor: "#dc2626"

    function display(k, val, isMuted, lbl) {
        osd.kind = k || "volume";
        osd.value = Math.max(0, Math.min(100, val));
        osd.muted = !!isMuted;
        osd.label = lbl || "";
        osd.closing = false;
        osd.mounted = true;
        osd.pulseSeq++;
        unloadTimer.stop();
        holdTimer.restart();
    }

    Timer {
        id: holdTimer
        interval: 1350
        repeat: false
        onTriggered: {
            osd.closing = true;
            unloadTimer.restart();
        }
    }

    Timer {
        id: unloadTimer
        interval: 200
        repeat: false
        onTriggered: {
            osd.mounted = false;
            osd.closing = false;
        }
    }

    LazyLoader {
        active: osd.mounted

        PanelWindow {
            id: osdWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-osd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            color: "transparent"

            anchors {
                bottom: true
            }
            margins {
                bottom: 54
            }

            implicitWidth: 320
            implicitHeight: 74

            Item {
                anchors.fill: parent

                Rectangle {
                    id: osdCard
                    readonly property bool isMic: osd.kind === "mic"
                    readonly property color sigColor: osd.muted ? osd.dangerColor : osd.accentColor

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: osd.closing ? 10 : 0
                    width: isMic ? 236 : 296
                    height: 52
                    radius: osd.cardRadius
                    color: osd.pitchBg
                    border.width: 1
                    border.color: osd.muted ? "#58dc2626" : "#22FFFFFF"
                    opacity: 0
                    scale: 0.95

                    Component.onCompleted: {
                        opacity = 1;
                        scale = 1.0;
                    }

                    states: State {
                        name: "closing"
                        when: osd.closing
                        PropertyChanges { target: osdCard; opacity: 0; scale: 0.96 }
                    }

                    Behavior on width { NumberAnimation { duration: 170; easing.type: Easing.OutExpo } }
                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutExpo } }
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 175; easing.type: Easing.OutExpo } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    // Surgical 2px left theme-accent bar
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.topMargin: 12
                        anchors.bottomMargin: 12
                        width: 2
                        radius: 1
                        color: osdCard.sigColor
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    Connections {
                        target: osd
                        function onPulseSeqChanged() {
                            iconPulse.restart();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        // Crisp bare glyph (no puffy squircle container)
                        Text {
                            id: osdIcon
                            text: {
                                if (osd.kind === "brightness") {
                                    if (osd.value < 35) return "󰃞";
                                    if (osd.value < 70) return "󰃟";
                                    return "󰃠";
                                }
                                if (osd.kind === "mic") return osd.muted ? "󰍭" : "󰍬";
                                if (osd.muted || osd.value === 0) return "󰝟";
                                if (osd.value < 35) return "󰕿";
                                if (osd.value < 70) return "󰖀";
                                return "󰕾";
                            }
                            color: osdCard.sigColor
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 17
                            rotation: osd.kind === "brightness" ? (osd.value * 1.8) : 0

                            Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            SequentialAnimation {
                                id: iconPulse
                                NumberAnimation { target: osdIcon; property: "scale"; to: 1.14; duration: 60; easing.type: Easing.OutQuad }
                                NumberAnimation { target: osdIcon; property: "scale"; to: 1.0; duration: 140; easing.type: Easing.OutBack }
                            }
                        }

                        // 1. Binary Mic State (Pitch-Black Editorial, Zero M3 Switches)
                        RowLayout {
                            visible: osdCard.isMic
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: osd.label !== "" ? osd.label : "Microphone"
                                    color: osd.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                text: osd.muted ? "OFF" : "ON"
                                color: osdCard.sigColor
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 1
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }
                        }

                        // 2. Volume / Brightness Precision Hairline Rail (0–100%)
                        ColumnLayout {
                            visible: !osdCard.isMic
                            Layout.fillWidth: true
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: osd.label !== "" ? osd.label : (osd.kind === "brightness" ? "Brightness" : "Volume")
                                    color: osd.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: osd.muted ? "MUTE" : (osd.value + "%")
                                    color: osd.muted ? osd.dangerColor : osd.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            // Precision 3px rail with crisp vertical notch
                            Item {
                                id: railBox
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                                readonly property real frac: Math.max(0.0, Math.min(1.0, osd.value / 100.0))

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 3
                                    radius: 1
                                    color: "#1EFFFFFF"
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.round(railBox.width * railBox.frac)
                                    height: 3
                                    radius: 1
                                    color: osd.muted ? "#55FFFFFF" : osd.accentColor
                                    opacity: osd.muted ? 0.38 : 1.0
                                    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }

                                Rectangle {
                                    visible: !osd.muted
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(railBox.width - width, Math.round(railBox.width * railBox.frac) - 1))
                                    width: 2
                                    height: 10
                                    radius: 1
                                    color: osd.fgPrimary
                                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
