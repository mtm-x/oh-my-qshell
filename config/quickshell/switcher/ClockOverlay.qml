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
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property color borderColor: "#1AFFFFFF"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)

    readonly property string uiFont: "Inter"
    readonly property string numFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property bool use12Hour: false
    property string clockStyle: "minimal" // minimal | stacked | flip | analog | editorial | orbit | word | folio

    signal openStylePicker()

    readonly property var styles: [
        { id: "minimal",   num: "01", name: "Minimal" },
        { id: "stacked",   num: "02", name: "Stacked" },
        { id: "flip",      num: "03", name: "Flip" },
        { id: "analog",    num: "04", name: "Analog" },
        { id: "editorial", num: "05", name: "Editorial" },
        { id: "orbit",     num: "06", name: "Orbit" },
        { id: "word",      num: "07", name: "Word" },
        { id: "folio",     num: "08", name: "Folio" }
    ]

    function wordClockLines(h24, m) {
        var hrs = ["TWELVE", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN"];
        var curH = hrs[h24 % 12];
        var nextH = hrs[(h24 + 1) % 12];
        var r = Math.round(m / 5) * 5;
        if (r === 60) return { line1: "IT IS", line2: nextH, line3: "O'CLOCK" };
        if (r === 0)  return { line1: "IT IS", line2: curH, line3: "O'CLOCK" };
        if (r === 5)  return { line1: "IT IS FIVE", line2: "PAST", line3: curH };
        if (r === 10) return { line1: "IT IS TEN", line2: "PAST", line3: curH };
        if (r === 15) return { line1: "IT IS QUARTER", line2: "PAST", line3: curH };
        if (r === 20) return { line1: "IT IS TWENTY", line2: "PAST", line3: curH };
        if (r === 25) return { line1: "IT IS TWENTY FIVE", line2: "PAST", line3: curH };
        if (r === 30) return { line1: "IT IS HALF", line2: "PAST", line3: curH };
        if (r === 35) return { line1: "IT IS TWENTY FIVE", line2: "TO", line3: nextH };
        if (r === 40) return { line1: "IT IS TWENTY", line2: "TO", line3: nextH };
        if (r === 45) return { line1: "IT IS QUARTER", line2: "TO", line3: nextH };
        if (r === 50) return { line1: "IT IS TEN", line2: "TO", line3: nextH };
        return { line1: "IT IS FIVE", line2: "TO", line3: nextH };
    }

    Process {
        id: initClockStyle
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/clock_style\" 2>/dev/null || echo minimal"]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                for (var i = 0; i < clk.styles.length; i++) {
                    if (clk.styles[i].id === s) {
                        clk.clockStyle = s;
                        break;
                    }
                }
            }
        }
    }

    Process {
        id: saveClockStyle
        running: false
    }

    function setStyle(id) {
        var valid = false;
        for (var i = 0; i < clk.styles.length; i++) {
            if (clk.styles[i].id === id) {
                valid = true;
                break;
            }
        }
        if (!valid) return;
        clk.clockStyle = id;
        saveClockStyle.running = false;
        saveClockStyle.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/clock_style\"",
            "sh", id
        ];
        saveClockStyle.running = true;
    }

    function stepStyle(delta) {
        var idx = 0;
        for (var i = 0; i < clk.styles.length; i++) {
            if (clk.styles[i].id === clk.clockStyle) {
                idx = i;
                break;
            }
        }
        var next = (idx + delta + clk.styles.length) % clk.styles.length;
        clk.setStyle(clk.styles[next].id);
    }

    function toggle() {
        clk.open = !clk.open;
    }

    function close() {
        clk.open = false;
    }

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
        var shortDays = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        var shortMonths = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        var dayProgress = (rawH * 3600 + d.getMinutes() * 60 + d.getSeconds()) / 86400.0;
        return {
            hh: hh,
            mm: mm,
            hm: hh + ":" + mm,
            sec: ss,
            ampm: suffix,
            hours: rawH % 12,
            minutes: d.getMinutes(),
            seconds: d.getSeconds(),
            dayNum: (d.getDate() < 10 ? "0" : "") + d.getDate(),
            weekdayFull: days[d.getDay()],
            monthYear: shortMonths[d.getMonth()] + " " + d.getFullYear(),
            weekdayUpper: shortDays[d.getDay()],
            shortDateUpper: shortMonths[d.getMonth()] + " " + (d.getDate() < 10 ? "0" : "") + d.getDate() + " · " + d.getFullYear(),
            date: days[d.getDay()] + " · " + months[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear(),
            dayProgress: dayProgress
        };
    }

    // 8-Style Floating Sculptural Timepiece (LazyLoaded = 0 KB idle RAM)
    LazyLoader {
        active: clk.open

        PanelWindow {
            id: clkWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-clock"
            WlrLayershell.keyboardFocus: clkWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: clkWin._focusReleased = true
            }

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
                    clockHost.scale = 1.0;
                }

                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: clk.close()
                Keys.onLeftPressed: clk.stepStyle(-1)
                Keys.onRightPressed: clk.stepStyle(1)
                Keys.onTabPressed: clk.stepStyle(1)
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Q || ev.key === Qt.Key_Space || ev.key === Qt.Key_Return) {
                        clk.close();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_H) {
                        clk.use12Hour = !clk.use12Hour;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_BracketLeft) {
                        clk.stepStyle(-1);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_BracketRight) {
                        clk.stepStyle(1);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_S) {
                        clk.close();
                        clk.openStylePicker();
                        ev.accepted = true;
                    } else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_8) {
                        var idx = ev.key - Qt.Key_1;
                        if (idx < clk.styles.length) clk.setStyle(clk.styles[idx].id);
                        ev.accepted = true;
                    }
                }

                // Scrim
                Rectangle {
                    anchors.fill: parent
                    color: "#68040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: clk.close()
                    }
                }

                Column {
                    id: clockHost
                    anchors.centerIn: parent
                    spacing: 14
                    scale: 0.94

                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }

                    // ── STYLE 01: MINIMAL (Clean Horizontal 96px) ──
                    Rectangle {
                        visible: clk.clockStyle === "minimal"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 520
                        height: 236
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        Rectangle {
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: clk.cardRadius; anchors.rightMargin: clk.cardRadius
                            height: 1; color: "#18FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 14

                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 12

                                Text {
                                    text: clkStage.now.hm
                                    color: "#f5f5f7"
                                    font.family: clk.numFont
                                    font.pixelSize: 96
                                    font.weight: Font.Bold
                                }

                                Column {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 16
                                    spacing: 4

                                    Text {
                                        text: clkStage.now.sec
                                        color: clk.accentColor
                                        opacity: 0.85
                                        font.family: clk.numFont
                                        font.pixelSize: 28
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        visible: clk.use12Hour
                                        text: clkStage.now.ampm
                                        color: "#71717a"
                                        font.family: clk.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: clkStage.now.date
                                color: "#8a8a93"
                                font.family: clk.uiFont
                                font.pixelSize: 15
                                font.weight: Font.Medium
                            }
                        }
                    }

                    // ── STYLE 02: STACKED (Architectural Vertical Poster) ──
                    Rectangle {
                        visible: clk.clockStyle === "stacked"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 312
                        height: 360
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        Rectangle {
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: clk.cardRadius; anchors.rightMargin: clk.cardRadius
                            height: 1; color: "#18FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.hh
                                color: "#f5f5f7"
                                font.family: clk.numFont
                                font.pixelSize: 112
                                font.weight: Font.Bold
                                lineHeight: 0.9
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.mm
                                color: clk.accentColor
                                font.family: clk.numFont
                                font.pixelSize: 112
                                font.weight: Font.Bold
                                lineHeight: 0.9
                            }

                            Item { width: 1; height: 14 }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clkStage.now.weekdayUpper
                                    color: clk.accentColor
                                    font.family: clk.numFont
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clkStage.now.shortDateUpper
                                    color: "#8a8a93"
                                    font.family: clk.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ":" + clkStage.now.sec
                                    color: "#6a6a74"
                                    font.family: clk.numFont
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }

                    // ── STYLE 03: FLIP (Mechanical Split-Flap Clock) ──
                    Rectangle {
                        visible: clk.clockStyle === "flip"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 544
                        height: 264
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        Rectangle {
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: clk.cardRadius; anchors.rightMargin: clk.cardRadius
                            height: 1; color: "#18FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 18

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 18

                                // Hours Split-Flap Tile
                                Rectangle {
                                    width: 210
                                    height: 162
                                    radius: clk.trayRadius
                                    color: clk.tonalBg
                                    border.width: 1
                                    border.color: "#1EFFFFFF"

                                    Text {
                                        anchors.centerIn: parent
                                        text: clkStage.now.hh
                                        color: clk.fgPrimary
                                        font.family: clk.numFont
                                        font.pixelSize: 104
                                        font.weight: Font.Bold
                                    }

                                    // Center mechanical split seam
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 3
                                        color: clk.surfaceBg
                                    }

                                    Text {
                                        visible: clk.use12Hour
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.margins: 12
                                        text: clkStage.now.ampm
                                        color: clk.accentColor
                                        font.family: clk.numFont
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                // Minutes Split-Flap Tile
                                Rectangle {
                                    width: 210
                                    height: 162
                                    radius: clk.trayRadius
                                    color: clk.tonalBg
                                    border.width: 1
                                    border.color: "#1EFFFFFF"

                                    Text {
                                        anchors.centerIn: parent
                                        text: clkStage.now.mm
                                        color: clk.fgPrimary
                                        font.family: clk.numFont
                                        font.pixelSize: 104
                                        font.weight: Font.Bold
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 3
                                        color: clk.surfaceBg
                                    }

                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.right: parent.right
                                        anchors.margins: 12
                                        text: clkStage.now.sec
                                        color: clk.accentColor
                                        font.family: clk.numFont
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.date
                                color: "#8a8a93"
                                font.family: clk.uiFont
                                font.pixelSize: 14
                                font.weight: Font.Medium
                            }
                        }
                    }

                    // ── STYLE 04: ANALOG (Braun / Dieter Rams Minimal Dial) ──
                    Rectangle {
                        visible: clk.clockStyle === "analog"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 332
                        height: 382
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 20

                            // Precision 256×256 Analog Dial
                            Rectangle {
                                id: dialFace
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 256
                                height: 256
                                radius: 128
                                color: clk.tonalBg
                                border.width: 1
                                border.color: "#1EFFFFFF"

                                // 12 Hour Ticks
                                Repeater {
                                    model: 12
                                    delegate: Item {
                                        anchors.fill: parent
                                        rotation: index * 30

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.topMargin: 12
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: (index % 3 === 0) ? 3 : 2
                                            height: (index % 3 === 0) ? 14 : 8
                                            radius: 1
                                            color: (index % 3 === 0) ? "#e4e4e7" : "#4a4a54"
                                        }
                                    }
                                }

                                // Hour Hand
                                Item {
                                    anchors.fill: parent
                                    rotation: (clkStage.now.hours * 30) + (clkStage.now.minutes * 0.5)
                                    Behavior on rotation { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 64
                                        width: 5
                                        height: 68
                                        radius: 2
                                        color: "#f5f5f7"
                                    }
                                }

                                // Minute Hand
                                Item {
                                    anchors.fill: parent
                                    rotation: (clkStage.now.minutes * 6) + (clkStage.now.seconds * 0.1)
                                    Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 34
                                        width: 3
                                        height: 98
                                        radius: 2
                                        color: "#d4d4d8"
                                    }
                                }

                                // Second Hand (Theme Accent)
                                Item {
                                    anchors.fill: parent
                                    rotation: clkStage.now.seconds * 6

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 26
                                        width: 2
                                        height: 118
                                        radius: 1
                                        color: clk.accentColor
                                    }
                                }

                                // Center Pivot Pin
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 10
                                    height: 10
                                    radius: 5
                                    color: clk.accentColor
                                    border.width: 2
                                    border.color: "#111116"
                                }
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 10

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clkStage.now.hm
                                    color: "#f5f5f7"
                                    font.family: clk.numFont
                                    font.pixelSize: 15
                                    font.bold: true
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clkStage.now.weekdayUpper + " · " + clkStage.now.shortDateUpper
                                    color: "#8a8a93"
                                    font.family: clk.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }

                    // ── STYLE 05: EDITORIAL (Wide Typographic Bar + Day Progress) ──
                    Rectangle {
                        visible: clk.clockStyle === "editorial"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 620
                        height: 184
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        Rectangle {
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: clk.cardRadius; anchors.rightMargin: clk.cardRadius
                            height: 1; color: "#18FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 26
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: clkStage.now.weekdayUpper + "  ·  " + clkStage.now.shortDateUpper
                                    color: "#8a8a93"
                                    font.family: clk.numFont
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: Math.round(clkStage.now.dayProgress * 100) + "% OF DAY"
                                    color: clk.accentColor
                                    font.family: clk.numFont
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            Row {
                                spacing: 8

                                Text {
                                    anchors.baseline: edHm.baseline
                                    id: edHm
                                    text: clkStage.now.hm
                                    color: "#f5f5f7"
                                    font.family: clk.numFont
                                    font.pixelSize: 74
                                    font.weight: Font.Bold
                                }

                                Text {
                                    anchors.baseline: edHm.baseline
                                    text: ":" + clkStage.now.sec
                                    color: clk.accentColor
                                    font.family: clk.numFont
                                    font.pixelSize: 38
                                    font.weight: Font.Medium
                                }

                                Text {
                                    visible: clk.use12Hour
                                    anchors.baseline: edHm.baseline
                                    text: " " + clkStage.now.ampm
                                    color: "#71717a"
                                    font.family: clk.uiFont
                                    font.pixelSize: 16
                                    font.bold: true
                                }
                            }

                            // Subtle live day-progress hairline bar
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 3
                                radius: 2
                                color: "#1CFFFFFF"

                                Rectangle {
                                    width: Math.round(parent.width * clkStage.now.dayProgress)
                                    height: parent.height
                                    radius: 2
                                    color: clk.accentColor
                                }
                            }
                        }
                    }

                    // ── STYLE 06: ORBIT (Chronograph Ring Sweep + Tabular Center) ──
                    Rectangle {
                        visible: clk.clockStyle === "orbit"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 340
                        height: 340
                        radius: 170
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        Canvas {
                            id: orbitCanvas
                            anchors.fill: parent
                            property int secVal: clkStage.now.seconds
                            property color ringColor: clk.accentColor
                            onSecValChanged: requestPaint()
                            onRingColorChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                var cx = width / 2;
                                var cy = height / 2;
                                var r = 142;

                                // Subtle full track
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                ctx.strokeStyle = "rgba(255,255,255,0.09)";
                                ctx.lineWidth = 4;
                                ctx.stroke();

                                // Live seconds orbital arc
                                var frac = Math.max(0.015, secVal / 60.0);
                                var startA = -Math.PI / 2;
                                var endA = startA + frac * Math.PI * 2;
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, startA, endA);
                                ctx.strokeStyle = ringColor;
                                ctx.lineWidth = 4;
                                ctx.lineCap = "round";
                                ctx.stroke();

                                // Leading orb dot
                                var dx = cx + Math.cos(endA) * r;
                                var dy = cy + Math.sin(endA) * r;
                                ctx.beginPath();
                                ctx.arc(dx, dy, 5, 0, Math.PI * 2);
                                ctx.fillStyle = ringColor;
                                ctx.fill();
                            }
                        }

                        // 4 subtle cardinal ticks
                        Repeater {
                            model: 4
                            delegate: Item {
                                anchors.fill: parent
                                rotation: index * 90
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.topMargin: 12
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 2; height: 7; radius: 1
                                    color: "#44FFFFFF"
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.weekdayUpper
                                color: clk.accentColor
                                font.family: clk.numFont
                                font.pixelSize: 11
                                font.bold: true
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.hm
                                color: "#f5f5f7"
                                font.family: clk.numFont
                                font.pixelSize: 64
                                font.bold: true
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: clkStage.now.shortDateUpper + "  ·  :" + clkStage.now.sec + (clk.use12Hour ? (" " + clkStage.now.ampm) : "")
                                color: "#8a8a93"
                                font.family: clk.numFont
                                font.pixelSize: 12
                            }
                        }
                    }

                    // ── STYLE 07: WORD (Swiss Typographic QLOCKTWO Word-Clock) ──
                    Rectangle {
                        visible: clk.clockStyle === "word"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 520
                        height: 276
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        Rectangle {
                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: clk.cardRadius; anchors.rightMargin: clk.cardRadius
                            height: 1; color: "#18FFFFFF"
                        }

                        readonly property var wLines: clk.wordClockLines(clkStage.now.hours, clkStage.now.minutes)

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 64
                            spacing: 12

                            Text {
                                text: parent.parent.wLines.line1
                                color: "#787882"
                                font.family: clk.uiFont
                                font.pixelSize: 22
                                font.weight: Font.Medium
                                font.letterSpacing: 3
                            }

                            Text {
                                text: parent.parent.wLines.line2
                                color: clk.accentColor
                                font.family: clk.uiFont
                                font.pixelSize: 42
                                font.weight: Font.Bold
                                font.letterSpacing: 4
                            }

                            Text {
                                text: parent.parent.wLines.line3
                                color: "#f5f5f7"
                                font.family: clk.uiFont
                                font.pixelSize: 42
                                font.weight: Font.Bold
                                font.letterSpacing: 4
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "#1AFFFFFF"
                            }

                            Row {
                                spacing: 14

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clkStage.now.hm + ":" + clkStage.now.sec + (clk.use12Hour ? (" " + clkStage.now.ampm) : "")
                                    color: clk.accentColor
                                    font.family: clk.numFont
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: clkStage.now.weekdayUpper + " · " + clkStage.now.shortDateUpper
                                    color: "#7a7a84"
                                    font.family: clk.numFont
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }

                    // ── STYLE 08: FOLIO (Asymmetric Timepiece + Desk Day Stamp) ──
                    Rectangle {
                        visible: clk.clockStyle === "folio"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 556
                        height: 224
                        radius: clk.cardRadius
                        color: clk.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: clk.cardRadius
                            anchors.rightMargin: clk.cardRadius
                            height: 1
                            color: "#18FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: clk.use12Hour = !clk.use12Hour
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            // Left Pane: Large Tabular Time + Seconds + Day Progress Hairline
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 32
                                    anchors.rightMargin: 28
                                    anchors.topMargin: 28
                                    anchors.bottomMargin: 28
                                    spacing: 14

                                    Item { Layout.fillHeight: true }

                                    Row {
                                        spacing: 10

                                        Text {
                                            id: folioHm
                                            text: clkStage.now.hm
                                            color: "#f5f5f7"
                                            font.family: clk.numFont
                                            font.pixelSize: 82
                                            font.weight: Font.Bold
                                        }

                                        Column {
                                            anchors.bottom: folioHm.bottom
                                            anchors.bottomMargin: 14
                                            spacing: 4

                                            Text {
                                                text: ":" + clkStage.now.sec
                                                color: clk.accentColor
                                                font.family: clk.numFont
                                                font.pixelSize: 24
                                                font.weight: Font.Medium
                                            }

                                            Text {
                                                visible: clk.use12Hour
                                                text: clkStage.now.ampm
                                                color: "#7a7a84"
                                                font.family: clk.uiFont
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 3
                                        radius: 2
                                        color: "#1CFFFFFF"

                                        Rectangle {
                                            width: Math.round(parent.width * clkStage.now.dayProgress)
                                            height: parent.height
                                            radius: 2
                                            color: clk.accentColor
                                        }
                                    }

                                    Item { Layout.fillHeight: true }
                                }
                            }

                            // Vertical hairline divider
                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                Layout.topMargin: 26
                                Layout.bottomMargin: 26
                                color: "#1AFFFFFF"
                            }

                            // Right Pane: Sculptural Desk Day Stamp
                            Item {
                                Layout.preferredWidth: 168
                                Layout.fillHeight: true

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: clkStage.now.dayNum
                                        color: clk.accentColor
                                        font.family: clk.numFont
                                        font.pixelSize: 66
                                        font.weight: Font.Bold
                                        lineHeight: 0.92
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: clkStage.now.weekdayFull
                                        color: "#d4d4d8"
                                        font.family: clk.uiFont
                                        font.pixelSize: 14
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: clkStage.now.monthYear
                                        color: "#7a7a84"
                                        font.family: clk.numFont
                                        font.pixelSize: 11
                                        font.bold: true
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
