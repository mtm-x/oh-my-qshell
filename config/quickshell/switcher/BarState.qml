import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

Item {
    id: bs

    property var iconCache: ({})

    // Single shared PipeWire default sink tracker
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int volPct: (sink && sink.audio) ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool volMuted: (sink && sink.audio) ? sink.audio.muted : false

    // Single shared UPower battery telemetry
    readonly property var bat: UPower.displayDevice
    readonly property int batPct: (bat && bat.ready) ? Math.round(bat.percentage * 100) : -1
    readonly property bool batCharging: (bat && bat.ready) ? !UPower.onBattery : false
    readonly property bool batPlugged: batCharging && batPct >= 98

    // Single shared Bluetooth adapter telemetry
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btPowered: btAdapter ? btAdapter.enabled : false
    readonly property int btConnectedCount: {
        if (!btAdapter || !btAdapter.enabled || !btAdapter.devices) return 0;
        var devs = btAdapter.devices.values;
        var c = 0;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) c += 1;
        }
        return c;
    }
    readonly property string btIcon: {
        if (!btPowered) return "󰂲";
        return btConnectedCount > 0 ? "󰂱" : "󰂯";
    }

    // Single shared Network state (Ethernet > Wi-Fi > Disconnected)
    readonly property var netInfo: {
        var devs = Networking.devices ? Networking.devices.values : [];
        var wifiDev = null;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (!d) continue;
            if (d.type === DeviceType.Wired && d.connected)
                return { kind: "ethernet", icon: "󰈀", connected: true };
            if (d.type === DeviceType.Wifi)
                wifiDev = d;
        }
        if (wifiDev && Networking.wifiEnabled && wifiDev.connected) {
            var nets = wifiDev.networks ? wifiDev.networks.values : [];
            var pct = 75;
            for (var j = 0; j < nets.length; j++) {
                if (nets[j] && nets[j].connected) {
                    var s = nets[j].signalStrength;
                    pct = (s <= 1.0) ? Math.round(s * 100) : Math.round(s);
                    break;
                }
            }
            var ico = "󰤨";
            if (pct < 20) ico = "󰤯";
            else if (pct < 40) ico = "󰤟";
            else if (pct < 65) ico = "󰤢";
            else if (pct < 85) ico = "󰤥";
            return { kind: "wifi", icon: ico, connected: true };
        }
        return { kind: "disconnected", icon: "󰤭", connected: false };
    }

    // Single shared minute-precision SystemClock
    SystemClock {
        id: sharedClock
        precision: SystemClock.Minutes
    }
    readonly property date now: sharedClock.date || new Date()

    function pad2(n) { return n < 10 ? ("0" + n) : String(n); }
    function formatTime() { return pad2(now.getHours()) + ":" + pad2(now.getMinutes()); }
    function formatHours() { return pad2(now.getHours()); }
    function formatMinutes() { return pad2(now.getMinutes()); }
    function formatNumDate() { return pad2(now.getDate()) + "." + pad2(now.getMonth() + 1); }
    function formatDayNum() { return pad2(now.getDate()); }
    function formatMonthShort() {
        var months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        return months[now.getMonth()];
    }
    function formatShortDate() {
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return months[now.getMonth()] + " " + pad2(now.getDate());
    }

    function volIcon() {
        if (volMuted || volPct === 0) return "󰝟";
        if (volPct < 35) return "󰕿";
        if (volPct < 70) return "󰖀";
        return "󰕾";
    }

    function batIcon() {
        if (batPlugged) return "󰚥";
        if (batCharging) return "󰂄";
        if (batPct >= 90) return "󰁹";
        if (batPct >= 75) return "󰂀";
        if (batPct >= 55) return "󰁾";
        if (batPct >= 35) return "󰁼";
        if (batPct >= 15) return "󰁺";
        return "󰂃";
    }

    function toggleMute() {
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
    }

    function setVolumeFraction(frac) {
        if (sink && sink.audio) {
            var clamped = Math.max(0.0, Math.min(1.0, frac));
            sink.audio.volume = clamped;
            if (sink.audio.muted && clamped > 0) sink.audio.muted = false;
        }
    }

    function activePlayer() {
        var list = Mpris.players ? Mpris.players.values : [];
        if (!list || list.length === 0) return null;
        var fallback = null;
        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            if (!p) continue;
            if (p.isPlaying) return p;
            if (!fallback && (p.trackTitle || "") !== "") fallback = p;
        }
        return fallback;
    }

    function validWindows() {
        var wins = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        var out = [];
        for (var i = 0; i < wins.length; i++) {
            var w = wins[i];
            if (w && w.workspace && w.workspace.id > 0) out.push(w);
        }
        out.sort(function(a, b) {
            return (a.workspace ? a.workspace.id : 999) - (b.workspace ? b.workspace.id : 999);
        });
        return out;
    }

    function resolveIcon(appClass) {
        var raw = (appClass || "").trim();
        if (!raw) return "";
        if (bs.iconCache[raw] !== undefined) return bs.iconCache[raw];
        var norm = /^(kitty-ws-.+|kitty-session.*|floating-kitty|bluetui-window|nmtui-window|tty-clock-window)$/i.test(raw) ? "kitty" : raw;
        var low = norm.toLowerCase();
        var map = {
            "kitty": "kitty",
            "zen": "zen-browser",
            "zen-alpha": "zen-browser",
            "firefoxdeveloperedition": "firefox-developer-edition",
            "code": "visual-studio-code",
            "code-oss": "visual-studio-code",
            "vesktop": "discord",
            "org.kde.dolphin": "system-file-manager",
            "thunar": "Thunar"
        };
        var mapped = map[low] || norm;
        var entry = DesktopEntries.heuristicLookup(mapped);
        var url = (entry && entry.icon)
            ? Quickshell.iconPath(entry.icon, true)
            : Quickshell.iconPath(mapped.toLowerCase(), true);
        bs.iconCache[raw] = url || "";
        return bs.iconCache[raw];
    }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { Hyprland.refreshToplevels(); }
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }
}
