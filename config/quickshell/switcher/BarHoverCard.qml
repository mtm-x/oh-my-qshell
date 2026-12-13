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

    property string mode: "clock"        // "clock" | "audio" | "wifi" | "battery"
    property string pendingMode: "clock"
    property int slideDir: 1             // +1 sliding from right, -1 sliding from left
    property var targetScreen: null
    property int anchorX: 960
    property int anchorY: 44
    property bool sideMode: false

    property int monthOffset: 0
    property date now: new Date()

    // Live telemetry (probed only while mounted)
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

    // Unified footprint across audio / wifi / battery so Wayland NEVER resizes or stutters when gliding between them
    readonly property bool isCluster: mode === "audio" || mode === "wifi" || mode === "battery"
    readonly property int cardWidth: mode === "clock" ? 344 : 368
    readonly property int cardHeight: mode === "clock" ? 204 : 166

    function modeOrder(k) {
        if (k === "clock") return 0;
        if (k === "audio") return 1;
        if (k === "wifi") return 2;
        return 3;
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
        if (themeId === "sumi-ink") return "#FF0C0C11";
        if (themeId === "kintsugi") return "#FF101018";
        if (themeId === "nordic") return "#FF131A26";
        if (themeId === "matcha") return "#FF0E1410";
        if (themeId === "terracotta") return "#FF110D0A";
        if (themeId === "yozakura") return "#FF140E19";
        return "#FF0E0E14";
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
            return batCharging ? "AC power" : "On battery";
        var mins = Math.round(sec / 60);
        var h = Math.floor(mins / 60);
        var m = mins % 60;
        var span = h > 0 ? (h + "h " + m + "m") : (m + "m");
        return batCharging ? (span + " to full") : (span + " remaining");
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

    // Pin the audio/wifi/battery cluster to a single rock-solid right-aligned window position on top bars
    // so gliding across Speaker <-> Wi-Fi <-> Battery has ZERO Wayland geometry jump
    readonly property int clampedLeft: {
        var sw = (hc.targetScreen && hc.targetScreen.width > 0) ? hc.targetScreen.width : 1920;
        if (hc.sideMode) {
            return Math.max(4, Math.min(sw - hc.cardWidth - hc.bridgeLeft - 10, hc.anchorX));
        }
        var totalW = hc.cardWidth + hc.padX * 2;
        if (hc.isCluster) {
            return Math.max(8, sw - totalW - 8);
        }
        var desired = hc.anchorX - Math.round(totalW / 2);
        return Math.max(8, Math.min(sw - totalW - 8, desired));
    }

    readonly property int clampedTop: {
        var sh = (hc.targetScreen && hc.targetScreen.height > 0) ? hc.targetScreen.height : 1080;
        if (hc.sideMode) {
            if (hc.isCluster) return Math.max(12, sh - hc.cardHeight - 96);
            return Math.max(12, Math.min(sh - hc.cardHeight - 16, hc.anchorY));
        }
        return hc.anchorY;
    }

    // Smoothly tracked locator beam X inside the card pointing directly at the hovered bar pill
    readonly property int pointerLocalX: {
        var local = hc.anchorX - hc.clampedLeft - hc.padX;
        return Math.max(24, Math.min(hc.cardWidth - 24, local));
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
                hc.slideDir = (hc.modeOrder(kind) >= hc.modeOrder(hc.mode)) ? 1 : -1;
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
        interval: 185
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
        interval: 260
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
        hc.defaultSink.audio.volume = Math.max(0.0, Math.min(1.0, frac));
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

        var startOfYear = new Date(todayY, 0, 0);
        var dayOfYear = Math.floor((hc.now - startOfYear) / 86400000);
        var isLeap = (todayY % 4 === 0 && todayY % 100 !== 0) || (todayY % 400 === 0);
        var yearFrac = Math.max(0, Math.min(1, dayOfYear / (isLeap ? 366.0 : 365.0)));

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
            yearPct: Math.round(yearFrac * 100),
            yearFrac: yearFrac,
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

    // ── ZERO-RAM LAZYLOADED MORPHING HARDWARE DECK ──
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

            implicitWidth: hc.cardWidth + (hc.sideMode ? (hc.bridgeLeft + 8) : (hc.padX * 2))
            implicitHeight: hc.cardHeight + (hc.sideMode ? 16 : (hc.bridgeTop + 14))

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
                    x: hc.sideMode ? (hc.closing ? (hc.bridgeLeft - 10) : (entered ? hc.bridgeLeft : (hc.bridgeLeft - 14))) : hc.padX
                    y: hc.sideMode ? 4 : (hc.closing ? (hc.bridgeTop - 10) : (entered ? hc.bridgeTop : (hc.bridgeTop - 14)))
                    width: hc.cardWidth
                    height: hc.cardHeight
                    radius: hc.cardRadius
                    color: hc.surfaceBase
                    border.width: 1
                    border.color: hc.borderColor
                    clip: true

                    opacity: hc.closing ? 0.0 : (entered ? 1.0 : 0.0)
                    scale: hc.closing ? 0.95 : (entered ? 1.0 : 0.94)
                    transformOrigin: hc.sideMode ? Item.Left : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: hc.closing ? 130 : 185; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 210; easing.type: Easing.OutExpo } }
                    Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    Behavior on y { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }

                    // Soft ambient radial light wash behind left hardware stage (morphs color smoothly)
                    readonly property color stageGlowCol: {
                        if (hc.mode === "audio" && hc.volMuted) return "#e0524c";
                        if (hc.mode === "battery") {
                            if (!hc.batCharging && hc.batPct >= 0 && hc.batPct <= 15) return "#e0524c";
                            if (hc.batCharging) return "#8ec47a";
                            if (!hc.batCharging && hc.batPct > 15 && hc.batPct <= 25) return "#e5b567";
                        }
                        return hc.accentColor;
                    }

                    // Top gliding locator beam tracking the hovered bar pill (top-bar mode)
                    Rectangle {
                        visible: !hc.sideMode
                        y: 0
                        x: Math.max(16, Math.min(card.width - width - 16, hc.pointerLocalX - width / 2))
                        width: 44
                        height: 2
                        radius: 1
                        z: 20
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: card.stageGlowCol }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                        Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                    }

                    // =====================================================
                    // 1. EDITORIAL DESK CALENDAR (Pure Date + Year Progress)
                    // =====================================================
                    Item {
                        id: calView
                        readonly property bool active: hc.mode === "clock"
                        anchors.fill: parent
                        opacity: active ? 1.0 : 0.0
                        visible: opacity > 0.01
                        enabled: active
                        transform: Translate {
                            x: calView.active ? 0 : (-14 * hc.slideDir)
                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                        }
                        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                        readonly property var cal: hc.calendarData()

                        // Left Date Monolith (108px)
                        Rectangle {
                            id: calLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 108
                            color: hc.stageTint

                            // Subtle ambient corner radiance
                            Rectangle {
                                x: -24; y: -24; width: 110; height: 110; radius: 55
                                color: hc.accentColor
                                opacity: 0.09
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 15
                                spacing: 2

                                Text {
                                    text: calView.cal.dayStr
                                    color: hc.monthOffset === 0 ? hc.accentColor : hc.textPrimary
                                    font.family: "Georgia"
                                    font.pixelSize: 44
                                    font.bold: true
                                    lineHeight: 0.9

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

                            // Subtle year progress hairline + month steppers at bottom
                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                anchors.bottomMargin: 12
                                spacing: 8

                                Column {
                                    width: parent.width
                                    spacing: 3
                                    Text {
                                        text: calView.cal.yearPct + "% of " + calView.cal.yearStr
                                        color: hc.textMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                    }
                                    Rectangle {
                                        width: parent.width; height: 3; radius: 1.5; color: "#1AFFFFFF"
                                        Rectangle {
                                            width: Math.round(parent.width * calView.cal.yearFrac)
                                            height: parent.height; radius: 1.5; color: hc.accentColor
                                        }
                                    }
                                }

                                Row {
                                    spacing: 6
                                    Rectangle {
                                        width: 26; height: 22; radius: 5
                                        color: prevMoMa.containsMouse ? "#1EFFFFFF" : "#0DFFFFFF"
                                        border.width: 1; border.color: hc.ruleColor
                                        Text { anchors.centerIn: parent; text: "‹"; color: hc.textSub; font.family: "Inter"; font.pixelSize: 14 }
                                        MouseArea { id: prevMoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hc.monthOffset -= 1 }
                                    }
                                    Rectangle {
                                        width: 26; height: 22; radius: 5
                                        color: nextMoMa.containsMouse ? "#1EFFFFFF" : "#0DFFFFFF"
                                        border.width: 1; border.color: hc.ruleColor
                                        Text { anchors.centerIn: parent; text: "›"; color: hc.textSub; font.family: "Inter"; font.pixelSize: 14 }
                                        MouseArea { id: nextMoMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hc.monthOffset += 1 }
                                    }
                                }
                            }
                        }

                        Rectangle { anchors.left: calLeft.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: hc.ruleColor }

                        // Right Day Matrix
                        Column {
                            anchors.left: calLeft.right
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 13
                            anchors.rightMargin: 13
                            spacing: 5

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
                                            opacity: index >= 5 ? 0.82 : 0.9
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                    }
                                }
                            }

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
                                        height: 24
                                        radius: 6
                                        color: modelData.today ? hc.accentColor : (dCellMa.containsMouse && modelData.cur ? "#14FFFFFF" : "transparent")
                                        Behavior on color { ColorAnimation { duration: 90 } }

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

                                        MouseArea { id: dCellMa; anchors.fill: parent; hoverEnabled: true }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 2. SPEAKER — MACHINED ROTARY KNOB + 0–100% LADDER + PRESETS
                    // =====================================================
                    Item {
                        id: audioView
                        readonly property bool active: hc.mode === "audio"
                        anchors.fill: parent
                        opacity: active ? 1.0 : 0.0
                        visible: opacity > 0.01
                        enabled: active
                        transform: Translate {
                            x: audioView.active ? 0 : (-14 * hc.slideDir)
                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                        }
                        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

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
                            return out.slice(0, 2);
                        }

                        // Left Machined Rotary Encoder Stage (134px)
                        Rectangle {
                            id: audioLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 134
                            color: hc.stageTint

                            // Soft ambient breathing glow behind encoder
                            Rectangle {
                                anchors.centerIn: parent
                                width: 114; height: 114; radius: 57
                                color: hc.volMuted ? "#e0524c" : hc.accentColor
                                opacity: hc.volMuted ? 0.09 : (0.06 + 0.10 * Math.min(1.0, hc.volPct / 100.0))
                                Behavior on opacity { NumberAnimation { duration: 220 } }
                                Behavior on color { ColorAnimation { duration: 220 } }
                            }

                            // Illuminated 21-LED 270° Bezel + 0–100% Arc
                            Canvas {
                                id: volCanvas
                                anchors.centerIn: parent
                                width: 112
                                height: 112
                                antialiasing: true

                                property real frac: Math.max(0, Math.min(1, hc.volPct / 100.0))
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
                                    var r = 45;
                                    var startA = Math.PI * 0.75;
                                    var sweep = Math.PI * 1.5;

                                    // 21 radial LED ticks around bezel (0% to 100% exact!)
                                    for (var i = 0; i <= 20; i++) {
                                        var t = i / 20.0;
                                        var a = startA + sweep * t;
                                        var lit = !muted && frac >= (t - 0.02);
                                        var r0 = r + 3;
                                        var r1 = r + (i % 5 === 0 ? 8.5 : 6.5);
                                        ctx.beginPath();
                                        ctx.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0);
                                        ctx.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1);
                                        ctx.lineWidth = (i % 5 === 0) ? 2.0 : 1.5;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = lit ? String(colAccent) : "rgba(255,255,255,0.12)";
                                        ctx.stroke();
                                    }

                                    // Precision track groove
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r - 3, startA, startA + sweep, false);
                                    ctx.lineWidth = 3.2;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = "rgba(255,255,255,0.09)";
                                    ctx.stroke();

                                    // Active filled arc (100% = full 270°)
                                    if (frac > 0.004) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r - 3, startA, startA + sweep * frac, false);
                                        ctx.lineWidth = 3.2;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = muted ? "#e0524c" : String(colAccent);
                                        ctx.stroke();
                                    }
                                }
                            }

                            // Machined Anodized Physical Knob Cap with Brushed Sheen + Rotating Pip
                            Rectangle {
                                id: knobCap
                                anchors.centerIn: parent
                                width: 70
                                height: 70
                                radius: 35
                                color: "#111115"
                                border.width: 1
                                border.color: knobMa.containsMouse ? "#38FFFFFF" : "#20FFFFFF"
                                scale: knobMa.pressed ? 0.95 : 1.0
                                Behavior on scale { NumberAnimation { duration: 100 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                // Brushed metallic diagonal light sheen
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 35
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#1EFFFFFF" }
                                        GradientStop { position: 0.45; color: "transparent" }
                                        GradientStop { position: 1.0; color: "#12000000" }
                                    }
                                }

                                // Rotating indicator pip (135° at 0% -> 405° at 100%)
                                Item {
                                    anchors.fill: parent
                                    rotation: 135 + 270 * Math.max(0, Math.min(1, hc.volPct / 100.0))
                                    Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutExpo } }

                                    Rectangle {
                                        x: parent.width - 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5; height: 2.5; radius: 1.25
                                        color: hc.volMuted ? "#e0524c" : hc.accentColor
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 0

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: hc.volMuted ? "󰝟" : String(hc.volPct)
                                        color: hc.volMuted ? "#e0524c" : hc.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: hc.volMuted ? 18 : 19
                                        font.bold: true
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: hc.volMuted ? "MUTE" : "dB"
                                        visible: hc.volMuted
                                        color: "#e0524c"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 8
                                        font.bold: true
                                    }
                                }
                            }

                            MouseArea {
                                id: knobMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: hc.toggleMute()
                                onWheel: function(w) {
                                    hc.setVol((hc.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                }
                            }
                        }

                        Rectangle { anchors.left: audioLeft.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: hc.ruleColor }

                        // Right Studio Deck (Zero dead void: Header + 0–100% Scrubber + Detents/Outputs)
                        ColumnLayout {
                            anchors.left: audioLeft.right
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 14
                            spacing: 10

                            // Output Header + Kind Badge
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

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
                                        text: hc.sinkKind(hc.defaultSink) + (hc.volMuted ? " · Muted" : "")
                                        color: hc.volMuted ? "#e0524c" : hc.textMuted
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                    }
                                }

                                // Live mute pill
                                Rectangle {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: 7
                                    color: hc.volMuted ? "#2CE0524C" : (audMuteMa.containsMouse ? "#1CFFFFFF" : "#0EFFFFFF")
                                    border.width: 1
                                    border.color: hc.volMuted ? "#66E0524C" : hc.ruleColor
                                    Text {
                                        anchors.centerIn: parent
                                        text: hc.volMuted ? "󰝟" : "󰕾"
                                        color: hc.volMuted ? "#e0524c" : hc.accentColor
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }
                                    MouseArea {
                                        id: audMuteMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.toggleMute()
                                    }
                                }
                            }

                            // Exact 0–100% 20-Bar Tactile Gain Scrubber (100% fills ALL 20 bars!)
                            Item {
                                id: gainLadder
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36

                                Row {
                                    anchors.fill: parent
                                    spacing: 4

                                    Repeater {
                                        model: 20
                                        delegate: Item {
                                            required property int index
                                            readonly property real norm: (index + 1) / 20.0
                                            readonly property real curFrac: Math.max(0, Math.min(1, hc.volPct / 100.0))
                                            readonly property bool lit: !hc.volMuted && curFrac >= (norm - 0.02)
                                            width: Math.max(4, Math.floor((gainLadder.width - 19 * 4) / 20))
                                            height: gainLadder.height

                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: parent.width
                                                height: Math.round(8 + (parent.height - 10) * (0.26 + 0.74 * parent.norm))
                                                radius: 2
                                                color: parent.lit ? hc.accentColor : "#19FFFFFF"
                                                opacity: parent.lit ? (0.72 + 0.28 * parent.norm) : 1.0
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
                                        hc.setVol(Math.max(0.0, Math.min(1.0, mx / gainLadder.width)));
                                    }
                                    onPressed: function(ev) { hc.dragging = true; applyX(ev.x); }
                                    onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                    onReleased: hc.dragging = false
                                    onWheel: function(w) {
                                        hc.setVol((hc.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // Bottom Row: Multi-sink switcher if 2+ sinks, otherwise 4 tactile gain detents (25 · 50 · 75 · 100)
                            RowLayout {
                                visible: audioView.sinks.length <= 1
                                Layout.fillWidth: true
                                spacing: 5

                                Repeater {
                                    model: [25, 50, 75, 100]
                                    delegate: Rectangle {
                                        id: detBtn
                                        required property int modelData
                                        readonly property bool act: !hc.volMuted && Math.abs(hc.volPct - modelData) <= 3
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 26
                                        radius: 6
                                        color: act ? hc.accentColor : (detMa.containsMouse ? "#1CFFFFFF" : "#0DFFFFFF")
                                        border.width: 1
                                        border.color: act ? hc.accentColor : hc.ruleColor
                                        Behavior on color { ColorAnimation { duration: 110 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: detBtn.modelData + "%"
                                            color: detBtn.act ? hc.fgOnAccent : hc.textSub
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: detBtn.act
                                        }

                                        MouseArea {
                                            id: detMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.setVol(detBtn.modelData / 100.0)
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                visible: audioView.sinks.length > 1
                                Layout.fillWidth: true
                                spacing: 5

                                Repeater {
                                    model: audioView.sinks
                                    delegate: Rectangle {
                                        id: sPill
                                        required property var modelData
                                        readonly property bool act: hc.defaultSink && modelData && hc.defaultSink.id === modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 26
                                        radius: 6
                                        color: act ? hc.accentAura : (sPillMa.containsMouse ? "#18FFFFFF" : "#0DFFFFFF")
                                        border.width: 1
                                        border.color: act ? hc.accentColor : hc.ruleColor
                                        Behavior on color { ColorAnimation { duration: 110 } }

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 12
                                            horizontalAlignment: Text.AlignHCenter
                                            text: hc.cleanSinkName(sPill.modelData)
                                            color: sPill.act ? hc.textPrimary : hc.textMuted
                                            font.family: "Inter"
                                            font.pixelSize: 10
                                            font.weight: sPill.act ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        MouseArea {
                                            id: sPillMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (sPill.modelData) Pipewire.preferredDefaultAudioSink = sPill.modelData
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // 3. WI-FI — LIVE SWEEPING RADAR DISH + SIGNAL DECK
                    // =====================================================
                    Item {
                        id: wifiView
                        readonly property bool active: hc.mode === "wifi"
                        anchors.fill: parent
                        opacity: active ? 1.0 : 0.0
                        visible: opacity > 0.01
                        enabled: active
                        transform: Translate {
                            x: wifiView.active ? 0 : (-14 * hc.slideDir)
                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                        }
                        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                        // Left Radar Instrument Stage (134px)
                        Rectangle {
                            id: wifiLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 134
                            color: hc.stageTint

                            // Soft ambient signal glow
                            Rectangle {
                                anchors.centerIn: parent
                                width: 108; height: 108; radius: 54
                                color: hc.accentColor
                                opacity: hc.liveNet.connected ? 0.12 : 0.03
                                Behavior on opacity { NumberAnimation { duration: 260 } }
                            }

                            // Concentric radar dish + rotating live sweep beam
                            Item {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -6
                                width: 92
                                height: 92

                                // Outer precision radar rings
                                Repeater {
                                    model: [90, 68, 46, 24]
                                    delegate: Rectangle {
                                        required property int modelData
                                        required property int index
                                        readonly property int thresh: (3 - index) * 25 + 10
                                        readonly property bool lit: hc.liveNet.connected && hc.liveNet.signal >= thresh
                                        anchors.centerIn: parent
                                        width: modelData; height: modelData; radius: modelData / 2
                                        color: "transparent"
                                        border.width: lit ? 1.4 : 1
                                        border.color: lit ? hc.accentColor : "#1AFFFFFF"
                                        opacity: lit ? (0.40 + (3 - index) * 0.14) : 0.65
                                    }
                                }

                                // Crosshair hairline axes
                                Rectangle { anchors.centerIn: parent; width: 88; height: 1; color: "#10FFFFFF" }
                                Rectangle { anchors.centerIn: parent; width: 1; height: 88; color: "#10FFFFFF" }

                                // Live sweeping radar beam (runs gently only while wifi card is visible & connected)
                                Canvas {
                                    id: sweepBeam
                                    anchors.fill: parent
                                    visible: hc.liveNet.connected
                                    antialiasing: true

                                    property color colAccent: hc.accentColor
                                    onColAccentChanged: requestPaint()
                                    Component.onCompleted: requestPaint()

                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        var cx = width / 2, cy = height / 2;
                                        ctx.beginPath();
                                        ctx.moveTo(cx, cy);
                                        ctx.arc(cx, cy, 43, -Math.PI * 0.68, -Math.PI * 0.48, false);
                                        ctx.closePath();
                                        ctx.fillStyle = String(colAccent);
                                        ctx.globalAlpha = 0.22;
                                        ctx.fill();

                                        ctx.globalAlpha = 0.85;
                                        ctx.beginPath();
                                        ctx.moveTo(cx, cy);
                                        ctx.lineTo(cx + Math.cos(-Math.PI * 0.48) * 43, cy + Math.sin(-Math.PI * 0.48) * 43);
                                        ctx.lineWidth = 1.5;
                                        ctx.strokeStyle = String(colAccent);
                                        ctx.stroke();
                                    }

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 4200
                                        loops: Animation.Infinite
                                        running: hc.mounted && !hc.closing && wifiView.active && hc.liveNet.connected
                                    }
                                }

                                // Center core emitter node
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 10; height: 10; radius: 5
                                    color: hc.liveNet.connected ? hc.accentColor : "#36FFFFFF"
                                    border.width: 2; border.color: hc.stageTint
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 10
                                text: hc.liveNet.connected
                                    ? (hc.liveNet.kind === "wired" ? "WIRED" : (hc.liveNet.signal + "% SIGNAL"))
                                    : (Networking.wifiEnabled ? "SCANNING" : "RADIO OFF")
                                color: hc.liveNet.connected ? hc.textSub : hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 0.6
                            }
                        }

                        Rectangle { anchors.left: wifiLeft.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: hc.ruleColor }

                        // Right Clean Network Deck
                        ColumnLayout {
                            anchors.left: wifiLeft.right
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 14
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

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
                                            ? (hc.liveNet.kind === "wired" ? "Gigabit Ethernet" : (hc.signalQuality(hc.liveNet.signal) + (hc.netBand !== "" ? (" · " + hc.netBand) : "")))
                                            : (Networking.wifiEnabled ? "Not connected" : "Wi-Fi disabled")
                                        color: hc.liveNet.connected ? hc.accentColor : hc.textMuted
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                    }
                                }

                                // Hardware radio toggle
                                Rectangle {
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 20
                                    radius: 10
                                    color: Networking.wifiEnabled ? hc.accentColor : "#22FFFFFF"
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Networking.wifiEnabled ? (parent.width - width - 3) : 3
                                        width: 14; height: 14; radius: 7
                                        color: Networking.wifiEnabled ? hc.fgOnAccent : "#c8c4bc"
                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                    }
                                }
                            }

                            // 16-segment live signal bar
                            Row {
                                Layout.fillWidth: true
                                spacing: 3

                                Repeater {
                                    model: 16
                                    delegate: Rectangle {
                                        required property int index
                                        readonly property bool lit: hc.liveNet.connected && hc.liveNet.signal >= Math.round((index + 1) * (100.0 / 16.0) - 3)
                                        width: Math.max(4, Math.floor((parent.width - 15 * 3) / 16))
                                        height: 5
                                        radius: 2
                                        color: lit ? hc.accentColor : "#18FFFFFF"
                                        opacity: lit ? (0.65 + 0.35 * (index / 15.0)) : 1.0
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: hc.ruleColor }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Address"; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 11 }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: hc.liveNet.connected ? hc.netIp : "—"
                                        color: hc.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Link"; color: hc.textMuted; font.family: "Inter"; font.pixelSize: 11 }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: hc.liveNet.connected ? (hc.liveNet.kind === "wired" ? "1000 Mb/s" : hc.netRate) : "Offline"
                                        color: hc.textSub
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // =====================================================
                    // 4. BATTERY — 24-SEGMENT ILLUMINATED CORE + SLIDING ROCKER
                    // =====================================================
                    Item {
                        id: batView
                        readonly property bool active: hc.mode === "battery"
                        anchors.fill: parent
                        opacity: active ? 1.0 : 0.0
                        visible: opacity > 0.01
                        enabled: active
                        transform: Translate {
                            x: batView.active ? 0 : (-14 * hc.slideDir)
                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                        }
                        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                        readonly property bool crit: !hc.batCharging && hc.batPct >= 0 && hc.batPct <= 15
                        readonly property bool warn: !hc.batCharging && hc.batPct > 15 && hc.batPct <= 25
                        readonly property color tint: crit ? "#e0524c" : (hc.batCharging ? "#8ec47a" : (warn ? "#e5b567" : hc.accentColor))
                        readonly property int profileIdx: hc.powerProfile === "power-saver" ? 0 : (hc.powerProfile === "performance" ? 2 : 1)

                        // Left 24-Segment Illuminated Power Core (134px)
                        Rectangle {
                            id: batLeft
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 134
                            color: hc.stageTint

                            Rectangle {
                                anchors.centerIn: parent
                                width: 114; height: 114; radius: 57
                                color: batView.tint
                                opacity: 0.11
                                Behavior on color { ColorAnimation { duration: 240 } }
                            }

                            Canvas {
                                id: batCanvas
                                anchors.centerIn: parent
                                width: 112
                                height: 112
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
                                    var segs = 24;
                                    var startA = Math.PI * 0.75;
                                    var sweep = Math.PI * 1.5;
                                    var litCount = Math.round(pct * segs);

                                    for (var i = 0; i < segs; i++) {
                                        var a = startA + sweep * (i / (segs - 1));
                                        var lit = i < litCount;
                                        var r0 = 38;
                                        var r1 = (i % 6 === 0) ? 50 : 48;
                                        ctx.beginPath();
                                        ctx.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0);
                                        ctx.lineTo(cx + Math.cos(a) * r1, cy + Math.sin(a) * r1);
                                        ctx.lineWidth = 3.0;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = lit ? String(gaugeCol) : "rgba(255,255,255,0.11)";
                                        ctx.stroke();
                                    }
                                }
                            }

                            // Brushed Metallic Core Hub
                            Rectangle {
                                anchors.centerIn: parent
                                width: 64; height: 64; radius: 32
                                color: "#111115"
                                border.width: 1; border.color: "#1EFFFFFF"

                                Rectangle {
                                    anchors.fill: parent; radius: 32
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#1AFFFFFF" }
                                        GradientStop { position: 0.5; color: "transparent" }
                                        GradientStop { position: 1.0; color: "#12000000" }
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 0

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: hc.batPct >= 0 ? (hc.batPct + "%") : "—"
                                        color: hc.textPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 17
                                        font.bold: true
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: hc.batCharging ? "󰂄 AC" : "CELL"
                                        color: batView.tint
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 8
                                        font.bold: true
                                    }
                                }
                            }
                        }

                        Rectangle { anchors.left: batLeft.right; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: hc.ruleColor }

                        // Right Power Ledger + Smooth Sliding-Thumb Hardware Rocker
                        ColumnLayout {
                            anchors.left: batLeft.right
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 14
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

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

                            Item { Layout.fillHeight: true }

                            // Smooth Sliding-Thumb 3-Way Hardware Rocker
                            Rectangle {
                                id: rockerTrack
                                visible: hc.powerProfile !== ""
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: 7
                                color: "#0DFFFFFF"
                                border.width: 1
                                border.color: hc.ruleColor

                                // Gliding active thumb pill
                                Rectangle {
                                    y: 2
                                    height: parent.height - 4
                                    width: Math.max(0, (parent.width - 4) / 3)
                                    x: 2 + batView.profileIdx * width
                                    radius: 5
                                    color: hc.accentColor
                                    Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    spacing: 0

                                    Repeater {
                                        model: [
                                            { id: "power-saver", label: "Saver" },
                                            { id: "balanced",    label: "Balanced" },
                                            { id: "performance", label: "Perf" }
                                        ]

                                        delegate: Item {
                                            id: pSeg
                                            required property var modelData
                                            readonly property bool act: hc.powerProfile === modelData.id
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            Text {
                                                anchors.centerIn: parent
                                                text: pSeg.modelData.label
                                                color: pSeg.act ? hc.fgOnAccent : hc.textSub
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: pSeg.act ? Font.DemiBold : Font.Normal
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: hc.setPowerProfile(pSeg.modelData.id)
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
}
