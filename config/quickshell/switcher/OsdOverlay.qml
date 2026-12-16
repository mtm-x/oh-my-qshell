import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

Item {
    id: osd

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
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
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int squircleRadius: isSumi ? 4 : 12
    readonly property int trackRadius: isSumi ? 3 : 5

    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)
    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color dangerColor: "#e56b64"
    readonly property color dangerSoft: "#24E56B64"
    readonly property color cardBorder: "#1AFFFFFF"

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
        interval: 210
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

            implicitWidth: 332
            implicitHeight: 82

            Item {
                anchors.fill: parent

                Rectangle {
                    id: osdCard
                    readonly property bool isMic: osd.kind === "mic"
                    readonly property color iconColor: osd.muted ? osd.dangerColor : osd.accentColor

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: osd.closing ? 12 : 0
                    width: isMic ? 268 : 308
                    height: 58
                    radius: osd.cardRadius
                    color: osd.surfaceBase
                    border.width: 1
                    border.color: osd.muted ? "#3DE56B64" : osd.cardBorder
                    opacity: 0
                    scale: 0.94

                    Component.onCompleted: {
                        opacity = 1;
                        scale = 1.0;
                    }

                    states: State {
                        name: "closing"
                        when: osd.closing
                        PropertyChanges { target: osdCard; opacity: 0; scale: 0.95 }
                    }

                    Behavior on width { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                    Behavior on opacity { NumberAnimation { duration: 165; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: osd.cardRadius
                        anchors.rightMargin: osd.cardRadius
                        height: 1
                        color: "#18FFFFFF"
                    }

                    Connections {
                        target: osd
                        function onPulseSeqChanged() {
                            iconPulse.restart();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 14
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 12

                        // Concentric Icon Squircle (matches BarHoverCard)
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: osd.squircleRadius
                            color: osd.muted ? osd.dangerSoft : osd.accentSoft
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                id: osdIcon
                                anchors.centerIn: parent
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
                                color: osdCard.iconColor
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 16
                                rotation: osd.kind === "brightness" ? (osd.value * 1.8) : 0

                                Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                                Behavior on color { ColorAnimation { duration: 140 } }

                                SequentialAnimation {
                                    id: iconPulse
                                    NumberAnimation { target: osdIcon; property: "scale"; to: 1.15; duration: 65; easing.type: Easing.OutQuad }
                                    NumberAnimation { target: osdIcon; property: "scale"; to: 1.0; duration: 150; easing.type: Easing.OutBack }
                                }
                            }
                        }

                        // 1. Binary Mic Toggle (Direct State + Tactile M3 Pill Switch)
                        RowLayout {
                            visible: osdCard.isMic
                            Layout.fillWidth: true
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: osd.muted ? "Mic off" : "Mic on"
                                    color: osd.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: osd.label !== ""
                                    text: osd.label
                                    color: osd.muted ? osd.dangerColor : osd.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }
                            }

                            // Tactile M3-style pill switch (matches BarHoverCard)
                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: osd.isSumi ? 4 : 12
                                color: osd.muted ? osd.tonalBg : osd.accentColor
                                border.width: osd.muted ? 1 : 0
                                border.color: "#18FFFFFF"
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Rectangle {
                                    y: 3
                                    width: 18
                                    height: 18
                                    radius: osd.isSumi ? 3 : 9
                                    x: osd.muted ? 3 : (parent.width - width - 3)
                                    color: osd.muted ? osd.fgMuted : osd.fgOnAccent
                                    Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }
                        }

                        // 2. Volume / Brightness Tactile Capsule Meter (Exact 0–100%, Zero Stepped Bars)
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
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: osd.muted ? "Muted" : (osd.value + "%")
                                    color: osd.muted ? osd.dangerColor : osd.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                    font.features: ({ "tnum": 1 })
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }
                            }

                            ClippingRectangle {
                                id: meterTrack
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                                radius: osd.trackRadius
                                color: osd.tonalBg

                                readonly property real frac: Math.max(0.0, Math.min(1.0, osd.value / 100.0))

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: meterTrack.frac <= 0.005 ? 0 : Math.max(parent.height, Math.round(meterTrack.width * meterTrack.frac))
                                    radius: osd.trackRadius
                                    color: osd.muted ? "#4AFFFFFF" : osd.accentColor
                                    opacity: osd.muted ? 0.35 : 1.0

                                    Behavior on width { NumberAnimation { duration: 170; easing.type: Easing.OutExpo } }
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
