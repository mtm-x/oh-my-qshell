import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Item {
    id: hc

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#20FFFFFF"
    property int panelRadius: 12
    property bool blocked: false

    signal hoveredOpened()
    signal openWifiWithSsid(string ssid)
    signal toggleTask(string taskId)
    signal focusTask(string taskId, int focusMins)

    Component.onCompleted: hc.refreshAgenda()

    // Hover + click-pin state machine (0 KB idle RAM)
    property bool mounted: false
    property bool closing: false
    property bool pinned: false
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
    property string selectedDate: ""
    property string agendaTab: "day"      // "day" | "week"
    property bool agendaUserToggle: false
    property bool agendaForceOpen: false
    property bool agendaHasSources: false
    property var agendaMonthDates: ({})
    property var agendaEvents: []
    property var agendaNextUp: null
    property int agendaNextGapMins: 0
    property int agendaNowEpoch: 0
    property var agendaTimezones: []
    property string agendaBuf: ""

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
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int trayRadius: isSumi ? 3 : 8
    readonly property int innerRadius: isSumi ? 2 : 6

    readonly property bool isCluster: mode === "audio" || mode === "bluetooth" || mode === "wifi" || mode === "battery"
    readonly property bool agendaHasAnyData: agendaHasSources || agendaEvents.length > 0 || agendaTimezones.length > 0
    readonly property bool showAgendaPane: mode === "clock" && (agendaUserToggle ? agendaForceOpen : agendaHasAnyData)
    readonly property int calLeftWidth: 260
    readonly property int calRightWidth: 255
    readonly property int maxClockWidth: 576
    readonly property int surfaceCardWidth: mode === "clock" ? maxClockWidth : 316
    readonly property int cardWidth: mode === "clock" ? (showAgendaPane ? maxClockWidth : 292) : 316

    // Fixed Wayland surface ceiling so audio <-> wifi <-> battery NEVER reallocates the surface
    readonly property int maxClusterHeight: 376

    function modeOrder(k) {
        if (k === "clock") return 0;
        if (k === "audio") return 1;
        if (k === "bluetooth") return 2;
        if (k === "wifi") return 3;
        return 4;
    }

    // Pitch-black surfaces subtly pigmented by active theme
    readonly property color surfaceBase: tokens ? tokens.surfaceGlass : "#F0050507"
    readonly property color tonalBg: tokens ? tokens.surfaceElevated : "#FF070709"
    readonly property color tonalHover: "#0EFFFFFF"

    readonly property color accentSoft: "#10FFFFFF"
    readonly property color accentSoftHover: "#16FFFFFF"
    readonly property color cardBorder: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color hairline: "#14FFFFFF"

    readonly property color textPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color textSub: tokens ? tokens.fgSecondary : "#b4aea4"
    readonly property color textMuted: tokens ? tokens.fgMuted : "#7c766d"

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

    // Live Bluetooth adapter + top connected/paired devices
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btPowered: btAdapter ? btAdapter.enabled : false
    readonly property var topBtDevices: {
        if (!btAdapter || !btAdapter.enabled || !btAdapter.devices) return [];
        var raw = btAdapter.devices.values;
        var arr = [];
        for (var i = 0; i < raw.length; i++) {
            var d = raw[i];
            if (!d) continue;
            if (!d.connected && !d.paired && !d.pairing) continue;
            arr.push(d);
        }
        arr.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            var na = (a.name || a.deviceName || a.address || "");
            var nb = (b.name || b.deviceName || b.address || "");
            return na.localeCompare(nb);
        });
        return arr.slice(0, 3);
    }
    readonly property int btConnectedCount: {
        if (!btAdapter || !btAdapter.enabled || !btAdapter.devices) return 0;
        var raw = btAdapter.devices.values;
        var c = 0;
        for (var i = 0; i < raw.length; i++) {
            if (raw[i] && raw[i].connected) c += 1;
        }
        return c;
    }

    function btDeviceIcon(dev) {
        if (!dev) return "󰂯";
        var ico = String(dev.icon || "").toLowerCase();
        if (ico.indexOf("headset") !== -1 || ico.indexOf("headphone") !== -1 || ico.indexOf("audio") !== -1) return "󰋋";
        if (ico.indexOf("mouse") !== -1) return "󰍽";
        if (ico.indexOf("keyboard") !== -1) return "󰌌";
        if (ico.indexOf("phone") !== -1) return "󰏲";
        if (ico.indexOf("gaming") !== -1 || ico.indexOf("joystick") !== -1) return "󰊗";
        return "󰂯";
    }

    function btBatteryPct(dev) {
        if (!dev || !dev.batteryAvailable) return -1;
        var b = dev.battery;
        if (isNaN(b) || b < 0) return -1;
        return b <= 1.0 ? Math.round(b * 100) : Math.round(b);
    }

    function activateBtDevice(dev) {
        if (!dev) return;
        try {
            if (dev.connected) dev.disconnect();
            else dev.connect();
        } catch (e) {}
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

    // Rock-solid Wayland coordinates (pinned to fixed surfaceCardWidth so Wayland NEVER reallocates buffers!)
    readonly property int clampedLeft: {
        var sw = (hc.targetScreen && hc.targetScreen.width > 0) ? hc.targetScreen.width : 1920;
        if (hc.sideMode) {
            return Math.max(4, Math.min(sw - hc.surfaceCardWidth - hc.bridgeLeft - 10, hc.anchorX));
        }
        var totalW = hc.surfaceCardWidth + hc.padX * 2;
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
        if (hc.pinned && hc.mounted) return;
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
                if (kind === "clock") {
                    hc.selectedDate = hc.isoDate(hc.now);
                    hc.agendaTab = "day";
                }
                hc.refreshTelemetry(kind);
            }
            return;
        }
        if (kind === "clock") {
            hc.monthOffset = 0;
            hc.now = new Date();
            hc.selectedDate = hc.isoDate(hc.now);
            hc.agendaTab = "day";
            hc.refreshAgenda();
        }
        openTimer.restart();
    }

    function pinItem(kind, scr, ax, ay, isSide) {
        if (hc.mounted && hc.pinned && hc.mode === kind) {
            hc.closeNow();
            return;
        }
        openTimer.stop();
        closeTimer.stop();
        unloadTimer.stop();
        hc.pinned = true;
        hc.closing = false;
        hc.pendingMode = kind;
        if (scr) hc.targetScreen = scr;
        hc.sideMode = !!isSide;
        if (ax >= 0) hc.anchorX = ax;
        if (ay >= 0) hc.anchorY = ay;
        hc.slideDir = (hc.modeOrder(kind) >= hc.modeOrder(hc.mode)) ? 1 : -1;
        hc.mode = kind;
        hc.monthOffset = 0;
        hc.now = new Date();
        if (kind === "clock") {
            hc.selectedDate = hc.isoDate(hc.now);
            hc.agendaTab = "day";
        }
        hc.mounted = true;
        hc.hoveredOpened();
        hc.refreshTelemetry(kind);
    }

    function leaveItem() {
        hc.barHovered = false;
        openTimer.stop();
        if (hc.mounted && !hc.pinned && !hc.popupHovered && !hc.dragging)
            closeTimer.restart();
    }

    function closeNow() {
        openTimer.stop();
        closeTimer.stop();
        hc.pinned = false;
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
                if (hc.mode === "clock") {
                    hc.selectedDate = hc.isoDate(hc.now);
                    hc.agendaTab = "day";
                }
                hc.closing = false;
                hc.mounted = true;
                hc.hoveredOpened();
                if (hc.mode !== "clock") hc.refreshTelemetry(hc.mode);
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (!hc.pinned && !hc.barHovered && !hc.popupHovered && !hc.dragging) {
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
                hc.agendaUserToggle = false;
            }
        }
    }

    Timer {
        interval: 8000
        running: hc.mounted && (hc.mode === "battery" || hc.mode === "wifi")
        repeat: true
        onTriggered: hc.refreshTelemetry(hc.mode)
    }

    function refreshTelemetry(kind) {
        if (kind === "clock") {
            hc.refreshAgenda();
        } else if (kind === "battery") {
            batProc.running = false;
            batProc.running = true;
            nightReadProc.running = false;
            nightReadProc.running = true;
        } else if (kind === "wifi") {
            netProc.running = false;
            netProc.running = true;
        }
    }

    function pad2(n) { return (n < 10 ? "0" : "") + n; }

    function isoDate(d) {
        return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
    }

    function visibleMonthIso() {
        var base = new Date(hc.now.getFullYear(), hc.now.getMonth() + hc.monthOffset, 1);
        return base.getFullYear() + "-" + pad2(base.getMonth() + 1);
    }

    function refreshAgenda() {
        hc.agendaBuf = "";
        agendaProc.running = false;
        agendaProc.command = [
            "sh", "-c",
            "python3 \"$HOME/.config/personal_scripts/agenda-fetch.py\" --query --month \"$1\"",
            "sh", hc.visibleMonthIso()
        ];
        agendaProc.running = true;
    }

    function openExternalUrl(url) {
        if (!url) return;
        hc.closeNow();
        urlOpenProc.running = false;
        urlOpenProc.command = ["xdg-open", url];
        urlOpenProc.running = true;
    }

    function selectCalendarCell(cell) {
        if (!cell || !cell.iso) return;
        hc.selectedDate = cell.iso;
        hc.agendaTab = "day";
        if (!cell.cur && cell.monthDelta) {
            hc.monthOffset += cell.monthDelta;
        }
    }

    function formatDayHeading(iso) {
        var todayIso = hc.isoDate(hc.now);
        var tmrw = new Date(hc.now.getFullYear(), hc.now.getMonth(), hc.now.getDate() + 1);
        var tmrwIso = hc.isoDate(tmrw);
        if (!iso || iso === todayIso) return "Today";
        if (iso === tmrwIso) return "Tomorrow";
        var p = iso.split("-");
        if (p.length !== 3) return iso;
        var dt = new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1, parseInt(p[2], 10));
        var dows = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        var mos = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return dows[dt.getDay()] + ", " + dt.getDate() + " " + mos[dt.getMonth()];
    }

    readonly property string activeSelectedDate: hc.selectedDate !== "" ? hc.selectedDate : hc.isoDate(hc.now)

    readonly property var selectedDayItems: {
        var target = hc.activeSelectedDate;
        var out = [];
        for (var i = 0; i < hc.agendaEvents.length; i++) {
            var ev = hc.agendaEvents[i];
            if (ev && ev.date === target) out.push(ev);
        }
        return out;
    }

    readonly property var horizonDisplayRows: {
        var today = new Date(hc.now.getFullYear(), hc.now.getMonth(), hc.now.getDate());
        var startIso = hc.isoDate(today);
        var endDate = new Date(today.getFullYear(), today.getMonth(), today.getDate() + 6);
        var endIso = hc.isoDate(endDate);
        var out = [];
        var lastDate = "";
        for (var i = 0; i < hc.agendaEvents.length; i++) {
            var ev = hc.agendaEvents[i];
            if (!ev || ev.date < startIso || ev.date > endIso) continue;
            if (ev.date !== lastDate) {
                lastDate = ev.date;
                out.push({ isHeader: true, iso: ev.date, label: hc.formatDayHeading(ev.date) });
            }
            out.push({ isHeader: false, item: ev });
        }
        return out;
    }

    onMonthOffsetChanged: {
        if (hc.mounted && hc.mode === "clock") hc.refreshAgenda();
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
        var prevBase = new Date(year, month - 1, 1);
        var prevY = prevBase.getFullYear();
        var prevM = prevBase.getMonth();
        for (var i = firstDow - 1; i >= 0; i--) {
            var pd = daysInPrev - i;
            cells.push({
                day: pd,
                cur: false,
                today: false,
                wknd: false,
                monthDelta: -1,
                iso: prevY + "-" + hc.pad2(prevM + 1) + "-" + hc.pad2(pd)
            });
        }
        for (var d = 1; d <= daysInMonth; d++) {
            var col = (firstDow + d - 1) % 7;
            cells.push({
                day: d,
                cur: true,
                today: (year === todayY && month === todayM && d === todayD),
                wknd: (col >= 5),
                monthDelta: 0,
                iso: year + "-" + hc.pad2(month + 1) + "-" + hc.pad2(d)
            });
        }
        var nextBase = new Date(year, month + 1, 1);
        var nextY = nextBase.getFullYear();
        var nextM = nextBase.getMonth();
        var nextD = 1;
        while (cells.length < 42) {
            cells.push({
                day: nextD,
                cur: false,
                today: false,
                wknd: false,
                monthDelta: 1,
                iso: nextY + "-" + hc.pad2(nextM + 1) + "-" + hc.pad2(nextD)
            });
            nextD++;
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
    Process { id: urlOpenProc; running: false }

    Process {
        id: agendaProc
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { hc.agendaBuf += chunk; }
        }
        onExited: {
            var raw = hc.agendaBuf.trim();
            if (!raw) return;
            try {
                var parsed = JSON.parse(raw);
                hc.agendaHasSources = !!parsed.hasSources;
                hc.agendaMonthDates = parsed.monthDates || {};
                hc.agendaEvents = Array.isArray(parsed.events) ? parsed.events : [];
                hc.agendaNextUp = parsed.nextUp || null;
                hc.agendaNextGapMins = parsed.nextGapMins || 0;
                hc.agendaNowEpoch = parsed.nowEpoch || 0;
                hc.agendaTimezones = Array.isArray(parsed.timezones) ? parsed.timezones : [];
            } catch (e) {}
        }
    }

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
            WlrLayershell.keyboardFocus: hc.pinned ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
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

            // Fixed transparent canvas -> zero Wayland buffer reallocation while card.width / card.height morphs!
            implicitWidth: hc.surfaceCardWidth + (hc.sideMode ? (hc.bridgeLeft + 8) : (hc.padX * 2))
            implicitHeight: hc.maxClusterHeight + (hc.sideMode ? 12 : (hc.bridgeTop + 12))

            // Input mask tracks exact animated card + hover bridge so clicks outside the card pass straight through
            mask: Region {
                item: hoverZone
            }

            // Root item owns HoverHandler so child MouseAreas never steal hover; Region mask clips events to hoverZone
            Item {
                anchors.fill: parent
                focus: hc.pinned

                Keys.onEscapePressed: {
                    if (hc.pinned) hc.closeNow();
                }

                HoverHandler {
                    onHoveredChanged: {
                        hc.popupHovered = hovered;
                        if (hovered) {
                            closeTimer.stop();
                            unloadTimer.stop();
                            hc.closing = false;
                        } else if (!hc.pinned && !hc.barHovered && !hc.dragging) {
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
                    if (hc.mode === "clock") return Math.ceil(calLeftCol.implicitHeight) + 32;
                    if (hc.mode === "audio") return Math.ceil(audioCol.implicitHeight) + 32;
                    if (hc.mode === "bluetooth") return Math.ceil(btCol.implicitHeight) + 32;
                    if (hc.mode === "wifi") return Math.ceil(wifiCol.implicitHeight) + 32;
                    return Math.ceil(batCol.implicitHeight) + 32;
                }

                ClippingRectangle {
                    id: card
                    property bool entered: false
                    x: {
                        if (hc.sideMode)
                            return hc.closing ? (hc.bridgeLeft - 10) : (entered ? hc.bridgeLeft : (hc.bridgeLeft - 14));
                        if (hc.mode === "clock") {
                            var desiredX = (hc.anchorX - hc.clampedLeft) - Math.round(hc.cardWidth / 2);
                            return Math.max(hc.padX, Math.min(popWin.implicitWidth - hc.padX - hc.cardWidth, desiredX));
                        }
                        return hc.padX;
                    }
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

                    Behavior on width { enabled: card.entered && !hc.closing; NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                    Behavior on opacity { NumberAnimation { duration: hc.closing ? 130 : 185; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
                    Behavior on x { enabled: hc.sideMode || (card.entered && !hc.closing); NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }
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
                // 1. CALENDAR + AGENDA (Editorial Month Sheet + Live Agenda — No Clock)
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
                    readonly property string todayIso: hc.isoDate(hc.now)

                    RowLayout {
                        id: calCol
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.leftMargin: 16
                        anchors.topMargin: 16
                        spacing: 14

                        // ── LEFT PANE: MONTH SHEET (260px) ──
                        ColumnLayout {
                            id: calLeftCol
                            Layout.preferredWidth: hc.calLeftWidth
                            Layout.alignment: Qt.AlignTop
                            spacing: 10

                            // Month Header + Subtle Step Controls + Agenda Toggle
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: 5

                                Text {
                                    Layout.fillWidth: true
                                    text: calView.cal.monthYear
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: hc.monthOffset !== 0 || hc.activeSelectedDate !== calView.todayIso
                                    Layout.preferredWidth: todayTxt.implicitWidth + 12
                                    Layout.preferredHeight: 24
                                    radius: hc.innerRadius
                                    color: todayMa.containsMouse ? hc.tonalHover : "#070709"
                                    border.width: 1
                                    border.color: hc.accentColor
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        id: todayTxt
                                        anchors.centerIn: parent
                                        text: "Today"
                                        color: hc.accentColor
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }

                                    MouseArea {
                                        id: todayMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            hc.monthOffset = 0;
                                            hc.selectedDate = calView.todayIso;
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: hc.innerRadius
                                    color: prevM.containsMouse ? hc.tonalHover : hc.tonalBg
                                    border.width: 1
                                    border.color: hc.hairline
                                    scale: prevM.pressed ? 0.92 : 1.0
                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "‹"
                                        color: prevM.containsMouse ? hc.textPrimary : hc.textSub
                                        font.family: "Inter"
                                        font.pixelSize: 15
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
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: hc.innerRadius
                                    color: nextM.containsMouse ? hc.tonalHover : hc.tonalBg
                                    border.width: 1
                                    border.color: hc.hairline
                                    scale: nextM.pressed ? 0.92 : 1.0
                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "›"
                                        color: nextM.containsMouse ? hc.textPrimary : hc.textSub
                                        font.family: "Inter"
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        id: nextM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.monthOffset += 1
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: hc.innerRadius
                                    color: agTogMa.containsMouse ? hc.tonalHover : "#070709"
                                    border.width: 1
                                    border.color: hc.showAgendaPane ? hc.accentColor : hc.hairline
                                    Behavior on color { ColorAnimation { duration: 110 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰃭"
                                        color: hc.showAgendaPane ? hc.accentColor : (agTogMa.containsMouse ? hc.textPrimary : hc.textMuted)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }
                                    MouseArea {
                                        id: agTogMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            hc.agendaUserToggle = true;
                                            hc.agendaForceOpen = !hc.showAgendaPane;
                                        }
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
                                        width: Math.floor(hc.calLeftWidth / 7)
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

                            // 6×7 Day Matrix (clickable days + razor 2px event ticks)
                            Grid {
                                Layout.fillWidth: true
                                columns: 7
                                Repeater {
                                    model: calView.cal.cells
                                    delegate: Item {
                                        id: dayCell
                                        required property var modelData
                                        readonly property bool isSel: modelData.iso === hc.activeSelectedDate
                                        readonly property var dayMeta: hc.agendaMonthDates[modelData.iso] || null
                                        readonly property bool hasAny: dayMeta !== null && ((dayMeta.events || 0) > 0 || (dayMeta.tasks || 0) > 0)
                                        width: Math.floor(hc.calLeftWidth / 7)
                                        height: 30

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 28
                                            height: 28
                                            radius: hc.innerRadius
                                            color: {
                                                if (dayCell.modelData.today) return "#10FFFFFF";
                                                if (dayCell.isSel) return "#0DFFFFFF";
                                                if (dayMa.containsMouse && dayCell.modelData.cur) return "#08FFFFFF";
                                                return "transparent";
                                            }
                                            border.width: (dayCell.isSel || dayCell.modelData.today) ? 1 : 0
                                            border.color: dayCell.isSel
                                                ? hc.accentColor
                                                : Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, 0.45)
                                            Behavior on color { ColorAnimation { duration: 110 } }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.verticalCenterOffset: dayCell.hasAny ? -2 : 0
                                            text: dayCell.modelData.day
                                            color: {
                                                if (dayCell.modelData.today || dayCell.isSel) return hc.textPrimary;
                                                if (!dayCell.modelData.cur) return hc.textMuted;
                                                return dayCell.modelData.wknd ? hc.textSub : hc.textPrimary;
                                            }
                                            opacity: dayCell.modelData.cur ? 1.0 : 0.30
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: (dayCell.modelData.today || dayCell.isSel) ? Font.Bold : Font.Medium
                                        }

                                        // Razor 2px architectural underline tick (no circular status dots)
                                        Rectangle {
                                            visible: dayCell.hasAny
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 3
                                            width: 10
                                            height: 2
                                            radius: 1
                                            opacity: dayCell.modelData.cur ? 1.0 : 0.35
                                            color: {
                                                if (!dayCell.dayMeta) return hc.accentColor;
                                                if (dayCell.dayMeta.urgent) return "#ef4444";
                                                if (dayCell.dayMeta.mutedOnly) return hc.textMuted;
                                                return hc.accentColor;
                                            }
                                        }

                                        MouseArea {
                                            id: dayMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.selectCalendarCell(dayCell.modelData)
                                        }
                                    }
                                }
                            }

                            // Quiet Footer Line (Next-Up countdown when imminent, else calm Today + ISO Week)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: hc.hairline
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    text: hc.agendaNextUp ? hc.agendaNextUp.label : calView.cal.todayLine
                                    color: hc.agendaNextUp ? hc.accentColor : hc.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: Boolean(hc.agendaNextUp && hc.agendaNextUp.url)
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (hc.agendaNextUp && hc.agendaNextUp.url)
                                                hc.openExternalUrl(hc.agendaNextUp.url);
                                        }
                                    }
                                }

                                Text {
                                    text: calView.cal.weekLabel
                                    color: hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // ── VERTICAL HAIRLINE DIVIDER ──
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: calLeftCol.implicitHeight
                            color: hc.hairline
                            opacity: hc.showAgendaPane ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        }

                        // ── RIGHT PANE: SELECTED DAY / 7-DAY AGENDA (255px) ──
                        ColumnLayout {
                            id: agendaPane
                            Layout.preferredWidth: hc.calRightWidth
                            Layout.preferredHeight: calLeftCol.implicitHeight
                            Layout.maximumHeight: calLeftCol.implicitHeight
                            Layout.fillHeight: false
                            Layout.alignment: Qt.AlignTop
                            spacing: 8
                            opacity: hc.showAgendaPane ? 1.0 : 0.0
                            enabled: hc.showAgendaPane
                            Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                            // Minimal underline tab bar: Selected Day | 7 Days
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                Layout.fillHeight: false

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 14

                                    Item {
                                        readonly property bool sel: hc.agendaTab === "day"
                                        Layout.preferredWidth: dayTabTxt.implicitWidth
                                        Layout.fillHeight: true

                                        Text {
                                            id: dayTabTxt
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: hc.formatDayHeading(hc.activeSelectedDate)
                                            color: parent.sel ? hc.textPrimary : (dayTabMa.containsMouse ? hc.textSub : hc.textMuted)
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: parent.sel ? Font.DemiBold : Font.Normal
                                        }

                                        Rectangle {
                                            visible: parent.sel
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: 2
                                            radius: 1
                                            color: hc.accentColor
                                        }

                                        MouseArea {
                                            id: dayTabMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.agendaTab = "day"
                                        }
                                    }

                                    Item {
                                        readonly property bool sel: hc.agendaTab === "week"
                                        Layout.preferredWidth: weekTabTxt.implicitWidth
                                        Layout.fillHeight: true

                                        Text {
                                            id: weekTabTxt
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "7 Days"
                                            color: parent.sel ? hc.textPrimary : (weekTabMa.containsMouse ? hc.textSub : hc.textMuted)
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: parent.sel ? Font.DemiBold : Font.Normal
                                        }

                                        Rectangle {
                                            visible: parent.sel
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: 2
                                            radius: 1
                                            color: hc.accentColor
                                        }

                                        MouseArea {
                                            id: weekTabMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: hc.agendaTab = "week"
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        readonly property int cnt: hc.agendaTab === "day"
                                            ? hc.selectedDayItems.length
                                            : hc.horizonDisplayRows.filter(function(r) { return !r.isHeader; }).length
                                        visible: cnt > 0
                                        text: String(cnt)
                                        color: hc.textMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: hc.hairline
                            }

                            // Scrollable flat agenda rows
                            Flickable {
                                id: agendaFlick
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                contentWidth: width
                                contentHeight: agendaListCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                SlimScrollBar { target: agendaFlick }

                                Column {
                                    id: agendaListCol
                                    width: agendaFlick.width - (agendaFlick.contentHeight > agendaFlick.height + 1 ? 8 : 0)
                                    spacing: 2

                                    // Empty state (clean typography, zero filler boxes)
                                    Column {
                                        visible: (hc.agendaTab === "day" && hc.selectedDayItems.length === 0)
                                                 || (hc.agendaTab === "week" && hc.horizonDisplayRows.length === 0)
                                        width: parent.width
                                        topPadding: 72
                                        spacing: 4

                                        Text {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: hc.agendaTab === "day" ? "Clear day" : "Nothing scheduled"
                                            color: hc.textMuted
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            visible: !hc.agendaHasSources && hc.agendaEvents.length === 0
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: "Tag tasks with @today in Focus"
                                            color: hc.textMuted
                                            opacity: 0.65
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }
                                    }

                                    // DAY MODE ROWS
                                    Repeater {
                                        model: hc.agendaTab === "day" ? hc.selectedDayItems : []
                                        delegate: Item {
                                            required property var modelData
                                            width: agendaListCol.width
                                            height: dayRowLoader.item ? dayRowLoader.item.implicitHeight : 0
                                            Loader {
                                                id: dayRowLoader
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                property var evData: parent.modelData
                                                sourceComponent: agendaItemRow
                                            }
                                        }
                                    }

                                    // 7-DAY HORIZON MODE ROWS
                                    Repeater {
                                        model: hc.agendaTab === "week" ? hc.horizonDisplayRows : []
                                        delegate: Item {
                                            required property var modelData
                                            required property int index
                                            width: agendaListCol.width
                                            height: modelData.isHeader ? 22 : (wkRowLoader.item ? wkRowLoader.item.implicitHeight : 0)

                                            Text {
                                                visible: parent.modelData.isHeader
                                                anchors.left: parent.left
                                                anchors.leftMargin: 4
                                                anchors.bottom: parent.bottom
                                                anchors.bottomMargin: 2
                                                text: parent.modelData.isHeader ? parent.modelData.label : ""
                                                color: parent.modelData.iso === calView.todayIso ? hc.accentColor : hc.textMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }

                                            Loader {
                                                id: wkRowLoader
                                                visible: !parent.modelData.isHeader
                                                active: !parent.modelData.isHeader
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                property var evData: parent.modelData.isHeader ? null : parent.modelData.item
                                                sourceComponent: agendaItemRow
                                            }
                                        }
                                    }
                                }
                            }

                            // Optional remote time-zone strip (hidden when unconfigured)
                            Rectangle {
                                visible: hc.agendaTimezones.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: hc.hairline
                            }

                            Item {
                                visible: hc.agendaTimezones.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18
                                Layout.fillHeight: false

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 10

                                    Repeater {
                                        model: hc.agendaTimezones
                                        delegate: Row {
                                            required property var modelData
                                            spacing: 4
                                            Text {
                                                text: parent.modelData.label
                                                color: hc.textMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                text: parent.modelData.time
                                                color: hc.textSub
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.weight: Font.Medium
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                            }
                        }
                    }

                    // Flat borderless agenda row delegate (reused by Day & 7-Day views)
                    Component {
                        id: agendaItemRow

                        Rectangle {
                            id: agRow
                            readonly property var ev: parent ? parent.evData : null
                            readonly property bool isTask: ev && ev.kind === "task"
                            readonly property bool isLive: ev && !ev.allDay && !ev.done && !ev.muted
                                && hc.agendaNowEpoch >= ev.startEpoch && hc.agendaNowEpoch < ev.endEpoch
                            readonly property bool isNext: ev && hc.agendaNextUp && !ev.done && !ev.muted
                                && ev.title === hc.agendaNextUp.title && ev.startEpoch === hc.agendaNextUp.startEpoch
                            readonly property bool highlighted: isLive || isNext
                            readonly property bool hasSub: ev && (
                                (isTask && (ev.start !== "" || ev.source !== ""))
                                || (!isTask && ((ev.end !== "" && !ev.allDay) || ev.source !== ""))
                            )
                            readonly property bool rowHovered: agRowMa.containsMouse || chkMa.containsMouse || pinEvMa.containsMouse

                            implicitHeight: hasSub ? 38 : 28
                            height: implicitHeight
                            radius: hc.innerRadius
                            color: highlighted ? "#10FFFFFF" : (rowHovered ? "#08FFFFFF" : "transparent")
                            Behavior on color { ColorAnimation { duration: 100 } }

                            // 2px vertical left accent mark for active/next-up item
                            Rectangle {
                                visible: agRow.highlighted
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 5
                                anchors.bottomMargin: 5
                                width: 2
                                radius: 1
                                color: hc.accentColor
                            }

                            MouseArea {
                                id: agRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: (agRow.isTask || (agRow.ev && agRow.ev.url)) ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (!agRow.ev) return;
                                    if (agRow.isTask && agRow.ev.taskId) {
                                        hc.toggleTask(agRow.ev.taskId);
                                    } else if (agRow.ev.url) {
                                        hc.openExternalUrl(agRow.ev.url);
                                    }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 8

                                // Left gutter: hairline checkbox for tasks, tabular time for events
                                Item {
                                    Layout.preferredWidth: agRow.isTask ? 16 : 38
                                    Layout.fillHeight: true

                                    Rectangle {
                                        visible: agRow.isTask
                                        anchors.centerIn: parent
                                        width: 14
                                        height: 14
                                        radius: 3
                                        color: (agRow.ev && agRow.ev.done) ? hc.accentColor : "transparent"
                                        border.width: 1
                                        border.color: {
                                            if (!agRow.ev) return "#38FFFFFF";
                                            if (agRow.ev.done) return hc.accentColor;
                                            if (agRow.ev.urgent) return "#ef4444";
                                            return "#38FFFFFF";
                                        }

                                        Text {
                                            visible: Boolean(agRow.ev && agRow.ev.done)
                                            anchors.centerIn: parent
                                            text: "✓"
                                            color: hc.fgOnAccent
                                            font.family: "Inter"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: chkMa
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (agRow.ev && agRow.ev.taskId)
                                                    hc.toggleTask(agRow.ev.taskId);
                                            }
                                        }
                                    }

                                    Text {
                                        visible: !agRow.isTask
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        text: !agRow.ev ? "" : (agRow.ev.allDay ? "ALL" : agRow.ev.start)
                                        color: {
                                            if (!agRow.ev) return hc.textMuted;
                                            if (agRow.highlighted) return hc.accentColor;
                                            if (agRow.ev.allDay || agRow.ev.muted) return hc.textMuted;
                                            return hc.textSub;
                                        }
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.weight: agRow.highlighted ? Font.DemiBold : Font.Normal
                                    }
                                }

                                // Title + quiet metadata line
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: agRow.ev ? agRow.ev.title : ""
                                        color: {
                                            if (!agRow.ev) return hc.textPrimary;
                                            if (agRow.ev.done) return hc.textMuted;
                                            if (agRow.ev.muted) return hc.textMuted;
                                            return hc.textPrimary;
                                        }
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: agRow.highlighted ? Font.DemiBold : Font.Normal
                                        font.strikeout: Boolean(agRow.ev && agRow.ev.done)
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: agRow.hasSub
                                        Layout.fillWidth: true
                                        text: {
                                            if (!agRow.ev) return "";
                                            var parts = [];
                                            if (agRow.isTask) {
                                                if (agRow.ev.start) parts.push(agRow.ev.start);
                                                if (agRow.ev.source) parts.push(agRow.ev.source);
                                            } else {
                                                if (!agRow.ev.allDay && agRow.ev.start && agRow.ev.end)
                                                    parts.push(agRow.ev.start + "–" + agRow.ev.end);
                                                if (agRow.ev.source) parts.push(agRow.ev.source);
                                            }
                                            return parts.join(" · ");
                                        }
                                        color: hc.textMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                // Bare right action glyph: meeting link join OR pin task to Focus timer
                                Text {
                                    visible: Boolean(agRow.ev && !agRow.isTask && agRow.ev.url)
                                    text: "󰌹"
                                    color: agRow.rowHovered ? hc.accentColor : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }

                                Text {
                                    visible: Boolean(agRow.isTask && agRow.ev && !agRow.ev.done && agRow.rowHovered)
                                    text: "󰐃"
                                    color: pinEvMa.containsMouse ? hc.accentColor : hc.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12

                                    MouseArea {
                                        id: pinEvMa
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (agRow.ev && agRow.ev.taskId)
                                                hc.focusTask(agRow.ev.taskId, hc.agendaNextGapMins);
                                        }
                                    }
                                }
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
                        if (hc.mode !== "audio") return [];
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

                        // Header: Bare Mute Glyph + Output Label + Clean %
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Item {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26

                                Text {
                                    anchors.centerIn: parent
                                    text: hc.volIcon(hc.volMuted, hc.volPct)
                                    color: hc.volMuted ? "#e56b64" : (muteMa.containsMouse ? hc.textPrimary : hc.accentColor)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 17
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }

                                MouseArea {
                                    id: muteMa
                                    anchors.fill: parent
                                    anchors.margins: -4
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
                                text: hc.volMuted ? "MUTED" : (hc.volPct + "%")
                                color: hc.volMuted ? "#e56b64" : hc.textPrimary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: hc.volMuted ? 11 : 15
                                font.bold: true
                            }
                        }

                        // Razor Precision Volume Rail (matches AudioPanel & OsdOverlay)
                        Item {
                            id: volTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22

                            readonly property real frac: Math.max(0.0, Math.min(1.0, hc.volPct / 100.0))

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 4
                                radius: 2
                                color: "#1BFFFFFF"

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Math.max(0, Math.round(parent.width * volTrack.frac))
                                    radius: 2
                                    color: hc.volMuted ? "#80E56B64" : hc.accentColor
                                    Behavior on width { NumberAnimation { duration: hc.dragging ? 35 : 140; easing.type: Easing.OutExpo } }
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                }
                            }

                            Rectangle {
                                width: volDragMa.pressed ? 3 : 2
                                height: volDragMa.pressed ? 16 : 14
                                radius: 1
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(volTrack.width - width, Math.round(volTrack.width * volTrack.frac) - width / 2))
                                color: hc.volMuted ? "#e56b64" : "#f4f1ea"
                                Behavior on x { NumberAnimation { duration: hc.dragging ? 35 : 140; easing.type: Easing.OutExpo } }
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

                        // Output Device Switcher (flat borderless rows, shown ONLY when 2+ output sinks exist)
                        ColumnLayout {
                            id: sinkCol
                            visible: audioView.sinks.length > 1
                            Layout.fillWidth: true
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                Layout.bottomMargin: 4
                                color: hc.hairline
                            }

                            Repeater {
                                model: audioView.sinks
                                delegate: Rectangle {
                                    id: sinkRow
                                    required property var modelData
                                    readonly property bool isAct: hc.defaultSink && modelData && hc.defaultSink.id === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    radius: hc.innerRadius
                                    color: isAct
                                        ? "#10FFFFFF"
                                        : (sinkMa.containsMouse ? "#08FFFFFF" : "transparent")
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Rectangle {
                                        visible: sinkRow.isAct
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 6
                                        anchors.bottomMargin: 6
                                        width: 2
                                        radius: 1
                                        color: hc.accentColor
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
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

                        // Header: Bare Glyph + SSID + Minimal ON/OFF Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                Layout.preferredWidth: 22
                                horizontalAlignment: Text.AlignHCenter
                                text: hc.liveNet.kind === "wired"
                                    ? "󰈀"
                                    : (hc.liveNet.connected ? hc.netSignalIcon(hc.liveNet.signal) : "󰤭")
                                color: hc.liveNet.connected ? hc.accentColor : hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 17
                                Behavior on color { ColorAnimation { duration: 150 } }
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

                            // Soft tonal Wi-Fi toggle (matches WifiPanel/BluetoothPanel)
                            Rectangle {
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 26
                                radius: hc.innerRadius
                                color: Networking.wifiEnabled
                                    ? Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, wifiToggleMa.containsMouse ? 0.24 : 0.16)
                                    : (wifiToggleMa.containsMouse ? "#18FFFFFF" : "#10FFFFFF")
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: Networking.wifiEnabled ? "On" : "Off"
                                    color: Networking.wifiEnabled ? hc.accentColor : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: wifiToggleMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                }
                            }
                        }

                        // Quiet IP Inline Row (only when connected)
                        RowLayout {
                            visible: hc.liveNet.connected && hc.netIp !== "—"
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: hc.netIp
                                color: hc.textMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }

                            Item { Layout.fillWidth: true }
                        }

                        // Live Nearby & Saved Networks (flat borderless rows)
                        ColumnLayout {
                            id: netListCol
                            visible: Networking.wifiEnabled && hc.topNetworks.length > 0
                            Layout.fillWidth: true
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                Layout.bottomMargin: 4
                                color: hc.hairline
                            }

                            Repeater {
                                model: hc.topNetworks
                                delegate: Rectangle {
                                    id: netRow
                                    required property var modelData
                                    readonly property bool isConn: !!modelData && modelData.connected
                                    readonly property bool isBusy: !!modelData && (modelData.state === ConnectionState.Connecting || modelData.state === ConnectionState.Disconnecting)
                                    readonly property int pct: hc.netSignalPct(modelData)

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: hc.innerRadius
                                    color: isConn
                                        ? "#10FFFFFF"
                                        : (netRowMa.containsMouse ? "#08FFFFFF" : "transparent")
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Rectangle {
                                        visible: netRow.isConn
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 6
                                        anchors.bottomMargin: 6
                                        width: 2
                                        radius: 1
                                        color: hc.accentColor
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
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

                // =====================================================
                // 3B. BLUETOOTH (Adapter Toggle + Paired/Connected Devices)
                // =====================================================
                Item {
                    id: btView
                    readonly property bool active: hc.mode === "bluetooth"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: btCol.implicitHeight + 32
                    opacity: active ? 1.0 : 0.0
                    visible: opacity > 0.01
                    enabled: active
                    transform: Translate {
                        x: btView.active ? 0 : (hc.slideDir * -14)
                        Behavior on x { NumberAnimation { duration: 230; easing.type: Easing.OutExpo } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 175; easing.type: Easing.OutCubic } }

                    ColumnLayout {
                        id: btCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 10

                        // Header: Bare Glyph + Status + Soft Tonal Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: !hc.btPowered ? "󰂲" : (hc.btConnectedCount > 0 ? "󰂱" : "󰂯")
                                color: hc.btConnectedCount > 0 ? hc.accentColor : (hc.btPowered ? hc.textPrimary : hc.textMuted)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 17
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: "Bluetooth"
                                    color: hc.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (!hc.btAdapter) return "No adapter";
                                        if (!hc.btPowered) return "Radio off";
                                        if (hc.btConnectedCount > 0)
                                            return hc.btConnectedCount + (hc.btConnectedCount === 1 ? " device connected" : " devices connected");
                                        return hc.topBtDevices.length > 0 ? "Ready" : "No paired devices";
                                    }
                                    color: hc.btConnectedCount > 0 ? hc.textSub : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                visible: hc.btAdapter !== null
                                Layout.preferredWidth: 42
                                Layout.preferredHeight: 26
                                radius: hc.innerRadius
                                color: hc.btPowered
                                    ? Qt.rgba(hc.accentColor.r, hc.accentColor.g, hc.accentColor.b, btToggleMa.containsMouse ? 0.24 : 0.16)
                                    : (btToggleMa.containsMouse ? "#18FFFFFF" : "#10FFFFFF")
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: hc.btPowered ? "On" : "Off"
                                    color: hc.btPowered ? hc.accentColor : hc.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: btToggleMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (hc.btAdapter) {
                                            try { hc.btAdapter.enabled = !hc.btAdapter.enabled; } catch (e) {}
                                        }
                                    }
                                }
                            }
                        }

                        // Paired / Connected Devices (flat borderless rows)
                        ColumnLayout {
                            visible: hc.btPowered && hc.topBtDevices.length > 0
                            Layout.fillWidth: true
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                Layout.bottomMargin: 4
                                color: hc.hairline
                            }

                            Repeater {
                                model: hc.topBtDevices
                                delegate: Rectangle {
                                    id: btDevRow
                                    required property var modelData
                                    readonly property bool isConn: !!modelData && modelData.connected
                                    readonly property bool isBusy: !!modelData && (modelData.state === BluetoothDeviceState.Connecting || modelData.pairing)
                                    readonly property int batVal: hc.btBatteryPct(modelData)

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: hc.innerRadius
                                    color: isConn
                                        ? "#10FFFFFF"
                                        : (btDevMa.containsMouse ? "#08FFFFFF" : "transparent")
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Rectangle {
                                        visible: btDevRow.isConn
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 6
                                        anchors.bottomMargin: 6
                                        width: 2
                                        radius: 1
                                        color: hc.accentColor
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: hc.btDeviceIcon(btDevRow.modelData)
                                            color: btDevRow.isConn ? hc.accentColor : hc.textSub
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 13
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: btDevRow.modelData ? (btDevRow.modelData.name || btDevRow.modelData.deviceName || btDevRow.modelData.address || "Device") : ""
                                            color: btDevRow.isConn ? hc.textPrimary : hc.textSub
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: btDevRow.isConn ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: btDevRow.isConn && btDevRow.batVal >= 0
                                            text: btDevRow.batVal + "%"
                                            color: hc.textMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            text: btDevRow.isBusy ? "…" : (btDevRow.isConn ? "󰄬" : "Connect")
                                            color: btDevRow.isConn ? hc.accentColor : hc.textMuted
                                            font.family: btDevRow.isConn ? "JetBrainsMono Nerd Font" : "Inter"
                                            font.pixelSize: btDevRow.isConn ? 13 : 11
                                        }
                                    }

                                    MouseArea {
                                        id: btDevMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.activateBtDevice(btDevRow.modelData)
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

                            Text {
                                visible: hc.batWatts !== "—"
                                text: hc.batWatts
                                color: hc.textSub
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                            }
                        }

                        // Razor 4px Charge Rail
                        Rectangle {
                            id: batTrack
                            Layout.fillWidth: true
                            Layout.preferredHeight: 4
                            radius: 1
                            color: "#1BFFFFFF"
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: hc.batPct >= 0 ? Math.round(batTrack.width * Math.min(1.0, hc.batPct / 100.0)) : 0
                                radius: 1
                                color: hc.batFillColor
                                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                                Behavior on color { ColorAnimation { duration: 160 } }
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

                        // Minimal Underline Power Profile Tabs
                        Item {
                            id: profTray
                            visible: hc.powerProfile !== ""
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34

                            readonly property real segW: width / 3.0

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: hc.hairline
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                x: batView.activeProfIdx * profTray.segW
                                width: profTray.segW
                                height: 2
                                color: hc.accentColor
                                Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                            }

                            Row {
                                anchors.fill: parent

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
                                        height: profTray.height

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 5

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: pTile.modelData.ico
                                                color: pTile.act ? hc.accentColor : (pTileMa.containsMouse ? hc.textPrimary : hc.textMuted)
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 13
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: pTile.modelData.label
                                                color: pTile.act ? hc.textPrimary : (pTileMa.containsMouse ? hc.textPrimary : hc.textMuted)
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: pTile.act ? Font.DemiBold : Font.Normal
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

                                // Single soft tonal Night Light toggle (shows Kelvin when on, Off when off — zero duplicate status)
                                Rectangle {
                                    Layout.preferredWidth: hc.nightLightOn ? 54 : 42
                                    Layout.preferredHeight: 24
                                    radius: hc.innerRadius
                                    color: hc.nightLightOn
                                        ? Qt.rgba(0.90, 0.71, 0.40, nightMa.containsMouse ? 0.24 : 0.16)
                                        : (nightMa.containsMouse ? "#18FFFFFF" : "#10FFFFFF")
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: hc.nightLightOn ? (hc.nightTemp + "K") : "Off"
                                        color: hc.nightLightOn ? "#e5b567" : hc.textMuted
                                        font.family: hc.nightLightOn ? "JetBrainsMono Nerd Font" : "Inter"
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }

                                    MouseArea {
                                        id: nightMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: hc.applyNightLight(!hc.nightLightOn, hc.nightTemp)
                                    }
                                }
                            }

                            // Razor 3px Precision Kelvin Rail (only rendered while Night Light is ON)
                            Item {
                                id: nightTrack
                                visible: hc.nightLightOn
                                Layout.fillWidth: true
                                Layout.preferredHeight: 18

                                readonly property real warmth: Math.max(0.0, Math.min(1.0, (6000 - hc.nightTemp) / 3200.0))

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 3
                                    radius: 1
                                    color: "#1BFFFFFF"

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(0, Math.round(parent.width * nightTrack.warmth))
                                        radius: 1
                                        color: "#e5b567"
                                        Behavior on width { NumberAnimation { duration: nightDrag.pressed ? 35 : 140; easing.type: Easing.OutExpo } }
                                    }
                                }

                                // 2x10 vertical hardware notch
                                Rectangle {
                                    width: nightDrag.pressed ? 3 : 2
                                    height: nightDrag.pressed ? 12 : 10
                                    radius: 1
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(nightTrack.width - width, Math.round(nightTrack.width * nightTrack.warmth) - width / 2))
                                    color: "#f4f1ea"
                                    Behavior on x { NumberAnimation { duration: nightDrag.pressed ? 35 : 140; easing.type: Easing.OutExpo } }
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
