import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: clk

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#f5f5f7"
    property color fgOnAccent: "#09090b"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#86827b"
    property color borderColor: "#16FFFFFF"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property string uiFont: "Inter"
    readonly property string numFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property bool use12Hour: false
    property string clockStyle: "minimal" // minimal | editorial | analog | timeline

    signal openStylePicker()

    readonly property var styles: [
        { id: "minimal",   name: "Minimal" },
        { id: "editorial", name: "Editorial" },
        { id: "analog",    name: "Analog" },
        { id: "timeline",  name: "Timeline" }
    ]

    function normalizeStyle(raw) {
        var s = (raw || "").trim();
        if (s === "editorial" || s === "stacked" || s === "flip" || s === "folio") return "editorial";
        if (s === "analog" || s === "orbit") return "analog";
        if (s === "timeline") return "timeline";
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

    Process { id: saveClockStyle; running: false }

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
            dayMinutes: rawH * 60 + d.getMinutes(),
            hours: rawH % 12,
            minutes: d.getMinutes(),
            seconds: d.getSeconds(),
            weekday: days[d.getDay()],
            date: months[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear(),
            fullDate: days[d.getDay()] + ", " + months[d.getMonth()] + " " + d.getDate()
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

            anchors { top: true; bottom: true; left: true; right: true }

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

                Behavior on opacity { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }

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
                    } else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_4) {
                        clk.setStyle(clk.styles[ev.key - Qt.Key_1].id); ev.accepted = true;
                    }
                }

                // Deep smoked ambient backdrop (no boxed container around typography)
                Rectangle {
                    anchors.fill: parent
                    color: "#A8040406"
                    MouseArea { anchors.fill: parent; onClicked: clk.close() }
                }

                Loader {
                    anchors.centerIn: parent
                    sourceComponent: {
                        if (clk.clockStyle === "editorial") return editorialComp;
                        if (clk.clockStyle === "analog") return analogComp;
                        if (clk.clockStyle === "timeline") return timelineComp;
                        return minimalComp;
                    }
                }

                // Whisper-quiet bottom switcher (fades in on hover)
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 36
                    width: ctrlRow.implicitWidth + 24
                    height: 36
                    opacity: ctrlHover.hovered ? 0.95 : 0.28
                    Behavior on opacity { NumberAnimation { duration: Motion.mid } }

                    HoverHandler { id: ctrlHover }

                    Row {
                        id: ctrlRow
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: clk.styles

                            delegate: Rectangle {
                                id: stTab
                                required property var modelData
                                readonly property bool active: clk.clockStyle === modelData.id
                                width: stTxt.implicitWidth + 18
                                height: 26
                                radius: clk.innerRadius
                                color: active ? "#1AFFFFFF" : (stMa.containsMouse ? "#0EFFFFFF" : "transparent")

                                Text {
                                    id: stTxt
                                    anchors.centerIn: parent
                                    text: stTab.modelData.name
                                    color: stTab.active ? clk.fgPrimary : "#9e9a93"
                                    font.family: clk.uiFont
                                    font.pixelSize: 12
                                    font.weight: stTab.active ? Font.DemiBold : Font.Normal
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

                        Rectangle {
                            width: fmtTxt.implicitWidth + 16
                            height: 26
                            radius: clk.innerRadius
                            color: fmtMa.containsMouse ? "#12FFFFFF" : "transparent"

                            Text {
                                id: fmtTxt
                                anchors.centerIn: parent
                                text: clk.use12Hour ? "12h" : "24h"
                                color: fmtMa.containsMouse ? clk.fgPrimary : "#9e9a93"
                                font.family: clk.numFont
                                font.pixelSize: 12
                            }

                            MouseArea {
                                id: fmtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: clk.use12Hour = !clk.use12Hour
                            }
                        }
                    }
                }

                // ── 1. MINIMAL (Pure Floating Typography) ──
                Component {
                    id: minimalComp
                    Column {
                        spacing: 12

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10

                            Text {
                                text: clkStage.now.hh + ":" + clkStage.now.mm
                                color: clk.fgPrimary
                                font.family: clk.numFont
                                font.pixelSize: 108
                                font.weight: Font.Light
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Text {
                                    text: clkStage.now.sec
                                    color: clk.accentColor
                                    font.family: clk.numFont
                                    font.pixelSize: 24
                                    font.weight: Font.Medium
                                }

                                Text {
                                    visible: clk.use12Hour
                                    text: clkStage.now.ampm
                                    color: clk.fgMuted
                                    font.family: clk.numFont
                                    font.pixelSize: 12
                                }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: clkStage.now.fullDate
                            color: clk.fgMuted
                            font.family: clk.uiFont
                            font.pixelSize: 14
                            font.weight: Font.Normal
                        }
                    }
                }

                // ── 2. EDITORIAL (Floating Stacked Numerals + Vertical Hairline) ──
                Component {
                    id: editorialComp
                    Row {
                        spacing: 32

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: -18

                            Text {
                                text: clkStage.now.hh
                                color: clk.fgPrimary
                                font.family: clk.numFont
                                font.pixelSize: 96
                                font.weight: Font.Bold
                            }

                            Text {
                                text: clkStage.now.mm
                                color: clk.accentColor
                                font.family: clk.numFont
                                font.pixelSize: 96
                                font.weight: Font.Light
                            }
                        }

                        Rectangle {
                            width: 1
                            height: 150
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#22FFFFFF"
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Text {
                                text: clkStage.now.weekday
                                color: clk.fgPrimary
                                font.family: clk.uiFont
                                font.pixelSize: 24
                                font.weight: Font.Medium
                            }

                            Text {
                                text: clkStage.now.date
                                color: clk.fgMuted
                                font.family: clk.uiFont
                                font.pixelSize: 14
                            }

                            Text {
                                topPadding: 14
                                text: ":" + clkStage.now.sec + (clk.use12Hour ? (" " + clkStage.now.ampm) : "")
                                color: "#78FFFFFF"
                                font.family: clk.numFont
                                font.pixelSize: 14
                            }
                        }
                    }
                }

                // ── 3. ANALOG (Recessed Precision Matte Dial) ──
                Component {
                    id: analogComp
                    Rectangle {
                        width: 304
                        height: 304
                        radius: 152
                        color: "#EE0A0A0E"
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea { anchors.fill: parent }

                        Repeater {
                            model: 60
                            delegate: Item {
                                required property int index
                                readonly property bool isHour: index % 5 === 0
                                readonly property bool isQuarter: index % 15 === 0
                                anchors.fill: parent
                                rotation: index * 6

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.topMargin: 14
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.isQuarter ? 2 : 1
                                    height: parent.isQuarter ? 14 : (parent.isHour ? 8 : 3)
                                    color: parent.isQuarter ? clk.fgPrimary : (parent.isHour ? "#66FFFFFF" : "#22FFFFFF")
                                }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 72
                            text: clkStage.now.fullDate
                            color: clk.fgMuted
                            font.family: clk.uiFont
                            font.pixelSize: 12
                        }

                        // Hour hand (pivots cleanly on dial center)
                        Item {
                            anchors.fill: parent
                            rotation: (clkStage.now.hours + clkStage.now.minutes / 60.0) * 30.0

                            Rectangle {
                                width: 3
                                height: 70
                                radius: 1
                                color: clk.fgPrimary
                                x: parent.width / 2 - width / 2
                                y: parent.height / 2 - 58
                            }
                        }

                        // Minute hand (pivots cleanly on dial center)
                        Item {
                            anchors.fill: parent
                            rotation: (clkStage.now.minutes + clkStage.now.seconds / 60.0) * 6.0

                            Rectangle {
                                width: 2
                                height: 104
                                radius: 1
                                color: clk.fgPrimary
                                x: parent.width / 2 - width / 2
                                y: parent.height / 2 - 90
                            }
                        }

                        // Second hand (pivots cleanly on dial center)
                        Item {
                            anchors.fill: parent
                            rotation: clkStage.now.seconds * 6.0

                            Rectangle {
                                width: 1
                                height: 118
                                color: clk.accentColor
                                x: parent.width / 2 - width / 2
                                y: parent.height / 2 - 98
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 7; height: 7; radius: 4
                            color: clk.accentColor
                        }
                    }
                }

                // ── 4. TIMELINE (The Day as a Line, Time Sits Above Now) ──
                Component {
                    id: timelineComp
                    Item {
                        id: tl
                        width: Math.min(960, clkStage.width - 120)
                        height: 212
                        readonly property int mins: clkStage.now.dayMinutes
                        readonly property int remaining: 1440 - mins
                        readonly property real nowX: Math.round(width * mins / 1440)
                        readonly property int lineY: 136

                        Row {
                            id: tlTime
                            x: Math.max(0, Math.min(tl.width - width, tl.nowX - width / 2))
                            spacing: 8

                            Text {
                                id: tlDigits
                                text: clkStage.now.hh + ":" + clkStage.now.mm
                                color: clk.fgPrimary
                                font.family: clk.numFont
                                font.pixelSize: 72
                                font.weight: Font.Light
                            }
                            Text {
                                visible: clk.use12Hour
                                anchors.baseline: tlDigits.baseline
                                text: clkStage.now.ampm
                                color: clk.fgMuted
                                font.family: clk.numFont
                                font.pixelSize: 14
                            }
                        }

                        Repeater {
                            model: 25
                            delegate: Rectangle {
                                required property int index
                                readonly property bool major: index % 6 === 0
                                x: Math.round(tl.width * index / 24)
                                y: tl.lineY - height
                                width: 1
                                height: major ? 14 : 7
                                color: index * 60 <= tl.mins ? clk.accentColor : "#44FFFFFF"
                            }
                        }

                        Rectangle { y: tl.lineY; width: tl.width; height: 2; color: "#26FFFFFF" }
                        Rectangle { y: tl.lineY; width: tl.nowX; height: 2; color: clk.accentColor }
                        Rectangle { x: tl.nowX - 1; y: tl.lineY - 30; width: 2; height: 32; color: clk.fgPrimary }

                        Repeater {
                            model: clk.use12Hour ? ["12 AM", "6 AM", "12 PM", "6 PM", "12 AM"] : ["00", "06", "12", "18", "24"]
                            delegate: Text {
                                required property string modelData
                                required property int index
                                x: tl.width * index / 4 - width * index / 4
                                y: tl.lineY + 12
                                text: modelData
                                color: clk.fgMuted
                                font.family: clk.numFont
                                font.pixelSize: 12
                            }
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            text: clkStage.now.fullDate
                            color: clk.fgPrimary
                            font.family: clk.uiFont
                            font.pixelSize: 14
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            text: (tl.remaining >= 60 ? Math.floor(tl.remaining / 60) + "h " : "") + (tl.remaining % 60) + "m left today"
                            color: clk.fgMuted
                            font.family: clk.uiFont
                            font.pixelSize: 14
                        }
                    }
                }
            }
        }
    }
}
