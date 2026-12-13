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

    signal openFullClock()
    signal openFullAudio()
    signal openFullWifi()
    signal hoveredOpened()

    // Hover state machine (0 KB RAM when unhovered)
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
    property bool sideMode: false        // true for Terracotta left vertical rail

    // Calendar month offset (0 = current month)
    property int monthOffset: 0

    // Live clock date (ticks only while mounted in clock mode)
    property date now: new Date()

    // Live system telemetry (populated only while mounted)
    property string uptimeText: ""
    property string batWatts: "--"
    property string batHealth: "--"
    property string batExtraLabel: "CYCLES"
    property string batExtraVal: "--"
    property string powerProfile: ""
    property string netIp: "--"
    property string netLink: "--"
    property string netSsid: ""
    property string netBand: ""

    readonly property int bridgeTop: 10
    readonly property int bridgeLeft: 12
    readonly property int padX: 8

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : Math.min(panelRadius + 2, 16)

    readonly property int cardWidth: {
        if (mode === "clock") return 306;
        if (mode === "audio") return 308;
        return 296;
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

    readonly property color tileBg: {
        if (themeId === "sumi-ink") return "#FF111116";
        if (themeId === "kintsugi") return "#FF14141D";
        if (themeId === "nordic") return "#FF151C28";
        if (themeId === "matcha") return "#FF111613";
        if (themeId === "terracotta") return "#FF14100E";
        if (themeId === "yozakura") return "#FF17111C";
        return "#FF131318";
    }

    readonly property color textPrimary: {
        if (themeId === "kintsugi") return "#f0eef7";
        if (themeId === "nordic") return "#ebf1f8";
        if (themeId === "matcha") return "#f1efe6";
        if (themeId === "terracotta") return "#f5ede4";
        if (themeId === "yozakura") return "#f8f1f5";
        return "#f6f3ec";
    }

    readonly property color textSub: {
        if (themeId === "kintsugi") return "#c7c3d4";
        if (themeId === "nordic") return "#bfcde0";
        if (themeId === "matcha") return "#b9c0b4";
        if (themeId === "terracotta") return "#bfaea0";
        if (themeId === "yozakura") return "#d4c3ce";
        return "#ccc8c0";
    }

    readonly property color textMuted: {
        if (themeId === "kintsugi") return "#8a8599";
        if (themeId === "nordic") return "#8295ab";
        if (themeId === "matcha") return "#6e786b";
        if (themeId === "terracotta") return "#75665b";
        if (themeId === "yozakura") return "#9d8795";
        return "#858079";
    }

    readonly property color subtleRule: "#18FFFFFF"

    // PipeWire live sink tracking
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property int volPct: (defaultSink && defaultSink.audio) ? Math.round(defaultSink.audio.volume * 100) : 0
    readonly property bool volMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false

    // UPower battery tracking
    readonly property var bat: UPower.displayDevice
    readonly property int batPct: (bat && bat.ready) ? Math.round(bat.percentage * 100) : -1
    readonly property bool batCharging: (bat && bat.ready) ? !UPower.onBattery : false
    readonly property bool batFull: batCharging && batPct >= 98

    readonly property string batEtaText: {
        if (!bat || !bat.ready) return "";
        if (batFull) return "Fully charged";
        var sec = batCharging ? bat.timeToFull : bat.timeToEmpty;
        if (!sec || isNaN(sec) || sec < 60 || sec > 172800)
            return batCharging ? "Charging on AC" : "On battery";
        var totalMins = Math.round(sec / 60);
        var h = Math.floor(totalMins / 60);
        var m = totalMins % 60;
        var span = h > 0 ? (h + "h " + m + "m") : (m + "m");
        return batCharging ? (span + " until full") : (span + " remaining");
    }

    // Live Networking info
    readonly property var liveNet: {
        var devs = Networking.devices ? Networking.devices.values : [];
        var wifiDev = null;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (!d) continue;
            if (d.type === DeviceType.Wired && d.connected)
                return { kind: "wired", connected: true, ssid: "Wired Ethernet", signal: 100, icon: "󰈀" };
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
            var ic = pct >= 75 ? "󰤨" : (pct >= 50 ? "󰤥" : (pct >= 25 ? "󰤢" : "󰤟"));
            return { kind: "wifi", connected: true, ssid: ssid || hc.netSsid || "Wi-Fi", signal: pct, icon: ic };
        }
        if (!Networking.wifiEnabled)
            return { kind: "off", connected: false, ssid: "Wi-Fi Off", signal: 0, icon: "󰤮" };
        return { kind: "disconnected", connected: false, ssid: "Not Connected", signal: 0, icon: "󰤭" };
    }

    // Screen clamping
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
            return Math.max(12, Math.min(sh - 340, hc.anchorY));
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
        interval: 210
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
        interval: 175
        repeat: false
        onTriggered: {
            if (hc.closing) {
                hc.mounted = false;
                hc.closing = false;
            }
        }
    }

    Timer {
        interval: 1000
        running: hc.mounted && hc.mode === "clock"
        repeat: true
        onTriggered: hc.now = new Date()
    }

    Timer {
        interval: 3500
        running: hc.mounted && (hc.mode === "battery" || hc.mode === "wifi")
        repeat: true
        onTriggered: hc.refreshTelemetry(hc.mode)
    }

    function refreshTelemetry(kind) {
        if (kind === "clock") {
            uptimeProc.running = false;
            uptimeProc.running = true;
        } else if (kind === "battery") {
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

    function sinkIcon(node, muted, pct) {
        if (muted || pct === 0) return "󰝟";
        if (!node) return "󰕾";
        var props = node.properties || {};
        var bus = String(props["device.bus"] || "").toLowerCase();
        var name = String(node.name || "").toLowerCase();
        var desc = String(node.description || "").toLowerCase();
        var ico = String(props["device.icon-name"] || "").toLowerCase();
        if (bus === "bluetooth" || name.indexOf("bluez") !== -1) return "󰂯";
        if (desc.indexOf("headphone") !== -1 || desc.indexOf("headset") !== -1 || ico.indexOf("headphone") !== -1 || ico.indexOf("headset") !== -1)
            return "󰋋";
        if (name.indexOf("hdmi") !== -1 || desc.indexOf("hdmi") !== -1 || desc.indexOf("displayport") !== -1)
            return "󰍹";
        if (pct < 35) return "󰕿";
        if (pct < 70) return "󰖀";
        return "󰕾";
    }

    function pad2(n) { return n < 10 ? "0" + n : String(n); }

    function calendarData() {
        var base = new Date(hc.now.getFullYear(), hc.now.getMonth() + hc.monthOffset, 1);
        var year = base.getFullYear();
        var month = base.getMonth();
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        var firstDow = (base.getDay() + 6) % 7; // Monday = 0
        var daysInMonth = new Date(year, month + 1, 0).getDate();
        var daysInPrev = new Date(year, month, 0).getDate();
        var todayY = hc.now.getFullYear();
        var todayM = hc.now.getMonth();
        var todayD = hc.now.getDate();

        var cells = [];
        for (var i = firstDow - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, cur: false, today: false });
        }
        for (var d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                cur: true,
                today: (year === todayY && month === todayM && d === todayD)
            });
        }
        var nextD = 1;
        while (cells.length < 42) {
            cells.push({ day: nextD++, cur: false, today: false });
        }
        return { title: months[month] + " " + year, cells: cells };
    }

    function fullDateLine() {
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var mos = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return days[hc.now.getDay()] + " · " + hc.pad2(hc.now.getDate()) + " " + mos[hc.now.getMonth()];
    }

    function signalQuality(pct) {
        if (pct >= 80) return "Excellent";
        if (pct >= 60) return "Good";
        if (pct >= 35) return "Fair";
        return "Weak";
    }

    // ── Lightweight On-Demand Probes (run only while popup is mounted) ──
    Process {
        id: uptimeProc
        running: false
        command: ["sh", "-c", "awk '{s=int($1); h=int(s/3600); m=int((s%3600)/60); if(h>0) printf \"up %dh %dm\\n\", h, m; else printf \"up %dm\\n\", m}' /proc/uptime"]
        stdout: SplitParser {
            onRead: function(line) {
                var t = line.trim();
                if (t !== "") hc.uptimeText = t;
            }
        }
    }

    Process {
        id: batProc
        running: false
        command: ["sh", "-c", "python3 -c 'import os,subprocess\nbase=\"/sys/class/power_supply/BAT0\"\ndef rd(k):\n p=os.path.join(base,k)\n return open(p).read().strip() if os.path.isfile(p) else \"\"\npw=rd(\"power_now\"); ef=rd(\"energy_full\"); ed=rd(\"energy_full_design\"); cy=rd(\"cycle_count\"); vn=rd(\"voltage_now\")\nw=f\"{int(pw)/1e6:.1f} W\" if pw.isdigit() and int(pw)>0 else \"--\"\nh=f\"{round(int(ef)*100/int(ed))}%\" if ef.isdigit() and ed.isdigit() and int(ed)>0 else \"--\"\nif cy.isdigit() and int(cy)>0:\n ex=f\"CYCLES|{cy}\"\nelif vn.isdigit() and int(vn)>0:\n ex=f\"VOLTAGE|{int(vn)/1e6:.1f} V\"\nelse:\n ex=\"CYCLES|--\"\nprof=\"\"\ntry:\n r=subprocess.run([\"powerprofilesctl\",\"get\"],capture_output=True,text=True,timeout=1)\n if r.returncode==0: prof=r.stdout.strip()\nexcept Exception: pass\nprint(f\"{w}\\t{h}\\t{ex}\\t{prof}\")'"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split("\t");
                if (parts.length >= 3) {
                    hc.batWatts = parts[0] || "--";
                    hc.batHealth = parts[1] || "--";
                    var ex = (parts[2] || "CYCLES|--").split("|");
                    hc.batExtraLabel = ex[0] || "CYCLES";
                    hc.batExtraVal = ex[1] || "--";
                    hc.powerProfile = parts.length >= 4 ? (parts[3] || "") : "";
                }
            }
        }
    }

    Process {
        id: profileSetProc
        running: false
    }

    Process {
        id: netProc
        running: false
        command: ["sh", "-c", "python3 -c 'import subprocess,re\nip=\"--\"; link=\"--\"; ssid=\"\"; band=\"\"\ntry:\n r=subprocess.run([\"nmcli\",\"-t\",\"-f\",\"ACTIVE,SSID,FREQ,RATE\",\"dev\",\"wifi\"],capture_output=True,text=True,timeout=1.5)\n for l in r.stdout.splitlines():\n  if l.startswith(\"yes:\"):\n   p=l.split(\":\")\n   ssid=p[1] if len(p)>1 else \"\"\n   fr=p[2] if len(p)>2 else \"\"\n   rt=p[3] if len(p)>3 else \"\"\n   m=re.search(r\"(\\d+)\",fr)\n   if m:\n    mhz=int(m.group(1))\n    band=\"6 GHz\" if mhz>=5900 else (\"5 GHz\" if mhz>=4900 else \"2.4 GHz\")\n   link=(band+(\" · \"+rt if rt else \"\")).strip() or rt or \"Wi-Fi\"\n   break\nexcept Exception: pass\ntry:\n r=subprocess.run([\"ip\",\"-4\",\"-o\",\"addr\",\"show\",\"scope\",\"global\"],capture_output=True,text=True,timeout=1)\n for l in r.stdout.splitlines():\n  m=re.search(r\"inet (\\d+\\.\\d+\\.\\d+\\.\\d+)\",l)\n  if m:\n   ip=m.group(1); break\nexcept Exception: pass\nprint(f\"{ip}\\t{link}\\t{ssid}\\t{band}\")'"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split("\t");
                if (parts.length >= 2) {
                    hc.netIp = parts[0] || "--";
                    hc.netLink = parts[1] || "--";
                    hc.netSsid = parts.length >= 3 ? (parts[2] || "") : "";
                    hc.netBand = parts.length >= 4 ? (parts[3] || "") : "";
                }
            }
        }
    }

    // ── ZERO-RAM LAZYLOADED HOVER SHELL ──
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

            readonly property int contentH: Math.ceil(contentStack.implicitHeight) + 28
            implicitWidth: hc.cardWidth + (hc.sideMode ? (hc.bridgeLeft + 8) : (hc.padX * 2))
            implicitHeight: contentH + (hc.sideMode ? 16 : (hc.bridgeTop + 14))

            // Keep popup open across bridge + all interactive child controls via HoverHandler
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
                    height: popWin.contentH
                    radius: hc.cardRadius
                    color: hc.surfaceBase
                    border.width: 1
                    border.color: hc.borderColor
                    clip: true

                    opacity: hc.closing ? 0.0 : (entered ? 1.0 : 0.0)
                    scale: hc.closing ? 0.96 : (entered ? 1.0 : 0.95)
                    transformOrigin: hc.sideMode ? Item.Left : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: hc.closing ? 135 : 175; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                    Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                    Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutExpo } }

                // Subtle theme accent crown hairline
                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 112
                    height: 2
                    radius: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: hc.accentColor }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Item {
                    id: contentStack
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 14
                    implicitHeight: {
                        if (hc.mode === "clock") return clockCol.implicitHeight;
                        if (hc.mode === "audio") return audioCol.implicitHeight;
                        if (hc.mode === "battery") return batCol.implicitHeight;
                        return wifiCol.implicitHeight;
                    }

                    // =====================================================
                    // 1. DATE / TIME + INTERACTIVE MINI CALENDAR
                    // =====================================================
                    ColumnLayout {
                        id: clockCol
                        visible: hc.mode === "clock"
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 11

                        readonly property var cal: hc.calendarData()

                        // Hero time + date header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Row {
                                spacing: 2
                                Text {
                                    anchors.baseline: secTxt.baseline
                                    text: hc.pad2(hc.now.getHours()) + ":" + hc.pad2(hc.now.getMinutes())
                                    color: hc.textPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 26
                                    font.bold: true
                                }
                                Text {
                                    id: secTxt
                                    text: ":" + hc.pad2(hc.now.getSeconds())
                                    color: hc.accentColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                            }

                            Item { Layout.fillWidth: true }

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    Layout.alignment: Qt.AlignRight
                                    text: hc.fullDateLine()
                                    color: hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                                Text {
                                    Layout.alignment: Qt.AlignRight
                                    visible: hc.uptimeText !== ""
                                    text: hc.uptimeText
                                    color: hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: hc.subtleRule }

                        // Month navigation
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: clockCol.cal.title
                                color: hc.textPrimary
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                visible: hc.monthOffset !== 0
                                Layout.preferredWidth: todayTxt.implicitWidth + 12
                                Layout.preferredHeight: 22
                                radius: 6
                                color: todayMa.containsMouse ? hc.accentColor : hc.tileBg
                                Text {
                                    id: todayTxt
                                    anchors.centerIn: parent
                                    text: "Today"
                                    color: todayMa.containsMouse ? hc.fgOnAccent : hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: todayMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hc.monthOffset = 0
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 6
                                color: prevMoMa.containsMouse ? "#20FFFFFF" : hc.tileBg
                                Text {
                                    anchors.centerIn: parent; text: "‹"
                                    color: hc.textPrimary; font.family: "Inter"; font.pixelSize: 14; font.bold: true
                                }
                                MouseArea {
                                    id: prevMoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: hc.monthOffset -= 1
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 6
                                color: nextMoMa.containsMouse ? "#20FFFFFF" : hc.tileBg
                                Text {
                                    anchors.centerIn: parent; text: "›"
                                    color: hc.textPrimary; font.family: "Inter"; font.pixelSize: 14; font.bold: true
                                }
                                MouseArea {
                                    id: nextMoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: hc.monthOffset += 1
                                }
                            }
                        }

                        // Weekday header
                        Grid {
                            Layout.fillWidth: true
                            columns: 7
                            columnSpacing: 2

                            Repeater {
                                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                                delegate: Item {
                                    required property string modelData
                                    width: Math.floor((clockCol.width - 12) / 7)
                                    height: 18
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: hc.textMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }

                        // Calendar day grid (6 x 7)
                        Grid {
                            Layout.fillWidth: true
                            columns: 7
                            columnSpacing: 2
                            rowSpacing: 2

                            Repeater {
                                model: clockCol.cal.cells
                                delegate: Rectangle {
                                    id: dayCell
                                    required property var modelData
                                    width: Math.floor((clockCol.width - 12) / 7)
                                    height: 24
                                    radius: 6
                                    color: modelData.today ? hc.accentColor : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(dayCell.modelData.day)
                                        color: dayCell.modelData.today ? hc.fgOnAccent : (dayCell.modelData.cur ? hc.textPrimary : hc.textMuted)
                                        opacity: dayCell.modelData.cur || dayCell.modelData.today ? 1.0 : 0.34
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: dayCell.modelData.today
                                    }
                                }
                            }
                        }

                        // Footer link to Ambient Clock
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 7
                            color: clkOpenMa.containsMouse ? "#1CFFFFFF" : hc.tileBg
                            border.width: 1
                            border.color: hc.subtleRule

                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Open Ambient Clock"
                                    color: hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "↗"
                                    color: hc.accentColor
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: clkOpenMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hc.closeNow();
                                    hc.openFullClock();
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 2. SPEAKER / QUICK VOLUME & OUTPUT SWITCHER
                    // =====================================================
                    ColumnLayout {
                        id: audioCol
                        visible: hc.mode === "audio"
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 12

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
                            return out.slice(0, 4);
                        }

                        // Header: Active output + mute toggle + percentage
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 9
                                color: hc.volMuted ? "#28E04840" : hc.accentAura
                                border.width: 1
                                border.color: hc.volMuted ? "#66E04840" : hc.borderColor

                                Text {
                                    anchors.centerIn: parent
                                    text: hc.sinkIcon(hc.defaultSink, hc.volMuted, hc.volPct)
                                    color: hc.volMuted ? "#e05550" : hc.accentColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 15
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (hc.defaultSink && hc.defaultSink.audio)
                                            hc.defaultSink.audio.muted = !hc.defaultSink.audio.muted;
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.cleanSinkName(hc.defaultSink)
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: hc.volMuted ? "Muted · click icon to unmute" : (hc.volPct > 100 ? "Boosted output" : "Active audio output")
                                    color: hc.volMuted ? "#e05550" : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 10
                                }
                            }

                            Text {
                                text: hc.volMuted ? "MUTE" : (hc.volPct + "%")
                                color: hc.volMuted ? "#e05550" : hc.accentColor
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                font.bold: true
                            }
                        }

                        // Precision Fader (0% - 150%) with 100% reference tick
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28

                            // Subtle 100% unity mark (at 2/3 of 150% rail)
                            Rectangle {
                                x: Math.round(parent.width * (100.0 / 150.0))
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: 10
                                color: "#44FFFFFF"
                            }

                            PrecisionFader {
                                anchors.fill: parent
                                value: Math.max(0.0, Math.min(1.0, hc.volPct / 150.0))
                                muted: hc.volMuted
                                accentColor: hc.accentColor
                                railHeight: 5
                                notchHeight: 15
                                onMoved: function(v) {
                                    if (!hc.defaultSink || !hc.defaultSink.audio) return;
                                    hc.defaultSink.audio.muted = false;
                                    hc.defaultSink.audio.volume = Math.max(0.0, Math.min(1.5, v * 1.5));
                                }
                            }
                        }

                        // Output Device Switcher (when 2+ sinks exist)
                        ColumnLayout {
                            visible: audioCol.sinks.length > 1
                            Layout.fillWidth: true
                            spacing: 5

                            Text {
                                text: "OUTPUT DEVICE"
                                color: hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                font.letterSpacing: 0.9
                            }

                            Repeater {
                                model: audioCol.sinks

                                delegate: Rectangle {
                                    id: sinkRow
                                    required property var modelData
                                    readonly property bool active: hc.defaultSink && modelData && hc.defaultSink.id === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: 7
                                    color: active ? hc.accentAura : (sinkMa.containsMouse ? "#18FFFFFF" : hc.tileBg)
                                    border.width: 1
                                    border.color: active ? hc.accentColor : hc.subtleRule

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            text: hc.sinkIcon(sinkRow.modelData, false, 70)
                                            color: sinkRow.active ? hc.accentColor : hc.textMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: hc.cleanSinkName(sinkRow.modelData)
                                            color: sinkRow.active ? hc.textPrimary : hc.textSub
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: sinkRow.active ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            visible: sinkRow.active
                                            Layout.preferredWidth: 6
                                            Layout.preferredHeight: 6
                                            radius: 3
                                            color: hc.accentColor
                                        }
                                    }

                                    MouseArea {
                                        id: sinkMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (sinkRow.modelData)
                                                Pipewire.preferredDefaultAudioSink = sinkRow.modelData;
                                        }
                                    }
                                }
                            }
                        }

                        // Footer link to full AudioPanel
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 7
                            color: audOpenMa.containsMouse ? "#1CFFFFFF" : hc.tileBg
                            border.width: 1
                            border.color: hc.subtleRule

                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Full Audio Mixer"
                                    color: hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "↗"
                                    color: hc.accentColor
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: audOpenMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hc.closeNow();
                                    hc.openFullAudio();
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 3. BATTERY & POWER PROFILE TELEMETRY
                    // =====================================================
                    ColumnLayout {
                        id: batCol
                        visible: hc.mode === "battery"
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 12

                        readonly property bool crit: !hc.batCharging && hc.batPct >= 0 && hc.batPct <= 15
                        readonly property bool warn: !hc.batCharging && hc.batPct > 15 && hc.batPct <= 25
                        readonly property color batTint: crit ? "#e0524c" : (hc.batCharging ? "#8ec47a" : (warn ? "#e5b567" : hc.accentColor))

                        // Hero percentage + state + ETA
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: hc.batPct >= 0 ? (hc.batPct + "%") : "--"
                                color: hc.textPrimary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 28
                                font.bold: true
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Row {
                                    spacing: 6
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 6; height: 6; radius: 3
                                        color: batCol.batTint
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: hc.batFull ? "Full" : (hc.batCharging ? "Charging" : "Discharging")
                                        color: batCol.batTint
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.batEtaText
                                    color: hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // Sleek Charge Gauge with 25/50/75 ticks
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 8
                            radius: 4
                            color: hc.tileBg
                            border.width: 1
                            border.color: hc.subtleRule
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: hc.batPct >= 0 ? Math.round(parent.width * Math.max(0, Math.min(100, hc.batPct)) / 100.0) : 0
                                radius: 4
                                color: batCol.batTint
                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                            }

                            Repeater {
                                model: [0.25, 0.5, 0.75]
                                delegate: Rectangle {
                                    required property real modelData
                                    x: Math.round(parent.width * modelData)
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: "#44000000"
                                }
                            }
                        }

                        // 3-Tile Telemetry Row (Draw · Health · Cycles/Voltage)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { label: "POWER", val: hc.batWatts },
                                    { label: "HEALTH", val: hc.batHealth },
                                    { label: hc.batExtraLabel, val: hc.batExtraVal }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: 8
                                    color: hc.tileBg
                                    border.width: 1
                                    border.color: hc.subtleRule

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 2

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.label
                                            color: hc.textMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 8
                                            font.letterSpacing: 0.7
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.val
                                            color: hc.textPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }
                                }
                            }
                        }

                        // 1-Click Power Profile Switcher (auto-hides if daemon unavailable)
                        ColumnLayout {
                            visible: hc.powerProfile !== ""
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: "POWER PROFILE"
                                color: hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                font.letterSpacing: 0.9
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Saver", icon: "󰌪" },
                                        { id: "balanced",    label: "Balanced", icon: "󰾅" },
                                        { id: "performance", label: "Perf", icon: "󰓅" }
                                    ]

                                    delegate: Rectangle {
                                        id: profBtn
                                        required property var modelData
                                        readonly property bool act: hc.powerProfile === modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 30
                                        radius: 7
                                        color: act ? hc.accentColor : (profMa.containsMouse ? "#1CFFFFFF" : hc.tileBg)
                                        border.width: 1
                                        border.color: act ? hc.accentColor : hc.subtleRule
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 5
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: profBtn.modelData.icon
                                                color: profBtn.act ? hc.fgOnAccent : hc.accentColor
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
                                            }
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: profBtn.modelData.label
                                                color: profBtn.act ? hc.fgOnAccent : hc.textSub
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: profBtn.act ? Font.DemiBold : Font.Medium
                                            }
                                        }

                                        MouseArea {
                                            id: profMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.setPowerProfile(profBtn.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 4. WI-FI / NETWORK GLANCE CARD
                    // =====================================================
                    ColumnLayout {
                        id: wifiCol
                        visible: hc.mode === "wifi"
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 12

                        // Header: Icon + SSID + Wi-Fi Toggle Switch
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 9
                                color: hc.liveNet.connected ? hc.accentAura : hc.tileBg
                                border.width: 1
                                border.color: hc.liveNet.connected ? hc.borderColor : hc.subtleRule

                                Text {
                                    anchors.centerIn: parent
                                    text: hc.liveNet.icon
                                    color: hc.liveNet.connected ? hc.accentColor : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 15
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.liveNet.ssid
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: hc.liveNet.connected
                                        ? (hc.liveNet.kind === "wired" ? "Connected · Wired" : (hc.signalQuality(hc.liveNet.signal) + " · " + hc.liveNet.signal + "%"))
                                        : (Networking.wifiEnabled ? "Scanning available networks" : "Radio disabled")
                                    color: hc.liveNet.connected ? hc.accentColor : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 10
                                }
                            }

                            // Crisp pill switch for Wi-Fi radio
                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 22
                                radius: 11
                                color: Networking.wifiEnabled ? hc.accentColor : "#26FFFFFF"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Networking.wifiEnabled ? (parent.width - width - 3) : 3
                                    width: 16
                                    height: 16
                                    radius: 8
                                    color: Networking.wifiEnabled ? hc.fgOnAccent : "#d4d0c8"
                                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutExpo } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                }
                            }
                        }

                        // Signal bar (when connected over Wi-Fi)
                        Rectangle {
                            visible: hc.liveNet.kind === "wifi" && hc.liveNet.connected
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6
                            radius: 3
                            color: hc.tileBg
                            border.width: 1
                            border.color: hc.subtleRule
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: Math.round(parent.width * Math.max(0, Math.min(100, hc.liveNet.signal)) / 100.0)
                                radius: 3
                                color: hc.accentColor
                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                            }
                        }

                        // 2-Tile Network Readout (IP + Link/Band)
                        RowLayout {
                            visible: hc.liveNet.connected
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                radius: 8
                                color: hc.tileBg
                                border.width: 1
                                border.color: hc.subtleRule

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "LOCAL IP"
                                        color: hc.textMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 8
                                        font.letterSpacing: 0.7
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: hc.netIp
                                        color: hc.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                radius: 8
                                color: hc.tileBg
                                border.width: 1
                                border.color: hc.subtleRule

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: "LINK"
                                        color: hc.textMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 8
                                        font.letterSpacing: 0.7
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Math.min(implicitWidth, 120)
                                        text: hc.liveNet.kind === "wired" ? "Ethernet" : hc.netLink
                                        color: hc.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        // Footer link to full WifiPanel
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 7
                            color: wfOpenMa.containsMouse ? "#1CFFFFFF" : hc.tileBg
                            border.width: 1
                            border.color: hc.subtleRule

                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "All Networks & Connect"
                                    color: hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "↗"
                                    color: hc.accentColor
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: wfOpenMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    hc.closeNow();
                                    hc.openFullWifi();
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
