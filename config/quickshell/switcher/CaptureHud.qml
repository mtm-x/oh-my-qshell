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
    property color surfaceBg: "#050507"
    property color tonalBg: "#0c0c10"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int tileRadius: isSumi ? 3 : 6
    readonly property color pitchBg: "#F4040406"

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

                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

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

                Rectangle {
                    anchors.fill: parent
                    color: "#52000000"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: cap.close()
                    }
                }

                // Pitch-Black Architectural Capture Bar
                Rectangle {
                    id: capDeck
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 60
                    width: deckCol.implicitWidth + 24
                    height: deckCol.implicitHeight + 22
                    radius: cap.cardRadius
                    color: cap.pitchBg
                    border.width: 1
                    border.color: "#22FFFFFF"
                    scale: 0.95

                    Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutExpo } }

                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        id: deckCol
                        anchors.centerIn: parent
                        spacing: 10

                        Row {
                            spacing: 6

                            Repeater {
                                model: cap.actions

                                delegate: Rectangle {
                                    id: cTile
                                    required property var modelData
                                    required property int index
                                    readonly property bool active: index === cap.focusedIdx

                                    width: 100
                                    height: 70
                                    radius: cap.tileRadius
                                    color: active ? "#0CFFFFFF" : (tileMa.containsMouse ? "#07FFFFFF" : "#FF070709")
                                    border.width: 1
                                    border.color: active ? cap.accentColor : "#16FFFFFF"

                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    Behavior on border.color { ColorAnimation { duration: 110 } }

                                    Text {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 7
                                        anchors.rightMargin: 8
                                        text: cTile.modelData.keyLabel
                                        color: cTile.active ? cap.accentColor : cap.fgMuted
                                        opacity: cTile.active ? 1.0 : 0.55
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: cTile.modelData.icon
                                            color: cTile.active ? cap.accentColor : cap.fgPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 20
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: cTile.modelData.label
                                            color: cTile.active ? cap.fgPrimary : cap.fgMuted
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: cTile.active ? Font.DemiBold : Font.Normal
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

                        // Minimal underline mode strip (zero M3 pills)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Text {
                                text: "OUTPUT"
                                color: cap.fgMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.letterSpacing: 1
                            }

                            Item { Layout.fillWidth: true }

                            Item {
                                implicitWidth: annTxt.implicitWidth
                                implicitHeight: 20
                                Text {
                                    id: annTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Annotate"
                                    color: cap.annotate ? cap.fgPrimary : cap.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: cap.annotate ? Font.DemiBold : Font.Normal
                                }
                                Rectangle {
                                    visible: cap.annotate
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                    height: 2; color: cap.accentColor
                                }
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: cap.annotate = true
                                }
                            }

                            Item {
                                implicitWidth: cpyTxt.implicitWidth
                                implicitHeight: 20
                                Text {
                                    id: cpyTxt
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Copy"
                                    color: !cap.annotate ? cap.fgPrimary : cap.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: !cap.annotate ? Font.DemiBold : Font.Normal
                                }
                                Rectangle {
                                    visible: !cap.annotate
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                    height: 2; color: cap.accentColor
                                }
                                MouseArea {
                                    anchors.fill: parent; anchors.margins: -4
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
