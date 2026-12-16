import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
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
    property color borderColor: "#20FFFFFF"
    property int panelRadius: 12
    property bool blocked: false

    signal hoveredOpened()
    signal openWifiWithSsid(string ssid)

    // Hover state machine (0 KB idle RAM)
    property bool mounted: false
    property bool closing: false
    property bool barHovered: false
    property bool popupHovered: false
    property bool dragging: false

    property string mode: "clock"        // "clock" | "audio" | "wifi" | "battery"
    property string pendingMode: "clock"
    property int slideDir: 1
    property var targetScreen: null
    property int anchorX: 960
    property int anchorY: 44
    property bool sideMode: false

    property int monthOffset: 0
    property date now: new Date()

    // Live telemetry (polled only while mounted)
    property string batWatts: "—"
    property string batHealth: "—"
    property string batExtraLabel: "Cycles"
    property string batExtraVal: "—"
    property string powerProfile: ""
    property bool nightLightOn: false
    property int nightTemp: 4200
    property string netIp: "—"
    property string netRate: "—"
    property string netSsid: ""
    property string netBand: ""

    readonly property int bridgeTop: 10
    readonly property int bridgeLeft: 12
    readonly property int padX: 8

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10

    readonly property bool isCluster: mode === "audio" || mode === "wifi" || mode === "battery"
    readonly property int cardWidth: mode === "clock" ? 292 : 316

    // Fixed Wayland surface ceiling so audio <-> wifi <-> battery NEVER reallocates the surface
    readonly property int maxClusterHeight: 376

    function modeOrder(k) {
        if (k === "clock") return 0;
        if (k === "audio") return 1;
        if (k === "wifi") return 2;
        return 3;
    }

    // Theme-pigmented tonal ladder (no washed-out neutral grey boxes)
    readonly property color surfaceBase: {
        if (themeId === "sumi-ink") return "#F209090C";
        if (themeId === "kintsugi") return "#F20C0C12";
        if (themeId === "nordic") return "#F20E141E";
        if (themeId === "matcha") return "#F30A0E0B";
        if (themeId === "terracotta") return "#F30C0908";
        if (themeId === "yozakura") return "#F2100B12";
        if (themeId === "saffron") return "#F30B0A07";
        return "#F20B0B0F";
    }

    readonly property color tonalBg: {
        if (themeId === "sumi-ink") return "#131318";
        if (themeId === "kintsugi") return "#161621";
        if (themeId === "nordic") return "#17202E";
        if (themeId === "matcha") return "#131B15";
        if (themeId === "terracotta") return "#1A1411";
        if (themeId === "yozakura") return "#1B131E";
        if (themeId === "saffron") return "#17150F";
        return "#15151C";
    }

    readonly property color tonalHover: {
        if (themeId === "sumi-ink") return "#1B1B22";
        if (themeId === "kintsugi") return "#1F1F2D";
        if (themeId === "nordic") return "#202C3E";
        if (themeId === "matcha") return "#1C271F";
        if (themeId === "terracotta") return "#251D19";
        if (themeId === "yozakura") return "#261B2B";
        if (themeId === "saffron") return "#221E15";
        return "#1E1E28";
    }

    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color accentSoftHover: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.24)
    readonly property color cardBorder: "#1AFFFFFF"
    readonly property color hairline: "#12FFFFFF"

    readonly property color textPrimary: {
        if (themeId === "kintsugi") return "#f2f0f8";
        if (themeId === "nordic") return "#edf3fa";
        if (themeId === "matcha") return "#f1efe6";
        if (themeId === "terracotta") return "#f5ede4";
        if (themeId === "yozakura") return "#f8f1f5";
        if (themeId === "saffron") return "#f7f3e6";
        return "#f4f1ea";
    }

    readonly property color textSub: {
        if (themeId === "kintsugi") return "#c2bed2";
        if (themeId === "nordic") return "#b7c7dc";
        if (themeId === "matcha") return "#b9c0b4";
        if (themeId === "terracotta") return "#bfaea0";
        if (themeId === "yozakura") return "#d0beca";
        if (themeId === "saffron") return "#c9c1ad";
        return "#c6c1b8";
    }

    readonly property color textMuted: {
        if (themeId === "kintsugi") return "#7e798f";
        if (themeId === "nordic") return "#75889e";
        if (themeId === "matcha") return "#6e786b";
        if (themeId === "terracotta") return "#75665b";
        if (themeId === "yozakura") return "#927c8b";
        if (themeId === "saffron") return "#7d7664";
        return "#7d7973";
    }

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

    readonly property color batFillColor: {
        if (!batCharging && batPct >= 0 && batPct <= 15) return "#e56b64";
        if (batCharging) return "#8ec47a";
        if (!batCharging && batPct > 15 && batPct <= 25) return "#e5b567";
        return hc.accentColor;
    }

    readonly property string batEtaText: {
        if (!bat || !bat.ready) return "";
        if (batFull) return "Fully charged";
        var sec = batCharging ? bat.timeToFull : bat.timeToEmpty;
        if (!sec || isNaN(sec) || sec < 60 || sec > 172800)
            return batCharging ? "Connected to AC" : "On battery";
        var mins = Math.round(sec / 60);
        var h = Math.floor(mins / 60);
        var m = mins % 60;
        var span = h > 0 ? (h + "h " + m + "m") : (m + "m");
        return batCharging ? (span + " to full") : (span + " remaining");
    }

    // Live Networking + sorted nearby/saved networks
    readonly property var wifiDevice: {
        var devs = Networking.devices ? Networking.devices.values : [];
        for (var i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi)
                return devs[i];
        }
        return null;
    }

    readonly property var liveNet: {
        var devs = Networking.devices ? Networking.devices.values : [];
        for (var i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wired && devs[i].connected)
                return { kind: "wired", connected: true, ssid: "Ethernet", signal: 100 };
        }
        if (hc.wifiDevice && Networking.wifiEnabled && hc.wifiDevice.connected) {
            var nets = hc.wifiDevice.networks ? hc.wifiDevice.networks.values : [];
            var ssid = "";
            var pct = 0;
            for (var j = 0; j < nets.length; j++) {
                if (nets[j] && nets[j].connected) {
                    ssid = nets[j].name || "";
                    pct = hc.netSignalPct(nets[j]);
                    break;
                }
            }
            return { kind: "wifi", connected: true, ssid: ssid || hc.netSsid || "Wi-Fi", signal: pct };
        }
        if (!Networking.wifiEnabled)
            return { kind: "off", connected: false, ssid: "Wi-Fi Off", signal: 0 };
        return { kind: "disconnected", connected: false, ssid: "Disconnected", signal: 0 };
    }

    readonly property var topNetworks: {
        if (!hc.wifiDevice || !Networking.wifiEnabled) return [];
        var raw = hc.wifiDevice.networks ? hc.wifiDevice.networks.values : [];
        var byName = {};
        for (var i = 0; i < raw.length; i++) {
            var n = raw[i];
            if (!n || !n.name || n.name.trim() === "") continue;
            var cur = byName[n.name];
            if (!cur || n.connected || (!cur.connected && hc.netSignalPct(n) > hc.netSignalPct(cur))) {
                byName[n.name] = n;
            }
        }
        var arr = [];
        for (var k in byName) arr.push(byName[k]);
        arr.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.known !== b.known) return a.known ? -1 : 1;
            return hc.netSignalPct(b) - hc.netSignalPct(a);
        });
        return arr.slice(0, 3);
    }

    function netSignalPct(net) {
        if (!net) return 0;
        var s = net.signalStrength;
        var p = (s <= 1.0) ? Math.round(s * 100) : Math.round(s);
        return Math.max(0, Math.min(100, p));
    }

    function netSignalIcon(pct) {
        if (pct < 20) return "󰤯";
        if (pct < 40) return "󰤟";
        if (pct < 65) return "󰤢";
        if (pct < 85) return "󰤥";
        return "󰤨";
    }

    function netIsSecured(net) {
        if (!net) return false;
        return net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe;
    }

    function activateWifiNetwork(net) {
        if (!net) return;
        if (net.connected || net.state === ConnectionState.Connecting) {
            try { net.disconnect(); } catch (e) {}
            return;
        }
        if (net.known || !hc.netIsSecured(net)) {
            try { net.connect(); } catch (e) {}
            return;
        }
        hc.closeNow();
        hc.openWifiWithSsid(net.name || "");
    }

    // Rock-solid Wayland coordinates (right cluster stays pinned so gliding has 0 window jitter)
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
            if (hc.isCluster) return Math.max(12, sh - hc.maxClusterHeight - 28);
            return Math.max(12, Math.min(sh - 320, hc.anchorY));
        }
        return hc.anchorY;
    }

    function enterItem(kind, scr, ax, ay, isSide) {
        if (hc.blocked) return;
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
        interval: 170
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
        interval: 250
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
        interval: 165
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
            nightReadProc.running = false;
            nightReadProc.running = true;
        } else if (kind === "wifi") {
            netProc.running = false;
            netProc.running = true;
        }
    }

    function applyNightLight(enable, kelvin) {
        var k = Math.max(2800, Math.min(6000, Math.round(kelvin / 100) * 100));
        hc.nightTemp = k;
        hc.nightLightOn = !!enable;
        nightSetProc.running = false;
        if (hc.nightLightOn) {
            nightSetProc.command = [
                "sh", "-c",
                "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/night_temp\"; " +
                "if pgrep -x hyprsunset >/dev/null 2>&1; then " +
                "  hyprctl hyprsunset temperature \"$1\" >/dev/null 2>&1 || { pkill -x hyprsunset >/dev/null 2>&1; setsid -f hyprsunset -t \"$1\" >/dev/null 2>&1; }; " +
                "else setsid -f hyprsunset -t \"$1\" >/dev/null 2>&1; fi",
                "sh", String(k)
            ];
        } else {
            nightSetProc.command = [
                "sh", "-c",
                "hyprctl hyprsunset identity >/dev/null 2>&1 || true; pkill -x hyprsunset >/dev/null 2>&1 || true"
            ];
        }
        nightSetProc.running = true;
    }

    Process {
        id: nightReadProc
        running: false
        command: [
            "sh", "-c",
            "on=0; pgrep -x hyprsunset >/dev/null 2>&1 && on=1; " +
            "t=$(cat \"$HOME/.config/hypr-themes/night_temp\" 2>/dev/null || echo 4200); " +
            "printf '%s\\t%s\\n' \"$on\" \"$t\""
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.split("\t");
                if (p.length >= 2) {
                    hc.nightLightOn = (p[0].trim() === "1");
                    var v = parseInt(p[1].trim(), 10);
                    if (!isNaN(v) && v >= 2800 && v <= 6000) hc.nightTemp = v;
                }
            }
        }
    }

    Process {
        id: nightSetProc
        running: false
    }

    Timer {
        id: nightApplyDebounce
        interval: 80
        repeat: false
        onTriggered: hc.applyNightLight(hc.nightLightOn, hc.nightTemp)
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

    function volIcon(muted, pct) {
        if (muted || pct === 0) return "󰝟";
        if (pct < 35) return "󰕿";
        if (pct < 70) return "󰖀";
        return "󰕾";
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

    function signalQuality(pct) {
        if (pct >= 80) return "Excellent";
        if (pct >= 60) return "Good";
        if (pct >= 35) return "Fair";
        return "Weak";
    }

    function isoWeekNumber(dt) {
        var d = new Date(Date.UTC(dt.getFullYear(), dt.getMonth(), dt.getDate()));
        var dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        var yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }

    function calendarData() {
        var base = new Date(hc.now.getFullYear(), hc.now.getMonth() + hc.monthOffset, 1);
        var year = base.getFullYear();
        var month = base.getMonth();
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        var shortMonths = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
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
            monthYear: months[month] + " " + year,
            todayLine: days[hc.now.getDay()] + ", " + todayD + " " + shortMonths[todayM],
            weekLabel: "W" + hc.isoWeekNumber(hc.now),
            cells: cells
        };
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

    // ── ZERO-RAM LAZYLOADED LIQUID-MORPHING POPOUT ──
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

            // Fixed transparent canvas for right cluster -> zero Wayland buffer reallocation while card.height morphs!
            implicitWidth: hc.cardWidth + (hc.sideMode ? (hc.bridgeLeft + 8) : (hc.padX * 2))
            implicitHeight: hc.maxClusterHeight + (hc.sideMode ? 12 : (hc.bridgeTop + 12))

            // Input mask tracks exact animated card + hover bridge so clicks outside the card pass straight through
            mask: Region {
                item: hoverZone
            }

            // Root item owns HoverHandler so child MouseAreas never steal hover; Region mask clips events to hoverZone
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

                Item {
                    id: hoverZone
                    x: hc.sideMode ? 0 : card.x
                    y: hc.sideMode ? card.y : 0
                    width: hc.sideMode ? (card.x + card.width) : card.width
                    height: hc.sideMode ? card.height : (Math.max(0, card.y) + card.height)
                }

                // Dynamic height morphing inside fixed PanelWindow
                readonly property int activeContentHeight: {
                    if (hc.mode === "clock") return Math.ceil(calCol.implicitHeight) + 32;
                    if (hc.mode === "audio") return Math.ceil(audioCol.implicitHeight) + 32;
                    if (hc.mode === "wifi") return Math.ceil(wifiCol.implicitHeight) + 32;
                    return Math.ceil(batCol.implicitHeight) + 32;
                }

                ClippingRectangle {
                    id: card
                    property bool entered: false
                    x: hc.sideMode ? (hc.closing ? (hc.bridgeLeft - 10) : (entered ? hc.bridgeLeft : (hc.bridgeLeft - 14))) : hc.padX
                    y: {
                        if (hc.sideMode) {
                            if (hc.isCluster) return Math.max(4, popWin.implicitHeight - card.height - 8);
                            return 4;
                        }
                        return hc.closing ? (hc.bridgeTop - 8) : (entered ? hc.bridgeTop : (hc.bridgeTop - 12));
                    }
                    width: hc.cardWidth
                    height: Math.max(72, Math.min(hc.maxClusterHeight, parent.activeContentHeight))
                    radius: hc.cardRadius
                    color: hc.surfaceBase
                    border.width: 1
                    border.color: hc.cardBorder

                    opacity: hc.closing ? 0.0 : (entered ? 1.0 : 0.0)
                    scale: hc.closing ? 0.96 : (entered ? 1.0 : 0.95)
                    transformOrigin: hc.sideMode ? Item.Left : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                    Behavior on opacity { NumberAnimation { duration: hc.closing ? 130 : 185; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                    Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    Behavior on y { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }

                // Subtle top edge glass catchlight
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: hc.cardRadius
                    anchors.rightMargin: hc.cardRadius
                    height: 1
                    color: "#18FFFFFF"
                    z: 20
                }

                // =====================================================
                // 1. CALENDAR (Calm Editorial Month Sheet — No Clock)
                // =====================================================
                Item {
                    id: calView
                    readonly property bool active: hc.mode === "clock"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: calCol.implicitHeight + 32
                    opacity: active ? 1.0 : 0.0
                    visible: opacity > 0.01
                    enabled: active
                    transform: Translate {
                        x: calView.active ? 0 : (-12 * hc.slideDir)
                        Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }

                    readonly property var cal: hc.calendarData()

                    ColumnLayout {
                        id: calCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 10

                        // Month Header + Subtle Step Controls
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                Layout.fillWidth: true
                                text: calView.cal.monthYear
                                color: hc.textPrimary
                                font.family: "Inter"
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                visible: hc.monthOffset !== 0
                                Layout.preferredWidth: todayTxt.implicitWidth + 16
                                Layout.preferredHeight: 26
                                radius: hc.isSumi ? 4 : 13
                                color: todayMa.containsMouse ? hc.accentSoftHover : hc.accentSoft
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: todayTxt
                                    anchors.centerIn: parent
                                    text: "Today"
                                    color: hc.accentColor
                                    font.family: "Inter"
                                    font.pixelSize: 11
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
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                radius: hc.isSumi ? 4 : 14
                                color: prevM.containsMouse ? hc.tonalHover : hc.tonalBg
                                scale: prevM.pressed ? 0.92 : 1.0
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "‹"
                                    color: prevM.containsMouse ? hc.textPrimary : hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 16
                                }
                                MouseArea {
                                    id: prevM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hc.monthOffset -= 1
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                radius: hc.isSumi ? 4 : 14
                                color: nextM.containsMouse ? hc.tonalHover : hc.tonalBg
                                scale: nextM.pressed ? 0.92 : 1.0
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "›"
                                    color: nextM.containsMouse ? hc.textPrimary : hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 16
                                }
                                MouseArea {
                                    id: nextM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hc.monthOffset += 1
                                }
                            }
                        }

                        // Weekday Strip
                        Grid {
                            Layout.fillWidth: true
                            columns: 7
                            Repeater {
                                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                                delegate: Item {
                                    required property string modelData
                                    required property int index
                                    width: Math.floor((hc.cardWidth - 32) / 7)
                                    height: 20
                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.modelData
                                        color: parent.index >= 5 ? hc.textMuted : hc.textSub
                                        opacity: parent.index >= 5 ? 0.72 : 0.82
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }
                            }
                        }

                        // 6×7 Day Matrix
                        Grid {
                            Layout.fillWidth: true
                            columns: 7
                            Repeater {
                                model: calView.cal.cells
                                delegate: Item {
                                    required property var modelData
                                    width: Math.floor((hc.cardWidth - 32) / 7)
                                    height: 30

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 28
                                        height: 28
                                        radius: hc.isSumi ? 4 : 14
                                        color: parent.modelData.today
                                            ? Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, 0.22)
                                            : (dayMa.containsMouse && parent.modelData.cur ? hc.tonalHover : "transparent")
                                        border.width: parent.modelData.today ? 1 : 0
                                        border.color: Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, 0.65)
                                        Behavior on color { ColorAnimation { duration: 110 } }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: parent.modelData.day
                                        color: {
                                            if (parent.modelData.today) return hc.textPrimary;
                                            if (!parent.modelData.cur) return hc.textMuted;
                                            return parent.modelData.wknd ? hc.textSub : hc.textPrimary;
                                        }
                                        opacity: parent.modelData.cur ? 1.0 : 0.30
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: parent.modelData.today ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        id: dayMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                    }
                                }
                            }
                        }

                        // Quiet Footer Line
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: hc.hairline
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: calView.cal.todayLine
                                color: hc.textSub
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            Text {
                                text: calView.cal.weekLabel
                                color: hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                // =====================================================
                // 2. SPEAKER (Tactile Capsule Slider + Clean Output Switcher)
                // =====================================================
                Item {
                    id: audioView
                    readonly property bool active: hc.mode === "audio"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: audioCol.implicitHeight + 32
                    opacity: active ? 1.0 : 0.0
                    visible: opacity > 0.01
                    enabled: active
                    transform: Translate {
                        x: audioView.active ? 0 : (hc.modeOrder(hc.mode) > 1 ? -14 : 14)
                        Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }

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

                    // Wheel adjusts volume anywhere inside the speaker card
                    WheelHandler {
                        onWheel: function(ev) {
                            hc.setVol((hc.volPct / 100.0) + (ev.angleDelta.y > 0 ? 0.05 : -0.05));
                        }
                    }

                    ColumnLayout {
                        id: audioCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 14

                        // Header: Mute Squircle + Output Label + Clean %
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: hc.isSumi ? 4 : 13
                                color: hc.volMuted
                                    ? (muteMa.containsMouse ? "#38E56B64" : "#24E56B64")
                                    : (muteMa.containsMouse ? hc.accentSoftHover : hc.accentSoft)
                                scale: muteMa.pressed ? 0.93 : 1.0
                                Behavior on color { ColorAnimation { duration: 130 } }
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: hc.volIcon(hc.volMuted, hc.volPct)
                                    color: hc.volMuted ? "#e56b64" : hc.accentColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 16
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                }

                                MouseArea {
                                    id: muteMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: hc.toggleMute()
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.cleanSinkName(hc.defaultSink)
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.sinkKind(hc.defaultSink) + (hc.volMuted ? " · Muted" : "")
                                    color: hc.volMuted ? "#e56b64" : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }

                            Text {
                                text: hc.volMuted ? "Muted" : (hc.volPct + "%")
                                color: hc.volMuted ? hc.textMuted : hc.textPrimary
                                font.family: "Inter"
                                font.pixelSize: 16
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                            }
                        }

                        // Lush Tactile Capsule Volume Slider (Exact 0–100%, Zero Extra Bars)
                        ClippingRectangle {
                            id: volTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: hc.isSumi ? 4 : 18
                            color: hc.tonalBg

                            readonly property real frac: Math.max(0.0, Math.min(1.0, hc.volPct / 100.0))

                            Rectangle {
                                id: volFill
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: volTrack.frac <= 0.005 ? 0 : Math.max(parent.height, Math.round(volTrack.width * volTrack.frac))
                                radius: volTrack.radius
                                color: hc.volMuted ? "#4AFFFFFF" : hc.accentColor
                                opacity: hc.volMuted ? 0.35 : 1.0

                                Behavior on width {
                                    NumberAnimation {
                                        duration: hc.dragging ? 35 : 180
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on color { ColorAnimation { duration: 150 } }
                                Behavior on opacity { NumberAnimation { duration: 150 } }

                                // Subtle tactile vertical handle pill nestled inside active edge
                                Rectangle {
                                    visible: volFill.width >= 34
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: volDragMa.pressed ? 16 : 12
                                    radius: 1.5
                                    color: hc.fgOnAccent
                                    opacity: hc.volMuted ? 0.5 : 0.72
                                    Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                }
                            }

                            MouseArea {
                                id: volDragMa
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                function applyX(mx) {
                                    if (volTrack.width <= 0) return;
                                    hc.setVol(Math.max(0.0, Math.min(1.0, mx / volTrack.width)));
                                }
                                onPressed: function(ev) { hc.dragging = true; applyX(ev.x); }
                                onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                onReleased: hc.dragging = false
                                onWheel: function(w) {
                                    hc.setVol((hc.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                }
                            }
                        }

                        // Output Device Switcher (shown ONLY when 2+ output sinks exist)
                        Rectangle {
                            visible: audioView.sinks.length > 1
                            Layout.fillWidth: true
                            Layout.preferredHeight: sinkCol.implicitHeight + 8
                            radius: hc.trayRadius
                            color: hc.tonalBg

                            ColumnLayout {
                                id: sinkCol
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 2

                                Repeater {
                                    model: audioView.sinks
                                    delegate: Rectangle {
                                        id: sinkRow
                                        required property var modelData
                                        readonly property bool isAct: hc.defaultSink && modelData && hc.defaultSink.id === modelData.id
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 34
                                        radius: hc.innerRadius
                                        color: isAct
                                            ? hc.accentSoft
                                            : (sinkMa.containsMouse ? hc.tonalHover : "transparent")
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Text {
                                                text: hc.sinkKind(sinkRow.modelData) === "Bluetooth" ? "󰂯" : (hc.sinkKind(sinkRow.modelData) === "Display" ? "󰍹" : "󰕾")
                                                color: sinkRow.isAct ? hc.accentColor : hc.textMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 13
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: hc.cleanSinkName(sinkRow.modelData)
                                                color: sinkRow.isAct ? hc.textPrimary : hc.textSub
                                                font.family: "Inter"
                                                font.pixelSize: 12
                                                font.weight: sinkRow.isAct ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                visible: sinkRow.isAct
                                                text: "󰄬"
                                                color: hc.accentColor
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 13
                                            }
                                        }

                                        MouseArea {
                                            id: sinkMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (sinkRow.modelData) Pipewire.preferredDefaultAudioSink = sinkRow.modelData
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =====================================================
                // 3. WI-FI (Clean Control Sheet + Live Network Switcher)
                // =====================================================
                Item {
                    id: wifiView
                    readonly property bool active: hc.mode === "wifi"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: wifiCol.implicitHeight + 32
                    opacity: active ? 1.0 : 0.0
                    visible: opacity > 0.01
                    enabled: active
                    transform: Translate {
                        x: wifiView.active ? 0 : (hc.modeOrder(hc.mode) > 2 ? -14 : 14)
                        Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }

                    ColumnLayout {
                        id: wifiCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 12

                        // Header: Icon Squircle + SSID + Tactile Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: hc.isSumi ? 4 : 13
                                color: hc.liveNet.connected ? hc.accentSoft : hc.tonalBg
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: hc.liveNet.kind === "wired"
                                        ? "󰈀"
                                        : (hc.liveNet.connected ? hc.netSignalIcon(hc.liveNet.signal) : "󰤭")
                                    color: hc.liveNet.connected ? hc.accentColor : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 16
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.liveNet.ssid
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (!hc.liveNet.connected)
                                            return Networking.wifiEnabled ? "Not connected" : "Radio off";
                                        if (hc.liveNet.kind === "wired")
                                            return "Ethernet · Connected";
                                        var band = hc.netBand !== "" ? (hc.netBand + " · ") : "";
                                        return band + hc.liveNet.signal + "% · " + hc.signalQuality(hc.liveNet.signal);
                                    }
                                    color: hc.liveNet.connected ? hc.textSub : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            // Smooth M3-style tactile toggle switch
                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: Networking.wifiEnabled ? hc.accentColor : hc.tonalHover
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Rectangle {
                                    y: 3
                                    width: wifiToggleMa.pressed ? 21 : 18
                                    height: 18
                                    radius: 9
                                    x: Networking.wifiEnabled ? (parent.width - width - 3) : 3
                                    color: Networking.wifiEnabled ? hc.fgOnAccent : hc.textSub
                                    Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                                    Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: wifiToggleMa
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                }
                            }
                        }

                        // Quiet IP + Link Rate Pill (only when connected)
                        Rectangle {
                            visible: hc.liveNet.connected
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: hc.innerRadius
                            color: hc.tonalBg

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                Text {
                                    text: hc.netIp
                                    color: hc.textSub
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: hc.liveNet.kind === "wired" ? "1000 Mb/s" : hc.netRate
                                    color: hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // Live Nearby & Saved Networks (One-Click Connect/Disconnect)
                        Rectangle {
                            visible: Networking.wifiEnabled && hc.topNetworks.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: netListCol.implicitHeight + 8
                            radius: hc.trayRadius
                            color: hc.tonalBg

                            ColumnLayout {
                                id: netListCol
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 2

                                Repeater {
                                    model: hc.topNetworks
                                    delegate: Rectangle {
                                        id: netRow
                                        required property var modelData
                                        readonly property bool isConn: !!modelData && modelData.connected
                                        readonly property bool isBusy: !!modelData && (modelData.state === ConnectionState.Connecting || modelData.state === ConnectionState.Disconnecting)
                                        readonly property int pct: hc.netSignalPct(modelData)

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        radius: hc.innerRadius
                                        color: isConn
                                            ? hc.accentSoft
                                            : (netRowMa.containsMouse ? hc.tonalHover : "transparent")
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            Text {
                                                text: hc.netSignalIcon(netRow.pct)
                                                color: netRow.isConn ? hc.accentColor : hc.textSub
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 14
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: netRow.modelData ? netRow.modelData.name : ""
                                                color: netRow.isConn ? hc.textPrimary : hc.textSub
                                                font.family: "Inter"
                                                font.pixelSize: 12
                                                font.weight: netRow.isConn ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                visible: !netRow.isConn && hc.netIsSecured(netRow.modelData)
                                                text: "󰌾"
                                                color: hc.textMuted
                                                opacity: 0.7
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                text: {
                                                    if (netRow.isBusy) return "…";
                                                    if (netRow.isConn) return "󰄬";
                                                    if (netRow.modelData && netRow.modelData.known) return "Saved";
                                                    return netRow.pct + "%";
                                                }
                                                color: netRow.isConn ? hc.accentColor : hc.textMuted
                                                font.family: netRow.isConn ? "JetBrainsMono Nerd Font" : "Inter"
                                                font.pixelSize: netRow.isConn ? 13 : 11
                                            }
                                        }

                                        MouseArea {
                                            id: netRowMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.activateWifiNetwork(netRow.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =====================================================
                // 4. BATTERY (Sculpted Charge Pill + Tactile Profile Tiles)
                // =====================================================
                Item {
                    id: batView
                    readonly property bool active: hc.mode === "battery"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: batCol.implicitHeight + 32
                    opacity: active ? 1.0 : 0.0
                    visible: opacity > 0.01
                    enabled: active
                    transform: Translate {
                        x: batView.active ? 0 : 14
                        Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }

                    readonly property int activeProfIdx: {
                        if (hc.powerProfile === "power-saver") return 0;
                        if (hc.powerProfile === "performance") return 2;
                        return 1;
                    }

                    ColumnLayout {
                        id: batCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 12

                        // Header: Crisp Percentage + Status/ETA + Subtle Wattage Pill
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                spacing: 4
                                Text {
                                    text: hc.batPct >= 0 ? (hc.batPct + "%") : "—"
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 26
                                    font.weight: Font.Bold
                                    font.features: ({ "tnum": 1 })
                                }
                                Text {
                                    visible: hc.batCharging
                                    text: "󱐋"
                                    color: "#8ec47a"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 15
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.batFull ? "Fully Charged" : (hc.batCharging ? "Charging" : "On Battery")
                                    color: hc.batCharging ? "#8ec47a" : hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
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

                            Rectangle {
                                visible: hc.batWatts !== "—"
                                Layout.preferredWidth: wattTxt.implicitWidth + 16
                                Layout.preferredHeight: 24
                                radius: hc.isSumi ? 4 : 12
                                color: hc.tonalBg

                                Text {
                                    id: wattTxt
                                    anchors.centerIn: parent
                                    text: hc.batWatts
                                    color: hc.textSub
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // Sculpted Horizontal Energy Bar (Clean Capsule, Zero Ticks)
                        ClippingRectangle {
                            id: batTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 10
                            radius: hc.isSumi ? 2 : 5
                            color: hc.tonalBg

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: hc.batPct >= 0 ? Math.max(parent.height, Math.round(batTrack.width * Math.min(1.0, hc.batPct / 100.0))) : 0
                                radius: batTrack.radius
                                color: hc.batFillColor
                                Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }
                        }

                        // Quiet Health & Cycles Inline Row
                        RowLayout {
                            visible: hc.batHealth !== "—" || hc.batExtraVal !== "—"
                            Layout.fillWidth: true

                            Text {
                                text: "Health " + hc.batHealth
                                color: hc.textMuted
                                font.family: "Inter"
                                font.pixelSize: 11
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: hc.batExtraLabel + " " + hc.batExtraVal
                                color: hc.textMuted
                                font.family: "Inter"
                                font.pixelSize: 11
                            }
                        }

                        // Tactile Power Profile Tray (Sliding Accent Pill + 3 Icon Tiles)
                        Rectangle {
                            id: profTray
                            visible: hc.powerProfile !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: 58
                            radius: hc.trayRadius
                            color: hc.tonalBg

                            readonly property real segW: (width - 8) / 3.0

                            // Fluid spring-sliding accent tile
                            Rectangle {
                                y: 4
                                x: 4 + batView.activeProfIdx * profTray.segW
                                width: profTray.segW
                                height: profTray.height - 8
                                radius: hc.innerRadius
                                color: Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, 0.20)
                                border.width: 1
                                border.color: Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, 0.58)
                                Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.margins: 4

                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "Saver", ico: "󰌪" },
                                        { id: "balanced", label: "Balanced", ico: "󰾅" },
                                        { id: "performance", label: "Perf", ico: "󰓅" }
                                    ]
                                    delegate: Item {
                                        id: pTile
                                        required property var modelData
                                        readonly property bool act: hc.powerProfile === modelData.id
                                        width: profTray.segW
                                        height: profTray.height - 8

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: hc.innerRadius
                                            color: (!pTile.act && pTileMa.containsMouse) ? hc.tonalHover : "transparent"
                                            Behavior on color { ColorAnimation { duration: 110 } }
                                        }

                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 3
                                            scale: pTileMa.pressed ? 0.94 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: pTile.modelData.ico
                                                color: pTile.act ? hc.accentColor : (pTileMa.containsMouse ? hc.textPrimary : hc.textSub)
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 15
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: pTile.modelData.label
                                                color: pTile.act ? hc.textPrimary : (pTileMa.containsMouse ? hc.textPrimary : hc.textMuted)
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: pTile.act ? Font.DemiBold : Font.Medium
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }
                                        }

                                        MouseArea {
                                            id: pTileMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.setPowerProfile(pTile.modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        // Quiet Hairline + Night Light (hyprsunset) Control
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: hc.hairline
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Text {
                                    text: "󰖔"
                                    color: hc.nightLightOn ? "#e5b567" : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 15
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: "Night Light"
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                Text {
                                    text: hc.nightLightOn ? (hc.nightTemp + "K") : "Off"
                                    color: hc.nightLightOn ? "#e5b567" : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }

                                // M3 tactile pill switch
                                Rectangle {
                                    Layout.preferredWidth: 40
                                    Layout.preferredHeight: 22
                                    radius: hc.isSumi ? 4 : 11
                                    color: hc.nightLightOn ? "#e5b567" : hc.tonalHover
                                    Behavior on color { ColorAnimation { duration: 160 } }

                                    Rectangle {
                                        y: 3
                                        width: nightMa.pressed ? 19 : 16
                                        height: 16
                                        radius: hc.isSumi ? 3 : 8
                                        x: hc.nightLightOn ? (parent.width - width - 3) : 3
                                        color: hc.nightLightOn ? "#0b0a07" : hc.textSub
                                        Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                                        Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        id: nightMa
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.applyNightLight(!hc.nightLightOn, hc.nightTemp)
                                    }
                                }
                            }

                            // Warm-Kelvin Capsule Slider (only rendered while Night Light is ON)
                            ClippingRectangle {
                                id: nightTrack
                                visible: hc.nightLightOn
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                radius: hc.isSumi ? 4 : 11
                                color: hc.tonalBg

                                readonly property real warmth: Math.max(0.0, Math.min(1.0, (6000 - hc.nightTemp) / 3200.0))

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Math.max(parent.height, Math.round(nightTrack.width * nightTrack.warmth))
                                    radius: nightTrack.radius
                                    color: "#e5b567"
                                    Behavior on width { NumberAnimation { duration: nightDrag.pressed ? 35 : 160; easing.type: Easing.OutExpo } }
                                }

                                MouseArea {
                                    id: nightDrag
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function applyX(mx) {
                                        if (nightTrack.width <= 0) return;
                                        var frac = Math.max(0.0, Math.min(1.0, mx / nightTrack.width));
                                        var k = Math.round((6000 - frac * 3200) / 100) * 100;
                                        hc.nightTemp = Math.max(2800, Math.min(6000, k));
                                        nightApplyDebounce.restart();
                                    }
                                    onPressed: function(ev) { hc.dragging = true; applyX(ev.x); }
                                    onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                    onReleased: hc.dragging = false
                                    onWheel: function(w) {
                                        var delta = w.angleDelta.y > 0 ? -200 : 200;
                                        hc.nightTemp = Math.max(2800, Math.min(6000, hc.nightTemp + delta));
                                        nightApplyDebounce.restart();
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
