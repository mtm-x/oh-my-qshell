import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Item {
    id: osd

    property string themeId: "sumi-ink"
    property var tokens: null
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
    readonly property int hudRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property color glassBg: tokens ? tokens.surfaceGlass : "#F0050507"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color textPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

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
        interval: 1200
        repeat: false
        onTriggered: {
            osd.closing = true;
            unloadTimer.restart();
        }
    }

    Timer {
        id: unloadTimer
        interval: 180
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

            anchors { bottom: true }
            margins { bottom: 56 }

            implicitWidth: 352
            implicitHeight: 72

            Item {
                anchors.fill: parent

                // Razor-minimal single-row architectural HUD
                Rectangle {
                    id: osdHud
                    readonly property bool isMic: osd.kind === "mic"
                    readonly property color sigColor: osd.muted ? osd.dangerColor : osd.accentColor

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: osd.closing ? 10 : 0
                    width: isMic ? 180 : 328
                    height: 52
                    radius: osd.hudRadius
                    color: osd.glassBg
                    border.width: 1
                    border.color: osd.muted ? Qt.rgba(osd.dangerColor.r, osd.dangerColor.g, osd.dangerColor.b, 0.35) : osd.hairline
                    opacity: 0
                    scale: 0.94

                    Component.onCompleted: {
                        opacity = 1;
                        scale = 1.0;
                    }

                    states: State {
                        name: "closing"
                        when: osd.closing
                        PropertyChanges { target: osdHud; opacity: 0; scale: 0.96 }
                    }

                    Behavior on opacity { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo } }
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo } }

                    Connections {
                        target: osd
                        function onPulseSeqChanged() { iconPulse.restart(); }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 16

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
                            color: osdHud.sigColor
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 24
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            SequentialAnimation {
                                id: iconPulse
                                NumberAnimation { target: osdIcon; property: "scale"; to: 1.15; duration: 55; easing.type: Easing.OutQuad }
                                NumberAnimation { target: osdIcon; property: "scale"; to: 1.0; duration: 130; easing.type: Easing.OutBack }
                            }
                        }

                        // Mic binary state
                        Text {
                            visible: osdHud.isMic
                            Layout.fillWidth: true
                            text: osd.muted ? "Mic muted" : "Mic active"
                            color: osd.muted ? osd.dangerColor : osd.textPrimary
                            font.family: "Inter"
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }

                        // Volume / Brightness hairline rail
                        Item {
                            id: railBox
                            visible: !osdHud.isMic
                            Layout.fillWidth: true
                            Layout.preferredHeight: 12
                            readonly property real frac: Math.max(0.0, Math.min(1.0, osd.value / 100.0))

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 6
                                radius: 3
                                color: "#1EFFFFFF"
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(railBox.width * railBox.frac)
                                height: 6
                                radius: 3
                                color: osd.muted ? "#55FFFFFF" : osd.accentColor
                                opacity: osd.muted ? 0.35 : 1.0
                                Behavior on width { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo } }
                            }
                        }

                        Text {
                            visible: !osdHud.isMic
                            Layout.preferredWidth: 48
                            horizontalAlignment: Text.AlignRight
                            text: osd.muted ? "Mute" : osd.value
                            color: osd.muted ? osd.dangerColor : osd.textPrimary
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: osd.muted ? 14 : 24
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
