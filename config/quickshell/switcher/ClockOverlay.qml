import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: clk

    property string themeId: "sumi-ink"
    property color accentColor: "#f5f5f7"
    property color fgOnAccent: "#09090b"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f2efe9"
    property color fgMuted: "#7d7973"
    property color borderColor: "#1AFFFFFF"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int innerRadius: isSumi ? 2 : 6
    readonly property color surfaceBase: "#F4040406"
    readonly property string uiFont: "Inter"
    readonly property string numFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property bool use12Hour: false
    property string clockStyle: "minimal" // minimal | editorial | analog

    signal openStylePicker()

    readonly property var styles: [
        { id: "minimal",   name: "Minimal" },
        { id: "editorial", name: "Editorial" },
        { id: "analog",    name: "Analog" }
    ]

    function normalizeStyle(raw) {
        var s = (raw || "").trim();
        if (s === "editorial" || s === "stacked" || s === "flip" || s === "folio") return "editorial";
        if (s === "analog" || s === "orbit") return "analog";
        return "minimal";
    }

    Process {
        id: initClockStyle
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/clock_style\" 2>/dev/null || echo minimal"]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s !== "") clk.clockStyle = clk.normalizeStyle(s);
            }
        }
    }

    Process {
        id: saveClockStyle
        running: false
    }

    function setStyle(id) {
        var norm = clk.normalizeStyle(id);
        clk.clockStyle = norm;
        saveClockStyle.running = false;
        saveClockStyle.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/clock_style\"",
            "sh", norm
        ];
        saveClockStyle.running = true;
    }

    function stepStyle(delta) {
        var idx = 0;
        for (var i = 0; i < clk.styles.length; i++) {
            if (clk.styles[i].id === clk.clockStyle) { idx = i; break; }
        }
        clk.setStyle(clk.styles[(idx + delta + clk.styles.length) % clk.styles.length].id);
    }

    function toggle() { clk.open = !clk.open; }
    function close() { clk.open = false; }

    SystemClock {
        id: liveClock
        enabled: clk.open
        precision: SystemClock.Seconds
    }

    function parts() {
        var d = liveClock.date || new Date();
        var rawH = d.getHours();
        var suffix = "";
        var h = rawH;
        if (clk.use12Hour) {
            suffix = rawH >= 12 ? "PM" : "AM";
            h = rawH % 12;
            if (h === 0) h = 12;
        }
        var hh = (h < 10 ? "0" : "") + h;
        var mm = (d.getMinutes() < 10 ? "0" : "") + d.getMinutes();
        var ss = (d.getSeconds() < 10 ? "0" : "") + d.getSeconds();
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return {
            hh: hh,
            mm: mm,
            sec: ss,
            ampm: suffix,
            hours: rawH % 12,
            minutes: d.getMinutes(),
            seconds: d.getSeconds(),
            weekday: days[d.getDay()],
            date: months[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear(),
            fullDate: days[d.getDay()] + " · " + months[d.getMonth()] + " " + d.getDate()
        };
    }

    LazyLoader {
        active: clk.open

        PanelWindow {
            id: clkWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-clock"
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
                id: clkStage
                anchors.fill: parent
                focus: true
                opacity: 0

                readonly property var now: clk.parts()

                Component.onCompleted: {
                    opacity = 1;
                    clkStage.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: clk.close()
                Keys.onLeftPressed: clk.stepStyle(-1)
                Keys.onRightPressed: clk.stepStyle(1)
                Keys.onTabPressed: clk.stepStyle(1)
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Q || ev.key === Qt.Key_Space || ev.key === Qt.Key_Return) {
                        clk.close(); ev.accepted = true;
                    } else if (ev.key === Qt.Key_H) {
                        clk.use12Hour = !clk.use12Hour; ev.accepted = true;
                    } else if (ev.key === Qt.Key_S) {
                        clk.close(); clk.openStylePicker(); ev.accepted = true;
                    } else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_3) {
                        clk.setStyle(clk.styles[ev.key - Qt.Key_1].id); ev.accepted = true;
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#68040406"
                    MouseArea {
                        anchors.fill: parent
                        onClicked: clk.close()
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 12

                    // Only the active clock style is instantiated
                    Loader {
                        id: clockLoader
                        anchors.horizontalCenter: parent.horizontalCenter
                        sourceComponent: {
                            if (clk.clockStyle === "editorial") return editorialComp;
                            if (clk.clockStyle === "analog") return analogComp;
                            return minimalComp;
                        }
                    }

                    // Quiet visible mode bar (no mystery-meat hidden clicks)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 14

                        Repeater {
                            model: clk.styles

                            delegate: Item {
                                id: stTab
                                required property var modelData
                                readonly property bool active: clk.clockStyle === modelData.id
                                width: stTxt.implicitWidth + 4
                                height: 22

                                Text {
                                    id: stTxt
                                    anchors.centerIn: parent
                                    text: stTab.modelData.name
                                    color: stTab.active ? clk.fgPrimary : (stMa.containsMouse ? "#b6b2aa" : "#68645e")
                                    font.family: clk.uiFont
                                    font.pixelSize: 11
                                    font.weight: stTab.active ? Font.DemiBold : Font.Normal
                                }

                                Rectangle {
                                    visible: stTab.active
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 2
                                    color: clk.accentColor
                                }

                                MouseArea {
                                    id: stMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: clk.setStyle(stTab.modelData.id)
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: clk.use12Hour ? "12h" : "24h"
                            color: fmtMa.containsMouse ? clk.fgPrimary : "#68645e"
                            font.family: clk.numFont
                            font.pixelSize: 11

                            MouseArea {
                                id: fmtMa
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clk.use12Hour = !clk.use12Hour
                            }
                        }
                    }
                }

                // ── 1. MINIMAL (Clean Horizontal Digital) ──
                Component {
                    id: minimalComp
                    Rectangle {
                        width: Math.max(380, minCol.implicitWidth + 72)
                        height: minCol.implicitHeight + 52
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea { anchors.fill: parent }

                        Column {
                            id: minCol
                            anchors.centerIn: parent
                            spacing: 8

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6

                                Text {
                                    text: clkStage.now.hh + ":" + clkStage.now.mm
                                    color: clk.fgPrimary
                                    font.family: clk.numFont
                                    font.pixelSize: 82
                                    font.weight: Font.Light
                                }

                                Column {
                                    anchors.baseline: parent.children[0].baseline
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Text {
                                        text: clkStage.now.sec
                                        color: clk.accentColor
                                        font.family: clk.numFont
                                        font.pixelSize: 20
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        visible: clk.use12Hour
                                        text: clkStage.now.ampm
                                        color: clk.fgMuted
                                        font.family: clk.numFont
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.fullDate
                                color: clk.fgMuted
                                font.family: clk.uiFont
                                font.pixelSize: 13
                            }
                        }
                    }
                }

                // ── 2. EDITORIAL (Stacked Tabular Split) ──
                Component {
                    id: editorialComp
                    Rectangle {
                        width: 340
                        height: 236
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea { anchors.fill: parent }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 28
                            spacing: 24

                            Column {
                                Layout.alignment: Qt.AlignVCenter
                                spacing: -14

                                Text {
                                    text: clkStage.now.hh
                                    color: clk.fgPrimary
                                    font.family: clk.numFont
                                    font.pixelSize: 78
                                    font.weight: Font.Bold
                                }

                                Text {
                                    text: clkStage.now.mm
                                    color: clk.accentColor
                                    font.family: clk.numFont
                                    font.pixelSize: 78
                                    font.weight: Font.Light
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                Layout.topMargin: 10
                                Layout.bottomMargin: 10
                                color: "#1AFFFFFF"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 6

                                Text {
                                    text: clkStage.now.weekday
                                    color: clk.fgPrimary
                                    font.family: clk.uiFont
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: clkStage.now.date
                                    color: clk.fgMuted
                                    font.family: clk.uiFont
                                    font.pixelSize: 12
                                }

                                Text {
                                    Layout.topMargin: 12
                                    text: ":" + clkStage.now.sec + (clk.use12Hour ? (" " + clkStage.now.ampm) : "")
                                    color: clk.fgMuted
                                    font.family: clk.numFont
                                    font.pixelSize: 14
                                }
                            }
                        }
                    }
                }

                // ── 3. ANALOG (Precision Circular Dial — Zero Canvas Repaint) ──
                Component {
                    id: analogComp
                    Rectangle {
                        width: 284
                        height: 284
                        radius: 142
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1EFFFFFF"

                        MouseArea { anchors.fill: parent }

                        // 12 precision hour markers
                        Repeater {
                            model: 12
                            delegate: Item {
                                required property int index
                                anchors.fill: parent
                                rotation: index * 30

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.topMargin: 14
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: (index % 3 === 0) ? 2 : 1
                                    height: (index % 3 === 0) ? 12 : 6
                                    color: (index % 3 === 0) ? clk.fgPrimary : "#44FFFFFF"
                                }
                            }
                        }

                        // Quiet date readout below center
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 66
                            text: clkStage.now.fullDate
                            color: clk.fgMuted
                            font.family: clk.uiFont
                            font.pixelSize: 11
                        }

                        // Hour hand
                        Rectangle {
                            width: 3
                            height: 66
                            radius: 1
                            color: clk.fgPrimary
                            x: parent.width / 2 - width / 2
                            y: parent.height / 2 - height + 10
                            transformOrigin: Item.Bottom
                            rotation: (clkStage.now.hours + clkStage.now.minutes / 60.0) * 30.0
                        }

                        // Minute hand
                        Rectangle {
                            width: 2
                            height: 98
                            radius: 1
                            color: clk.fgPrimary
                            x: parent.width / 2 - width / 2
                            y: parent.height / 2 - height + 12
                            transformOrigin: Item.Bottom
                            rotation: (clkStage.now.minutes + clkStage.now.seconds / 60.0) * 6.0
                        }

                        // Second hand
                        Rectangle {
                            width: 1
                            height: 112
                            color: clk.accentColor
                            x: parent.width / 2
                            y: parent.height / 2 - height + 18
                            transformOrigin: Item.Bottom
                            rotation: clkStage.now.seconds * 6.0
                        }

                        // Center pin
                        Rectangle {
                            anchors.centerIn: parent
                            width: 7
                            height: 7
                            radius: 4
                            color: clk.accentColor
                        }
                    }
                }
            }
        }
    }
}
