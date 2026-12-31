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
        cap.pendingAction = "";
        cap.open = true;
    }

    function close() {
        cap.open = false;
    }

    function triggerAction(actionId) {
        if (!cap.open || !actionId || actionId === "") return;
        cap.pendingAction = actionId;
        cap.open = false;
        launchDelay.restart();
    }

    Timer {
        id: launchDelay
        interval: 90
        repeat: false
        onTriggered: {
            var act = cap.pendingAction;
            cap.pendingAction = "";
            if (act === "") return;

            var cleanup = "pkill -x slurp 2>/dev/null; pkill -x hyprpicker 2>/dev/null; ";
            var sinkCmd = cap.annotate
                ? "satty --filename - --initial-tool pointer --copy-command 'wl-copy --type image/png'"
                : "wl-copy --type image/png && notify-send -a Capture 'Screenshot Copied' 'Saved to clipboard'";

            var shellCmd = "";
            if (act === "region") {
                shellCmd = cleanup + "g=$(slurp) && [ -n \"$g\" ] && grim -g \"$g\" - | " + sinkCmd;
            } else if (act === "window") {
                shellCmd = cleanup
                    + "g=$(hyprctl activewindow -j | jq -er 'select(.at and .size and .size[0] > 0) | \"\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])\"' 2>/dev/null) "
                    + "&& [ -n \"$g\" ] && grim -g \"$g\" - | " + sinkCmd
                    + " || notify-send -a Capture 'Capture' 'No active window focused'";
            } else if (act === "monitor") {
                shellCmd = cleanup
                    + "m=$(hyprctl monitors -j | jq -er '.[] | select(.focused) | .name' 2>/dev/null | head -n1) "
                    + "&& [ -n \"$m\" ] && grim -o \"$m\" - | " + sinkCmd;
            } else if (act === "color") {
                shellCmd = cleanup + "c=$(hyprpicker -a) && [ -n \"$c\" ] && notify-send -a Capture 'Color Copied' \"$c\"";
            }

            if (shellCmd !== "") {
                capProc.running = false;
                capProc.command = ["setsid", "-f", "sh", "-c", shellCmd];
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

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-capture"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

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
                    capStage.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: cap.close()
                Keys.onLeftPressed: cap.focusedIdx = (cap.focusedIdx + cap.actions.length - 1) % cap.actions.length
                Keys.onRightPressed: cap.focusedIdx = (cap.focusedIdx + 1) % cap.actions.length
                Keys.onTabPressed: function(ev) {
                    cap.annotate = !cap.annotate;
                    ev.accepted = true;
                }
                Keys.onReturnPressed: cap.triggerAction(cap.actions[cap.focusedIdx].id)
                Keys.onEnterPressed: cap.triggerAction(cap.actions[cap.focusedIdx].id)
                Keys.onPressed: function(ev) {
                    if (ev.isAutoRepeat) {
                        ev.accepted = true;
                        return;
                    }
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

                // Click-outside dismiss scrim
                Rectangle {
                    anchors.fill: parent
                    color: "#44000000"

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
                    width: 448
                    height: 128
                    radius: cap.cardRadius
                    color: cap.pitchBg
                    border.width: 1
                    border.color: "#22FFFFFF"
                    scale: 0.96

                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }

                    // Swallow clicks inside deck so they don't dismiss the scrim
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: false
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Top header: title + Annotate / Copy toggle (muted when Color picker is active)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            spacing: 12
                            readonly property bool isColor: cap.actions[cap.focusedIdx] && cap.actions[cap.focusedIdx].id === "color"

                            Text {
                                text: "Capture"
                                color: cap.fgPrimary
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            Item { Layout.fillWidth: true }

                            Row {
                                spacing: 4
                                opacity: parent.isColor ? 0.3 : 1.0
                                enabled: !parent.isColor
                                Behavior on opacity { NumberAnimation { duration: 110 } }

                                Rectangle {
                                    width: annTxt.implicitWidth + 16
                                    height: 24
                                    radius: cap.tileRadius
                                    color: annMa.containsMouse ? "#10FFFFFF" : "transparent"

                                    Text {
                                        id: annTxt
                                        anchors.centerIn: parent
                                        text: "Annotate"
                                        color: cap.annotate ? cap.fgPrimary : (annMa.containsMouse ? cap.fgPrimary : cap.fgMuted)
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.weight: cap.annotate ? Font.DemiBold : Font.Normal
                                    }

                                    Rectangle {
                                        visible: cap.annotate
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        anchors.bottom: parent.bottom
                                        height: 2
                                        color: cap.accentColor
                                    }

                                    MouseArea {
                                        id: annMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: cap.annotate = true
                                    }
                                }

                                Rectangle {
                                    width: cpyTxt.implicitWidth + 16
                                    height: 24
                                    radius: cap.tileRadius
                                    color: cpyMa.containsMouse ? "#10FFFFFF" : "transparent"

                                    Text {
                                        id: cpyTxt
                                        anchors.centerIn: parent
                                        text: "Copy"
                                        color: !cap.annotate ? cap.fgPrimary : (cpyMa.containsMouse ? cap.fgPrimary : cap.fgMuted)
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.weight: !cap.annotate ? Font.DemiBold : Font.Normal
                                    }

                                    Rectangle {
                                        visible: !cap.annotate
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        anchors.bottom: parent.bottom
                                        height: 2
                                        color: cap.accentColor
                                    }

                                    MouseArea {
                                        id: cpyMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: cap.annotate = false
                                    }
                                }
                            }
                        }

                        // 4 Capture Action Tiles
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6

                            Repeater {
                                model: cap.actions

                                delegate: Rectangle {
                                    id: cTile
                                    required property var modelData
                                    required property int index
                                    readonly property bool active: index === cap.focusedIdx

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: cap.tileRadius
                                    color: active ? "#12FFFFFF" : (tileMa.containsMouse ? "#09FFFFFF" : "#FF070709")
                                    border.width: 1
                                    border.color: active ? cap.accentColor : "#16FFFFFF"

                                    Behavior on color { ColorAnimation { duration: 100 } }
                                    Behavior on border.color { ColorAnimation { duration: 100 } }

                                    Text {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 6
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
                                        spacing: 4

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
                    }
                }
            }
        }
    }
}
