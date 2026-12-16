import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: cap

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10
    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)
    readonly property color tonalHover: Qt.lighter(tonalBg, 1.18)
    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)

    property bool open: false
    property bool annotate: true // true -> satty, false -> direct wl-copy
    property int focusedIdx: 0
    property string pendingAction: ""

    readonly property var actions: [
        { id: "region",  label: "Region",  keyLabel: "R", icon: "󰩭", key: Qt.Key_R },
        { id: "window",  label: "Window",  keyLabel: "W", icon: "󰖯", key: Qt.Key_W },
        { id: "monitor", label: "Monitor", keyLabel: "M", icon: "󰍹", key: Qt.Key_M },
        { id: "color",   label: "Color",   keyLabel: "C", icon: "󰈊", key: Qt.Key_C }
    ]

    function toggle() {
        if (cap.open) {
            cap.open = false;
            return;
        }
        cap.focusedIdx = 0;
        cap.open = true;
    }

    function close() {
        cap.open = false;
    }

    function triggerAction(actionId) {
        cap.pendingAction = actionId;
        cap.open = false;
        // Wait briefly so Wayland unmaps CaptureHud before grim captures the screen
        launchDelay.restart();
    }

    Timer {
        id: launchDelay
        interval: 120
        repeat: false
        onTriggered: {
            var act = cap.pendingAction;
            cap.pendingAction = "";
            if (act === "") return;

            var sinkCmd = cap.annotate
                ? "satty --filename -"
                : "wl-copy --type image/png";

            var shellCmd = "";
            if (act === "region") {
                shellCmd = "g=$(slurp) && [ -n \"$g\" ] && grim -g \"$g\" - | " + sinkCmd;
            } else if (act === "window") {
                shellCmd = "g=$(hyprctl activewindow -j | jq -r '\"\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])\"') && [ -n \"$g\" ] && grim -g \"$g\" - | " + sinkCmd;
            } else if (act === "monitor") {
                shellCmd = "m=$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name' | head -n1) && [ -n \"$m\" ] && grim -o \"$m\" - | " + sinkCmd;
            } else if (act === "color") {
                shellCmd = "hyprpicker -an";
            }

            if (shellCmd !== "") {
                capProc.running = false;
                capProc.command = ["sh", "-c", shellCmd];
                capProc.running = true;
            }
        }
    }

    Process {
        id: capProc
        running: false
    }

    LazyLoader {
        active: cap.open

        PanelWindow {
            id: capWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-capture"
            WlrLayershell.keyboardFocus: capWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: capWin._focusReleased = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                id: capStage
                anchors.fill: parent
                focus: true
                opacity: 0

                Component.onCompleted: {
                    opacity = 1;
                    capDeck.scale = 1.0;
                }

                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: cap.close()
                Keys.onLeftPressed: cap.focusedIdx = (cap.focusedIdx + cap.actions.length - 1) % cap.actions.length
                Keys.onRightPressed: cap.focusedIdx = (cap.focusedIdx + 1) % cap.actions.length
                Keys.onTabPressed: { cap.annotate = !cap.annotate; }
                Keys.onReturnPressed: cap.triggerAction(cap.actions[cap.focusedIdx].id)
                Keys.onEnterPressed: cap.triggerAction(cap.actions[cap.focusedIdx].id)
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Space) {
                        cap.triggerAction(cap.actions[cap.focusedIdx].id);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_A) {
                        cap.annotate = !cap.annotate;
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_4) {
                        cap.triggerAction(cap.actions[ev.key - Qt.Key_1].id);
                        ev.accepted = true;
                        return;
                    }
                    for (var i = 0; i < cap.actions.length; i++) {
                        if (ev.key === cap.actions[i].key) {
                            cap.triggerAction(cap.actions[i].id);
                            ev.accepted = true;
                            return;
                        }
                    }
                }

                // Subtle dismiss scrim
                Rectangle {
                    anchors.fill: parent
                    color: "#52040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: cap.close()
                    }
                }

                // Floating OLED Capture Studio Bar
                Rectangle {
                    id: capDeck
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 64
                    width: deckCol.implicitWidth + 28
                    height: deckCol.implicitHeight + 24
                    radius: cap.cardRadius
                    color: cap.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    scale: 0.94

                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: cap.cardRadius
                        anchors.rightMargin: cap.cardRadius
                        height: 1
                        color: "#18FFFFFF"
                    }

                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        id: deckCol
                        anchors.centerIn: parent
                        spacing: 10

                        // Action Tiles Row
                        Row {
                            spacing: 8

                            Repeater {
                                model: cap.actions

                                delegate: Rectangle {
                                    id: cTile
                                    required property var modelData
                                    required property int index
                                    readonly property bool active: index === cap.focusedIdx

                                    width: 104
                                    height: 76
                                    radius: cap.trayRadius
                                    color: active ? cap.accentSoft : (tileMa.containsMouse ? cap.tonalHover : cap.tonalBg)
                                    border.width: 1
                                    border.color: active ? Qt.rgba(cap.accentColor.r, cap.accentColor.g, cap.accentColor.b, 0.55) : "transparent"
                                    scale: tileMa.pressed ? 0.96 : 1.0

                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }
                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 8
                                        anchors.rightMargin: 9
                                        text: cTile.modelData.keyLabel
                                        color: cTile.active ? cap.accentColor : cap.fgMuted
                                        opacity: cTile.active ? 0.95 : 0.55
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: cTile.modelData.icon
                                            color: cTile.active ? cap.accentColor : cap.fgPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 22
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: cTile.modelData.label
                                            color: cTile.active ? cap.fgPrimary : cap.fgMuted
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: cTile.active ? Font.DemiBold : Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: tileMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: cap.focusedIdx = cTile.index
                                        onClicked: cap.triggerAction(cTile.modelData.id)
                                    }
                                }
                            }
                        }

                        // Compact Output Mode Strip: Annotate (satty) vs Direct Copy
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: "Output"
                                color: cap.fgMuted
                                font.family: "Inter"
                                font.pixelSize: 11
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                id: modeSeg
                                Layout.preferredWidth: 164
                                Layout.preferredHeight: 28
                                radius: cap.innerRadius
                                color: cap.tonalBg

                                Rectangle {
                                    x: cap.annotate ? 3 : (modeSeg.width / 2)
                                    y: 3
                                    width: Math.round(modeSeg.width / 2) - 3
                                    height: modeSeg.height - 6
                                    radius: Math.max(2, cap.innerRadius - 2)
                                    color: cap.accentColor
                                    Behavior on x { NumberAnimation { duration: 210; easing.type: Easing.OutExpo } }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    spacing: 0

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Annotate"
                                            color: cap.annotate ? cap.fgOnAccent : cap.fgMuted
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: cap.annotate ? Font.DemiBold : Font.Medium
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: cap.annotate = true
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Copy"
                                            color: !cap.annotate ? cap.fgOnAccent : cap.fgMuted
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: !cap.annotate ? Font.DemiBold : Font.Medium
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: cap.annotate = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
