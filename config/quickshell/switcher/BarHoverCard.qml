import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Item {
    id: hc

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#24FFFFFF"
    property int panelRadius: 12

    signal hoveredOpened()

    // Hover state machine (0 KB idle RAM)
    property bool mounted: false
    property bool closing: false
    property bool barHovered: false
    property bool popupHovered: false
    property bool dragging: false

    property string mode: "clock"        // "clock" | "audio" | "battery" | "wifi"
    property string pendingMode: "clock"
    property var targetScreen: null
    property int anchorX: 960
    property int anchorY: 44
    property bool sideMode: false

    property int monthOffset: 0
    property date now: new Date()

    // Live system telemetry (probed only when mounted)
    property string batWatts: "—"
    property string batHealth: "—"
    property string batExtraLabel: "Cycles"
    property string batExtraVal: "—"
    property string powerProfile: ""
    property string netIp: "—"
    property string netRate: "—"
    property string netSsid: ""
    property string netBand: ""

    readonly property int bridgeTop: 10
    readonly property int bridgeLeft: 12
    readonly property int padX: 8

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : Math.min(panelRadius + 4, 18)

    readonly property int cardWidth: {
        if (mode === "clock") return 322;
        if (mode === "audio") return 352;
        if (mode === "battery") return 346;
        return 336;
    }

    readonly property color surfaceBase: {
        if (themeId === "sumi-ink") return "#F408080B";
        if (themeId === "kintsugi") return "#F40B0B10";
        if (themeId === "nordic") return "#F40E131B";
        if (themeId === "matcha") return "#F5090C0A";
        if (themeId === "terracotta") return "#F50A0807";
        if (themeId === "yozakura") return "#F40E0A10";
        return "#F40A0A0E";
    }

    readonly property color stageTint: {
        if (themeId === "sumi-ink") return "#FF0C0C10";
        if (themeId === "kintsugi") return "#FF0F0F17";
        if (themeId === "nordic") return "#FF121823";
        if (themeId === "matcha") return "#FF0E1310";
        if (themeId === "terracotta") return "#FF100C0A";
        if (themeId === "yozakura") return "#FF130D17";
        return "#FF0E0E13";
    }

    readonly property color textPrimary: {
        if (themeId === "kintsugi") return "#f0eef7";
        if (themeId === "nordic") return "#ebf1f8";
        if (themeId === "matcha") return "#f1efe6";
        if (themeId === "terracotta") return "#f5ede4";
        if (themeId === "yozakura") return "#f8f1f5";
        return "#f4f1ea";
    }

    readonly property color textSub: {
        if (themeId === "kintsugi") return "#c3bfd2";
        if (themeId === "nordic") return "#b7c7dc";
        if (themeId === "matcha") return "#b9c0b4";
        if (themeId === "terracotta") return "#bfaea0";
        if (themeId === "yozakura") return "#d0beca";
        return "#c6c1b8";
    }

    readonly property color textMuted: {
        if (themeId === "kintsugi") return "#7e798f";
        if (themeId === "nordic") return "#75889e";
        if (themeId === "matcha") return "#6e786b";
        if (themeId === "terracotta") return "#75665b";
        if (themeId === "yozakura") return "#927c8b";
        return "#7d7973";
    }

    readonly property color ruleColor: "#14FFFFFF"

    // PipeWire default sink
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property int volPct: (defaultSink && defaultSink.audio) ? Math.round(defaultSink.audio.volume * 100) : 0
    readonly property bool volMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false

    // UPower battery
    readonly property var bat: UPower.displayDevice
    readonly property int batPct: (bat && bat.ready) ? Math.round(bat.percentage * 100) : -1
    readonly property bool batCharging: (bat && bat.ready) ? !UPower.onBattery : false
    readonly property bool batFull: batCharging && batPct >= 98

    readonly property string batEtaText: {
        if (!bat || !bat.ready) return "";
        if (batFull) return "Fully charged";
        var sec = batCharging ? bat.timeToFull : bat.timeToEmpty;
        if (!sec || isNaN(sec) || sec < 60 || sec > 172800)
            return batCharging ? "AC connected" : "On battery";
        var mins = Math.round(sec / 60);
        var h = Math.floor(mins / 60);
        var m = mins % 60;
        var span = h > 0 ? (h + "h " + m + "m") : (m + "m");
        return batCharging ? (span + " to full") : (span + " left");
    }

    // Live Networking
    readonly property var liveNet: {
        var devs = Networking.devices ? Networking.devices.values : [];
        var wifiDev = null;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (!d) continue;
            if (d.type === DeviceType.Wired && d.connected)
                return { kind: "wired", connected: true, ssid: "Ethernet", signal: 100 };
            if (d.type === DeviceType.Wifi)
                wifiDev = d;
        }
        if (wifiDev && Networking.wifiEnabled && wifiDev.connected) {
            var nets = wifiDev.networks ? wifiDev.networks.values : [];
            var ssid = "";
            var pct = 0;
            for (var j = 0; j < nets.length; j++) {
                if (nets[j] && nets[j].connected) {
                    ssid = nets[j].name || "";
                    var s = nets[j].signalStrength;
                    pct = (s <= 1.0) ? Math.round(s * 100) : Math.round(s);
                    break;
                }
            }
            return { kind: "wifi", connected: true, ssid: ssid || hc.netSsid || "Wi-Fi", signal: pct };
        }
        if (!Networking.wifiEnabled)
            return { kind: "off", connected: false, ssid: "Wi-Fi off", signal: 0 };
        return { kind: "disconnected", connected: false, ssid: "Disconnected", signal: 0 };
    }

    readonly property int clampedLeft: {
        var sw = (hc.targetScreen && hc.targetScreen.width > 0) ? hc.targetScreen.width : 1920;
        if (hc.sideMode) {
            return Math.max(4, Math.min(sw - hc.cardWidth - hc.bridgeLeft - 10, hc.anchorX));
        }
        var totalW = hc.cardWidth + hc.padX * 2;
        var desired = hc.anchorX - Math.round(totalW / 2);
        return Math.max(8, Math.min(sw - totalW - 8, desired));
    }

    readonly property int clampedTop: {
        var sh = (hc.targetScreen && hc.targetScreen.height > 0) ? hc.targetScreen.height : 1080;
        if (hc.sideMode) {
            return Math.max(12, Math.min(sh - 240, hc.anchorY));
        }
        return hc.anchorY;
    }

    function enterItem(kind, scr, ax, ay, isSide) {
        hc.barHovered = true;
        hc.pendingMode = kind;
        if (scr) hc.targetScreen = scr;
        hc.sideMode = !!isSide;
        if (ax >= 0) hc.anchorX = ax;
        if (ay >= 0) hc.anchorY = ay;

        closeTimer.stop();
        unloadTimer.stop();

        if (hc.mounted) {
            hc.closing = false;
            if (hc.mode !== kind) {
                hc.mode = kind;
                hc.monthOffset = 0;
                hc.now = new Date();
                hc.refreshTelemetry(kind);
            }
            return;
        }
        openTimer.restart();
    }

    function leaveItem() {
        hc.barHovered = false;
        openTimer.stop();
        if (hc.mounted && !hc.popupHovered && !hc.dragging)
            closeTimer.restart();
    }

    function closeNow() {
        openTimer.stop();
        closeTimer.stop();
        hc.barHovered = false;
        hc.popupHovered = false;
        hc.dragging = false;
        if (hc.mounted) {
            hc.closing = true;
            unloadTimer.restart();
        }
    }

    onThemeIdChanged: closeNow()

    Timer {
        id: openTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (hc.barHovered) {
                hc.mode = hc.pendingMode;
                hc.monthOffset = 0;
                hc.now = new Date();
                hc.closing = false;
                hc.mounted = true;
                hc.hoveredOpened();
                hc.refreshTelemetry(hc.mode);
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 240
        repeat: false
        onTriggered: {
            if (!hc.barHovered && !hc.popupHovered && !hc.dragging) {
                hc.closing = true;
                unloadTimer.restart();
            }
        }
    }

    Timer {
        id: unloadTimer
        interval: 170
        repeat: false
        onTriggered: {
            if (hc.closing) {
                hc.mounted = false;
                hc.closing = false;
            }
        }
    }

    Timer {
        interval: 3500
        running: hc.mounted && (hc.mode === "battery" || hc.mode === "wifi")
        repeat: true
        onTriggered: hc.refreshTelemetry(hc.mode)
    }

    function refreshTelemetry(kind) {
        if (kind === "battery") {
            batProc.running = false;
            batProc.running = true;
        } else if (kind === "wifi") {
            netProc.running = false;
            netProc.running = true;
        }
    }

    function setPowerProfile(prof) {
        hc.powerProfile = prof;
        profileSetProc.running = false;
        profileSetProc.command = ["powerprofilesctl", "set", prof];
        profileSetProc.running = true;
    }

    function setVol(frac) {
        if (!hc.defaultSink || !hc.defaultSink.audio) return;
        hc.defaultSink.audio.muted = false;
        hc.defaultSink.audio.volume = Math.max(0.0, Math.min(1.5, frac));
    }

    function toggleMute() {
        if (!hc.defaultSink || !hc.defaultSink.audio) return;
        hc.defaultSink.audio.muted = !hc.defaultSink.audio.muted;
    }

    function cleanSinkName(node) {
        if (!node) return "No Output";
        var props = node.properties || {};
        var s = node.description || props["node.description"] || node.nickname || props["node.nick"] || node.name || "Audio Device";
        var prefixes = [
            "Radeon High Definition Audio Controller ",
            "Ryzen HD Audio Controller ",
            "Built-in Audio ",
            "HD-Audio Generic "
        ];
        for (var i = 0; i < prefixes.length; i++) {
            if (s.indexOf(prefixes[i]) === 0) s = s.slice(prefixes[i].length);
        }
        s = s.replace(/ \(Stereo\)$/, "").replace(/ Output$/, "").replace(/ Analog Stereo$/, "").replace(/ Mono$/, "");
        var hdmiMatch = s.match(/^HDMI \/ DisplayPort (\d+)(?: Output)?(?:\s*\[(.+)\])?$/);
        if (hdmiMatch) s = "HDMI " + hdmiMatch[1] + (hdmiMatch[2] ? (" · " + hdmiMatch[2]) : "");
        if (s === "Speaker") s = "Laptop Speaker";
        return s.trim() !== "" ? s.trim() : "Audio Output";
    }

    function sinkKind(node) {
        if (!node) return "";
        var props = node.properties || {};
        var bus = String(props["device.bus"] || "").toLowerCase();
        var name = String(node.name || "").toLowerCase();
        var desc = String(node.description || "").toLowerCase();
        if (bus === "bluetooth" || name.indexOf("bluez") !== -1) return "Bluetooth";
        if (bus === "usb" || name.indexOf("usb") !== -1) return "USB";
        if (name.indexOf("hdmi") !== -1 || desc.indexOf("hdmi") !== -1 || desc.indexOf("displayport") !== -1) return "Display";
        return "Built-in";
    }

    function calendarData() {
        var base = new Date(hc.now.getFullYear(), hc.now.getMonth() + hc.monthOffset, 1);
        var year = base.getFullYear();
        var month = base.getMonth();
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var firstDow = (base.getDay() + 6) % 7;
        var daysInMonth = new Date(year, month + 1, 0).getDate();
        var daysInPrev = new Date(year, month, 0).getDate();
        var todayY = hc.now.getFullYear();
        var todayM = hc.now.getMonth();
        var todayD = hc.now.getDate();

        var cells = [];
        for (var i = firstDow - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, cur: false, today: false, wknd: false });
        }
        for (var d = 1; d <= daysInMonth; d++) {
            var col = (firstDow + d - 1) % 7;
            cells.push({
                day: d,
                cur: true,
                today: (year === todayY && month === todayM && d === todayD),
                wknd: (col >= 5)
            });
        }
        var nextD = 1;
        while (cells.length < 42) {
            cells.push({ day: nextD++, cur: false, today: false, wknd: false });
        }
        return {
            monthName: months[month],
            yearStr: String(year),
            weekday: days[hc.now.getDay()],
            dayStr: (todayD < 10 ? "0" : "") + todayD,
            cells: cells
        };
    }

    function signalQuality(pct) {
        if (pct >= 80) return "Excellent";
        if (pct >= 60) return "Good";
        if (pct >= 35) return "Fair";
        return "Weak";
    }

    Process {
        id: batProc
        running: false
        command: ["sh", "-c", "python3 -c 'import os,subprocess\nbase=\"/sys/class/power_supply/BAT0\"\ndef rd(k):\n p=os.path.join(base,k)\n return open(p).read().strip() if os.path.isfile(p) else \"\"\npw=rd(\"power_now\"); ef=rd(\"energy_full\"); ed=rd(\"energy_full_design\"); cy=rd(\"cycle_count\"); vn=rd(\"voltage_now\")\nw=f\"{int(pw)/1e6:.1f} W\" if pw.isdigit() and int(pw)>0 else \"—\"\nh=f\"{round(int(ef)*100/int(ed))}%\" if ef.isdigit() and ed.isdigit() and int(ed)>0 else \"—\"\nif cy.isdigit() and int(cy)>0:\n ex=f\"Cycles|{cy}\"\nelif vn.isdigit() and int(vn)>0:\n ex=f\"Voltage|{int(vn)/1e6:.1f} V\"\nelse:\n ex=\"Cycles|—\"\nprof=\"\"\ntry:\n r=subprocess.run([\"powerprofilesctl\",\"get\"],capture_output=True,text=True,timeout=1)\n if r.returncode==0: prof=r.stdout.strip()\nexcept Exception: pass\nprint(f\"{w}\\t{h}\\t{ex}\\t{prof}\")'"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split("\t");
                if (parts.length >= 3) {
                    hc.batWatts = parts[0] || "—";
                    hc.batHealth = parts[1] || "—";
                    var ex = (parts[2] || "Cycles|—").split("|");
                    hc.batExtraLabel = ex[0] || "Cycles";
                    hc.batExtraVal = ex[1] || "—";
                    hc.powerProfile = parts.length >= 4 ? (parts[3] || "") : "";
                }
            }
        }
    }

    Process { id: profileSetProc; running: false }

    Process {
        id: netProc
        running: false
        command: ["sh", "-c", "python3 -c 'import subprocess,re\nip=\"—\"; rate=\"—\"; ssid=\"\"; band=\"\"\ntry:\n r=subprocess.run([\"nmcli\",\"-t\",\"-f\",\"ACTIVE,SSID,FREQ,RATE\",\"dev\",\"wifi\"],capture_output=True,text=True,timeout=1.5)\n for l in r.stdout.splitlines():\n  if l.startswith(\"yes:\"):\n   p=l.split(\":\")\n   ssid=p[1] if len(p)>1 else \"\"\n   fr=p[2] if len(p)>2 else \"\"\n   rt=p[3] if len(p)>3 else \"\"\n   m=re.search(r\"(\\d+)\",fr)\n   if m:\n    mhz=int(m.group(1))\n    band=\"6 GHz\" if mhz>=5900 else (\"5 GHz\" if mhz>=4900 else \"2.4 GHz\")\n   rate=rt.strip() or \"—\"\n   break\nexcept Exception: pass\ntry:\n r=subprocess.run([\"ip\",\"-4\",\"-o\",\"addr\",\"show\",\"scope\",\"global\"],capture_output=True,text=True,timeout=1)\n for l in r.stdout.splitlines():\n  m=re.search(r\"inet (\\d+\\.\\d+\\.\\d+\\.\\d+)\",l)\n  if m:\n   ip=m.group(1); break\nexcept Exception: pass\nprint(f\"{ip}\\t{rate}\\t{ssid}\\t{band}\")'"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split("\t");
                if (parts.length >= 2) {
                    hc.netIp = parts[0] || "—";
                    hc.netRate = parts[1] || "—";
                    hc.netSsid = parts.length >= 3 ? (parts[2] || "") : "";
                    hc.netBand = parts.length >= 4 ? (parts[3] || "") : "";
                }
            }
        }
    }

    // ── ZERO-RAM LAZYLOADED SPLIT-STAGE HARDWARE POPOVER ──
    LazyLoader {
        active: hc.mounted

        PanelWindow {
            id: popWin
            screen: hc.targetScreen

            WlrLayershell.namespace: "quickshell-media"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                left: true
            }
            margins {
                top: hc.clampedTop
                left: hc.clampedLeft
            }

            readonly property int deckH: {
                if (hc.mode === "clock") return 194;
                if (hc.mode === "audio") return Math.max(146, Math.ceil(audioRight.implicitHeight) + 28);
                if (hc.mode === "battery") return hc.powerProfile !== "" ? 156 : 124;
                return hc.liveNet.connected ? 136 : 104;
            }

            implicitWidth: hc.cardWidth + (hc.sideMode ? (hc.bridgeLeft + 8) : (hc.padX * 2))
            implicitHeight: deckH + (hc.sideMode ? 16 : (hc.bridgeTop + 14))

            Item {
                anchors.fill: parent

                HoverHandler {
                    onHoveredChanged: {
                        hc.popupHovered = hovered;
                        if (hovered) {
                            closeTimer.stop();
                            unloadTimer.stop();
                            hc.closing = false;
                        } else if (!hc.barHovered && !hc.dragging) {
                            closeTimer.restart();
                        }
                    }
                }

                Rectangle {
                    id: card
                    property bool entered: false
                    x: hc.sideMode ? (hc.closing ? (hc.bridgeLeft - 8) : (entered ? hc.bridgeLeft : (hc.bridgeLeft - 12))) : hc.padX
                    y: hc.sideMode ? 4 : (hc.closing ? (hc.bridgeTop - 8) : (entered ? hc.bridgeTop : (hc.bridgeTop - 12)))
                    width: hc.cardWidth
                    height: popWin.deckH
                    radius: hc.cardRadius
                    color: hc.surfaceBase
                    border.width: 1
                    border.color: hc.borderColor
                    clip: true

                    opacity: hc.closing ? 0.0 : (entered ? 1.0 : 0.0)
                    scale: hc.closing ? 0.96 : (entered ? 1.0 : 0.95)
                    transformOrigin: hc.sideMode ? Item.Left : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: hc.closing ? 130 : 175; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 185; easing.type: Easing.OutExpo } }
                    Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                    Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }

                    // =====================================================
                    // 1. PURE CALENDAR FOLIO (No clock, no footer chrome)
                    // =====================================================
                    Item {
                        id: calView
                        visible: hc.mode === "clock"
                        anchors.fill: parent
                        readonly property var cal: hc.calendarData()

                        // Left Date Monolith (96px)
                        Rectangle {
                            id: calLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 96
                            color: hc.stageTint

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 14
                                spacing: 2

                                Text {
                                    text: calView.cal.dayStr
                                    color: hc.monthOffset === 0 ? hc.accentColor : hc.textPrimary
                                    font.family: "Georgia"
                                    font.pixelSize: 40
                                    font.bold: true
                                    lineHeight: 0.92

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: hc.monthOffset !== 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: hc.monthOffset = 0
                                    }
                                }

                                Text {
                                    text: calView.cal.weekday
                                    color: hc.textPrimary
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: calView.cal.monthName.slice(0, 3) + " " + calView.cal.yearStr
                                    color: hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }
                            }

                            // Quiet month stepper anchored bottom-left
                            Row {
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 12
                                anchors.bottomMargin: 12
                                spacing: 6

                                Rectangle {
                                    width: 24; height: 22; radius: 5
                                    color: prevMoMa.containsMouse ? "#1EFFFFFF" : "transparent"
                                    border.width: 1; border.color: hc.ruleColor
                                    Text {
                                        anchors.centerIn: parent; text: "‹"
                                        color: hc.textSub; font.family: "Inter"; font.pixelSize: 14
                                    }
                                    MouseArea {
                                        id: prevMoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.monthOffset -= 1
                                    }
                                }

                                Rectangle {
                                    width: 24; height: 22; radius: 5
                                    color: nextMoMa.containsMouse ? "#1EFFFFFF" : "transparent"
                                    border.width: 1; border.color: hc.ruleColor
                                    Text {
                                        anchors.centerIn: parent; text: "›"
                                        color: hc.textSub; font.family: "Inter"; font.pixelSize: 14
                                    }
                                    MouseArea {
                                        id: nextMoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.monthOffset += 1
                                    }
                                }
                            }
                        }

                        // Vertical hairline
                        Rectangle {
                            anchors.left: calLeft.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 1
                            color: hc.ruleColor
                        }

                        // Right Crisp Day Matrix
                        Column {
                            anchors.left: calLeft.right
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 13
                            anchors.rightMargin: 12
                            spacing: 5

                            // Weekday letters
                            Grid {
                                width: parent.width
                                columns: 7
                                columnSpacing: 2

                                Repeater {
                                    model: ["M", "T", "W", "T", "F", "S", "S"]
                                    delegate: Item {
                                        required property string modelData
                                        required property int index
                                        width: Math.floor((parent.width - 12) / 7)
                                        height: 16
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: index >= 5 ? hc.accentColor : hc.textMuted
                                            opacity: index >= 5 ? 0.78 : 0.9
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                    }
                                }
                            }

                            // 6x7 day cells
                            Grid {
                                width: parent.width
                                columns: 7
                                columnSpacing: 2
                                rowSpacing: 2

                                Repeater {
                                    model: calView.cal.cells
                                    delegate: Rectangle {
                                        id: dCell
                                        required property var modelData
                                        width: Math.floor((parent.width - 12) / 7)
                                        height: 23
                                        radius: 6
                                        color: modelData.today ? hc.accentColor : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: String(dCell.modelData.day)
                                            color: dCell.modelData.today
                                                ? hc.fgOnAccent
                                                : (dCell.modelData.cur ? (dCell.modelData.wknd ? hc.textSub : hc.textPrimary) : hc.textMuted)
                                            opacity: (dCell.modelData.cur || dCell.modelData.today) ? 1.0 : 0.24
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: dCell.modelData.today
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 2. SPEAKER — ROTARY ARC DIAL + 24-BAR GAIN LADDER
                    // =====================================================
                    Item {
                        id: audioView
                        visible: hc.mode === "audio"
                        anchors.fill: parent

                        readonly property var allNodes: Pipewire.nodes ? Pipewire.nodes.values : []
                        readonly property var sinks: {
                            var out = [];
                            for (var i = 0; i < allNodes.length; i++) {
                                var n = allNodes[i];
                                if (n && n.audio && n.type === PwNodeType.AudioSink)
                                    out.push(n);
                            }
                            var actId = hc.defaultSink ? hc.defaultSink.id : -1;
                            out.sort(function(a, b) {
                                if (a.id === actId) return -1;
                                if (b.id === actId) return 1;
                                return hc.cleanSinkName(a).localeCompare(hc.cleanSinkName(b));
                            });
                            return out.slice(0, 3);
                        }

                        // Left Hardware Rotary Dial Stage (118px)
                        Rectangle {
                            id: audioLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 118
                            color: hc.stageTint

                            Canvas {
                                id: volCanvas
                                anchors.centerIn: parent
                                width: 94
                                height: 94
                                antialiasing: true

                                property real frac: Math.max(0, Math.min(1, hc.volPct / 150.0))
                                property bool muted: hc.volMuted
                                property color colAccent: hc.accentColor
                                onFracChanged: requestPaint()
                                onMutedChanged: requestPaint()
                                onColAccentChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    var cx = width / 2, cy = height / 2;
                                    var r = 37;
                                    var startA = Math.PI * 0.75;
                                    var sweep = Math.PI * 1.5;

                                    // Subtle outer tick marks (19 hardware ticks)
                                    for (var i = 0; i <= 18; i++) {
                                        var a = startA + sweep * (i / 18.0);
                                        var major = (i === 0 || i === 12 || i === 18); // 0%, 100%, 150%
                                        var r0 = r + (major ? 5 : 6);
                                        var r1 = r + 9;
                                        ctx.beginPath();
                                        ctx.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0);
                                        ctx.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1);
                                        ctx.lineWidth = major ? 1.5 : 1;
                                        ctx.strokeStyle = major ? "rgba(255,255,255,0.28)" : "rgba(255,255,255,0.10)";
                                        ctx.stroke();
                                    }

                                    // Background arc
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, startA, startA + sweep, false);
                                    ctx.lineWidth = 4;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = "rgba(255,255,255,0.10)";
                                    ctx.stroke();

                                    // Active filled arc
                                    if (frac > 0.004) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, startA, startA + sweep * frac, false);
                                        ctx.lineWidth = 4;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = muted ? "#d9534f" : String(colAccent);
                                        ctx.stroke();
                                    }
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 2
                                spacing: 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: hc.volMuted ? "󰝟" : String(hc.volPct)
                                    color: hc.volMuted ? "#e05550" : hc.textPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: hc.volMuted ? 20 : 21
                                    font.bold: true
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: hc.volMuted ? "MUTED" : "VOL %"
                                    color: hc.volMuted ? "#e05550" : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 8
                                    font.letterSpacing: 0.8
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hc.toggleMute()
                                onWheel: function(w) {
                                    hc.setVol((hc.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: audioLeft.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 1
                            color: hc.ruleColor
                        }

                        // Right Control Deck
                        ColumnLayout {
                            id: audioRight
                            anchors.left: audioLeft.right
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 15
                            anchors.rightMargin: 15
                            spacing: 11

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.cleanSinkName(hc.defaultSink)
                                    color: hc.textPrimary
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: hc.sinkKind(hc.defaultSink) + (hc.volPct > 100 ? " · Boosted" : "")
                                    color: hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }

                            // 24-Bar Sculpted Hardware Gain Ladder (Interactive Scrubber, 0-150%)
                            Item {
                                id: gainLadder
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34

                                Row {
                                    anchors.fill: parent
                                    spacing: 3

                                    Repeater {
                                        model: 24
                                        delegate: Item {
                                            required property int index
                                            readonly property real norm: (index + 1) / 24.0
                                            readonly property real curFrac: Math.max(0, Math.min(1, hc.volPct / 150.0))
                                            readonly property bool lit: !hc.volMuted && curFrac >= (norm - 0.025)
                                            readonly property bool isUnity: index === 15 // ~100% mark
                                            width: Math.max(3, Math.floor((gainLadder.width - 23 * 3) / 24))
                                            height: gainLadder.height

                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: parent.width
                                                height: Math.round(7 + (parent.height - 9) * (0.28 + 0.72 * parent.norm))
                                                radius: 1.5
                                                color: parent.lit
                                                    ? (parent.index > 15 ? "#e5a055" : hc.accentColor)
                                                    : (parent.isUnity ? "#34FFFFFF" : "#1CFFFFFF")
                                                Behavior on color { ColorAnimation { duration: 75 } }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function applyX(mx) {
                                        if (gainLadder.width <= 0) return;
                                        var f = Math.max(0.0, Math.min(1.0, mx / gainLadder.width));
                                        hc.setVol(f * 1.5);
                                    }
                                    onPressed: function(ev) { hc.dragging = true; applyX(ev.x); }
                                    onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                    onReleased: hc.dragging = false
                                    onWheel: function(w) {
                                        hc.setVol((hc.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                    }
                                }
                            }

                            // Minimal Borderless Output Switcher (only when 2+ outputs exist)
                            ColumnLayout {
                                visible: audioView.sinks.length > 1
                                Layout.fillWidth: true
                                spacing: 2

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: hc.ruleColor; Layout.bottomMargin: 4 }

                                Repeater {
                                    model: audioView.sinks
                                    delegate: Item {
                                        id: sItem
                                        required property var modelData
                                        readonly property bool act: hc.defaultSink && modelData && hc.defaultSink.id === modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 5
                                            color: sMa.containsMouse ? "#14FFFFFF" : "transparent"
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 4
                                            anchors.rightMargin: 4
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 5
                                                Layout.preferredHeight: 5
                                                radius: 3
                                                color: sItem.act ? hc.accentColor : "#2AFFFFFF"
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: hc.cleanSinkName(sItem.modelData)
                                                color: sItem.act ? hc.textPrimary : hc.textMuted
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: sItem.act ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: sMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (sItem.modelData) Pipewire.preferredDefaultAudioSink = sItem.modelData
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 3. BATTERY — PRECISION ARC FUEL GAUGE + FLAT LEDGER
                    // =====================================================
                    Item {
                        id: batView
                        visible: hc.mode === "battery"
                        anchors.fill: parent

                        readonly property bool crit: !hc.batCharging && hc.batPct >= 0 && hc.batPct <= 15
                        readonly property bool warn: !hc.batCharging && hc.batPct > 15 && hc.batPct <= 25
                        readonly property color tint: crit ? "#e0524c" : (hc.batCharging ? "#8ec47a" : (warn ? "#e5b567" : hc.accentColor))

                        // Left Precision Arc Gauge Stage (118px)
                        Rectangle {
                            id: batLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 118
                            color: hc.stageTint

                            Canvas {
                                id: batCanvas
                                anchors.centerIn: parent
                                width: 94
                                height: 94
                                antialiasing: true

                                property real pct: Math.max(0, Math.min(100, hc.batPct)) / 100.0
                                property color gaugeCol: batView.tint
                                onPctChanged: requestPaint()
                                onGaugeColChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    var cx = width / 2, cy = height / 2;
                                    var r = 37;
                                    var startA = Math.PI * 0.75;
                                    var sweep = Math.PI * 1.5;

                                    // 4 quadrant ticks
                                    for (var q = 0; q <= 4; q++) {
                                        var qa = startA + sweep * (q / 4.0);
                                        ctx.beginPath();
                                        ctx.moveTo(cx + Math.cos(qa) * (r + 5), cy + Math.sin(qa) * (r + 5));
                                        ctx.lineTo(cx + Math.cos(qa) * (r + 9), cy + Math.sin(qa) * (r + 9));
                                        ctx.lineWidth = 1.4;
                                        ctx.strokeStyle = "rgba(255,255,255,0.22)";
                                        ctx.stroke();
                                    }

                                    // Track
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, startA, startA + sweep, false);
                                    ctx.lineWidth = 5;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = "rgba(255,255,255,0.10)";
                                    ctx.stroke();

                                    // Charge fill
                                    if (pct > 0.005) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, startA, startA + sweep * pct, false);
                                        ctx.lineWidth = 5;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = String(gaugeCol);
                                        ctx.stroke();
                                    }
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 2
                                spacing: 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: hc.batPct >= 0 ? (hc.batPct + "%") : "—"
                                    color: hc.textPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 19
                                    font.bold: true
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: hc.batCharging ? "󰂄 AC" : "BAT"
                                    color: batView.tint
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }
                        }

                        Rectangle {
                            anchors.left: batLeft.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 1
                            color: hc.ruleColor
                        }

                        // Right Flat Typographic Power Ledger (Zero nested stat boxes)
                        ColumnLayout {
                            anchors.left: batLeft.right
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 15
                            anchors.rightMargin: 15
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: hc.batFull ? "Fully Charged" : (hc.batCharging ? "Charging" : "On Battery")
                                    color: hc.textPrimary
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.batEtaText
                                    color: batView.tint
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: hc.ruleColor }

                            // Inline Hairline Telemetry Row (No boxes)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                Column {
                                    spacing: 1
                                    Text { text: "Draw"; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 10 }
                                    Text { text: hc.batWatts; color: hc.textPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                }

                                Column {
                                    spacing: 1
                                    Text { text: "Health"; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 10 }
                                    Text { text: hc.batHealth; color: hc.textPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                }

                                Column {
                                    spacing: 1
                                    Text { text: hc.batExtraLabel; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 10 }
                                    Text { text: hc.batExtraVal; color: hc.textPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; font.bold: true }
                                }
                            }

                            // Single Unified Segmented Hardware Rocker (only if daemon active)
                            Rectangle {
                                visible: hc.powerProfile !== ""
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: 7
                                color: "#0FFFFFFF"
                                border.width: 1
                                border.color: hc.ruleColor

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    spacing: 2

                                    Repeater {
                                        model: [
                                            { id: "power-saver", label: "Saver" },
                                            { id: "balanced",    label: "Balanced" },
                                            { id: "performance", label: "Perf" }
                                        ]

                                        delegate: Rectangle {
                                            id: pSeg
                                            required property var modelData
                                            readonly property bool act: hc.powerProfile === modelData.id
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 5
                                            color: act ? hc.accentColor : (pSegMa.containsMouse ? "#16FFFFFF" : "transparent")
                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: pSeg.modelData.label
                                                color: pSeg.act ? hc.fgOnAccent : hc.textSub
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: pSeg.act ? Font.DemiBold : Font.Normal
                                            }

                                            MouseArea {
                                                id: pSegMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: hc.setPowerProfile(pSeg.modelData.id)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 4. WI-FI — CONCENTRIC RADAR ARCS + FLAT NETWORK LEDGER
                    // =====================================================
                    Item {
                        id: wifiView
                        visible: hc.mode === "wifi"
                        anchors.fill: parent

                        // Left Concentric Signal Radar Stage (112px)
                        Rectangle {
                            id: wifiLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 112
                            color: hc.stageTint

                            Canvas {
                                id: radarCanvas
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: -4
                                width: 84
                                height: 70
                                antialiasing: true

                                property int sig: hc.liveNet.connected ? hc.liveNet.signal : 0
                                property bool conn: hc.liveNet.connected
                                property color colAccent: hc.accentColor
                                onSigChanged: requestPaint()
                                onConnChanged: requestPaint()
                                onColAccentChanged: requestPaint()
                                Component.onCompleted: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    var cx = width / 2;
                                    var cy = height - 10;
                                    var startA = -Math.PI * 0.78;
                                    var endA = -Math.PI * 0.22;
                                    var radii = [16, 28, 40, 52];
                                    var thresholds = [15, 40, 65, 85];

                                    for (var i = 0; i < radii.length; i++) {
                                        var lit = conn && sig >= thresholds[i];
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, radii[i], startA, endA, false);
                                        ctx.lineWidth = 3.2;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = lit ? String(colAccent) : "rgba(255,255,255,0.12)";
                                        ctx.stroke();
                                    }

                                    // Center transmitter dot
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, 4.2, 0, Math.PI * 2, false);
                                    ctx.fillStyle = conn ? String(colAccent) : "rgba(255,255,255,0.25)";
                                    ctx.fill();
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 12
                                text: hc.liveNet.connected
                                    ? (hc.liveNet.kind === "wired" ? "WIRED" : (hc.liveNet.signal + "%"))
                                    : (Networking.wifiEnabled ? "IDLE" : "OFF")
                                color: hc.liveNet.connected ? hc.textPrimary : hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        Rectangle {
                            anchors.left: wifiLeft.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 1
                            color: hc.ruleColor
                        }

                        // Right Clean Typographic Network Ledger (Zero boxes, zero footer buttons)
                        ColumnLayout {
                            anchors.left: wifiLeft.right
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 15
                            anchors.rightMargin: 15
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: hc.liveNet.ssid
                                        color: hc.textPrimary
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: hc.liveNet.connected
                                            ? (hc.liveNet.kind === "wired" ? "Ethernet" : (hc.signalQuality(hc.liveNet.signal) + (hc.netBand !== "" ? (" · " + hc.netBand) : "")))
                                            : (Networking.wifiEnabled ? "No network joined" : "Radio disabled")
                                        color: hc.liveNet.connected ? hc.accentColor : hc.textMuted
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                    }
                                }

                                // Minimal hardware radio switch
                                Rectangle {
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 20
                                    radius: 10
                                    color: Networking.wifiEnabled ? hc.accentColor : "#22FFFFFF"
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Networking.wifiEnabled ? (parent.width - width - 3) : 3
                                        width: 14; height: 14; radius: 7
                                        color: Networking.wifiEnabled ? hc.fgOnAccent : "#c8c4bc"
                                        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutExpo } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                    }
                                }
                            }

                            Rectangle {
                                visible: hc.liveNet.connected
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: hc.ruleColor
                            }

                            ColumnLayout {
                                visible: hc.liveNet.connected
                                Layout.fillWidth: true
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Address"; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 11 }
                                    Item { Layout.fillWidth: true }
                                    Text { text: hc.netIp; color: hc.textPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; font.bold: true }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Link"; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 11 }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: hc.liveNet.kind === "wired" ? "1000 Mb/s" : hc.netRate
                                        color: hc.textSub
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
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
