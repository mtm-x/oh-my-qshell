import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Item {
    id: nc

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#f4f1ea"
    property color fgOnAccent: "#09090b"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property int panelRadius: 16
    property int topMargin: 52
    property bool barVisible: false
    property bool isSideBar: false

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int trayRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color surfaceBase: tokens ? tokens.surfaceGlass : "#F0050507"
    readonly property color cardBg: tokens ? tokens.surfaceElevated : "#FF070709"
    readonly property color cardHover: "#FF0D0D11"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

    property bool drawerOpen: false
    property string notifyMode: "all" // "all" (popups + sound) | "silent" (popups, no sound) | "dnd" (no popups, no sound)
    property string _preFocusMode: "all"
    readonly property bool dnd: notifyMode === "dnd"
    readonly property bool silentOnly: notifyMode === "silent"
    readonly property bool soundMuted: notifyMode !== "all"
    readonly property bool noPopups: notifyMode === "dnd"
    property bool groupByApp: false
    property var history: []
    property var toasts: []
    property var unseenPriority: []
    readonly property int unseenPriorityCount: unseenPriority.length
    readonly property bool unseenHasCritical: {
        for (var i = 0; i < unseenPriority.length; i++) {
            if (unseenPriority[i] && unseenPriority[i].critical) return true;
        }
        return false;
    }
    property int clockTick: 0
    property bool _bootSuppress: true
    property string _prefsBuf: ""
    property int _sysSeq: 0
    property bool _powerArmed: false
    property bool _lastPlugged: false
    property int _lastLowTier: 0

    onDrawerOpenChanged: {
        if (!drawerOpen && unseenPriority.length > 0) {
            nc.clearUnseenBadge();
        }
    }

    function isPriorityNotification(entry, hints) {
        if (!entry) return false;
        if (entry.critical) return true;
        if (entry.otpCode && entry.otpCode !== "") return true;

        var app = String(entry.appName || "").toLowerCase().trim();
        var de = String(entry.desktopEntry || "").toLowerCase().replace(/\.desktop$/, "").trim();
        var icon = String(entry.appIcon || "").toLowerCase().trim();
        var idBlob = app + " " + de + " " + icon;

        // Betterbird (mail)
        if (idBlob.indexOf("betterbird") !== -1) return true;

        // Discord (native + common forks)
        if (/\b(discord|vesktop|webcord|armcord|equibop|legcord|dorion)\b/.test(idBlob)) return true;

        // Zen Browser — Outlook mail notifications only
        if (/\b(zen|zen-browser|zen-alpha)\b/.test(idBlob) || app === "zen browser") {
            var hintBlob = "";
            if (hints) {
                try { hintBlob = JSON.stringify(hints); } catch (e) {}
            }
            var contentBlob = String(entry.summary || "") + " " + String(entry.body || "") + " " + icon + " " + hintBlob;
            if (/outlook\.(live|office|office365|cloud\.microsoft)|mail\.live\.com|\boutlook\b/i.test(contentBlob))
                return true;
        }

        return false;
    }

    function trackUnseenPriority(entry, hints) {
        if (!entry || nc._bootSuppress || nc.drawerOpen) return;
        if (!nc.isPriorityNotification(entry, hints)) return;
        var next = [{
            id: entry.id,
            syncTag: entry.syncTag || "",
            critical: !!entry.critical
        }];
        for (var i = 0; i < nc.unseenPriority.length; i++) {
            var item = nc.unseenPriority[i];
            if (!item) continue;
            if (item.id === entry.id) continue;
            if (entry.syncTag && entry.syncTag !== "" && item.syncTag === entry.syncTag) continue;
            next.push(item);
        }
        nc.unseenPriority = next;
    }

    function markSeenId(nid) {
        if (nc.unseenPriority.length === 0) return;
        var next = [];
        for (var i = 0; i < nc.unseenPriority.length; i++) {
            if (nc.unseenPriority[i].id !== nid) next.push(nc.unseenPriority[i]);
        }
        if (next.length !== nc.unseenPriority.length) nc.unseenPriority = next;
    }

    function markSeenSyncTag(syncTag) {
        if (!syncTag || syncTag === "" || nc.unseenPriority.length === 0) return;
        var next = [];
        for (var i = 0; i < nc.unseenPriority.length; i++) {
            if (nc.unseenPriority[i].syncTag !== syncTag) next.push(nc.unseenPriority[i]);
        }
        if (next.length !== nc.unseenPriority.length) nc.unseenPriority = next;
    }

    function clearUnseenBadge() {
        if (nc.unseenPriority.length > 0) nc.unseenPriority = [];
    }

    Process {
        id: copyOtpProc
        running: false
    }

    Process {
        id: focusProc
        running: false
    }

    function hasVisibleActions(acts) {
        if (!acts || acts.length === 0) return false;
        for (var i = 0; i < acts.length; i++) {
            if (acts[i] && String(acts[i].text || "").trim() !== "") return true;
        }
        return false;
    }

    function isDismissAction(text) {
        var t = String(text || "").trim();
        if (t === "") return false;
        return /^(dismiss|close|ignore|delete|cancel|mute|snooze|mark\b|decline|reject|later|skip)/i.test(t);
    }

    function focusAppForNotification(entry) {
        if (!entry) return false;
        var wins = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        if (!wins || wins.length === 0) return false;

        var de = String(entry.desktopEntry || "").toLowerCase().replace(/\.desktop$/, "").trim();
        var app = String(entry.appName || "").toLowerCase().trim();
        var appHyph = app.replace(/\s+/g, "-");
        var iconBase = String(entry.appIcon || "").toLowerCase().replace(/^.*\//, "").replace(/\.(png|svg|xpm|ico)$/i, "").trim();
        var sum = String(entry.summary || "").toLowerCase().trim();

        var aliases = {
            "visual studio code": ["code", "code-oss", "vscodium"],
            "discord": ["discord", "vesktop", "webcord", "armcord"],
            "betterbird": ["betterbird", "eu.betterbird.betterbird"],
            "google chrome": ["google-chrome", "chrome", "chromium"],
            "brave": ["brave-browser", "brave"],
            "telegram desktop": ["org.telegram.desktop", "telegramdesktop", "telegram"],
            "firefox": ["firefox", "firefox-esr", "librewolf"],
            "zen browser": ["zen", "zen-browser"]
        };
        var extraTokens = aliases[app] || [];

        var exactTokens = [];
        if (de !== "") exactTokens.push(de);
        if (app !== "") exactTokens.push(app);
        if (appHyph !== "" && appHyph !== app) exactTokens.push(appHyph);
        if (iconBase !== "" && iconBase !== "dialog-information" && iconBase !== "notification") exactTokens.push(iconBase);
        for (var e = 0; e < extraTokens.length; e++) exactTokens.push(extraTokens[e]);

        var words = [];
        var rawWords = (de + " " + app).split(/[\s._-]+/);
        for (var wi = 0; wi < rawWords.length; wi++) {
            var w0 = rawWords[wi];
            if (w0.length >= 4 && w0 !== "org" && w0 !== "com" && w0 !== "net" && w0 !== "desktop" && w0 !== "browser" && w0 !== "system") {
                words.push(w0);
            }
        }

        var bestWin = null;
        var bestScore = 0;

        for (var i = 0; i < wins.length; i++) {
            var w = wins[i];
            if (!w || !w.address) continue;
            var obj = w.lastIpcObject || {};
            var cls = String(obj.class || "").toLowerCase();
            var initCls = String(obj.initialClass || "").toLowerCase();
            var appId = (w.wayland ? String(w.wayland.appId || "") : "").toLowerCase();
            var title = String(obj.title || "").toLowerCase();
            var targets = [cls, initCls, appId];

            var score = 0;
            for (var t = 0; t < targets.length; t++) {
                var tg = targets[t];
                if (tg === "") continue;
                if (de !== "" && tg === de) score = Math.max(score, 100);
                if (app !== "" && (tg === app || tg === appHyph)) score = Math.max(score, 90);
                for (var k = 0; k < exactTokens.length; k++) {
                    var tok = exactTokens[k];
                    if (tg === tok) score = Math.max(score, 88);
                    else if (tok.length >= 3 && tg.length >= 3 && (tg.indexOf(tok) !== -1 || tok.indexOf(tg) !== -1)) {
                        score = Math.max(score, 70);
                    }
                }
                for (var wj = 0; wj < words.length; wj++) {
                    if (tg.indexOf(words[wj]) !== -1) score = Math.max(score, 55);
                }
            }

            if (score >= 55 && sum.length >= 3 && title.indexOf(sum) !== -1) {
                score += 15;
            }

            if (score > bestScore) {
                bestScore = score;
                bestWin = w;
            }
        }

        if (!bestWin || bestScore < 55) return false;
        var addr = String(bestWin.address);
        if (!addr.startsWith("0x")) addr = "0x" + addr;
        focusProc.running = false;
        focusProc.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' }))"];
        focusProc.running = true;
        return true;
    }

    function invokeAction(entry, actionObj, closeDrawer) {
        if (actionObj) {
            try { actionObj.invoke(); } catch (e) {}
        }
        if (!actionObj || !nc.isDismissAction(actionObj.text)) {
            nc.focusAppForNotification(entry);
        }
        if (entry) {
            nc.dismissToast(entry.id);
            nc.markSeenId(entry.id);
        }
        if (closeDrawer) nc.drawerOpen = false;
    }

    function activateNotification(entry, closeDrawer) {
        if (!entry) return;
        var defAct = null;
        var acts = entry.actions || [];
        for (var i = 0; i < acts.length; i++) {
            var a = acts[i];
            if (!a) continue;
            var ident = String(a.identifier || "").toLowerCase();
            var label = String(a.text || "").trim().toLowerCase();
            if (ident === "default") { defAct = a; break; }
            if (!defAct && (label === "show" || label === "open" || label === "view" || label === "activate")) {
                defAct = a;
            }
        }
        if (defAct) {
            try { defAct.invoke(); } catch (e) {}
        }
        nc.focusAppForNotification(entry);
        nc.dismissToast(entry.id);
        nc.markSeenId(entry.id);
        if (closeDrawer) nc.drawerOpen = false;
    }

    function extractOtp(summary, body) {
        var text = String(summary || "") + " " + String(body || "");
        if (text.trim() === "") return "";
        var m = text.match(/\b(?:code|otp|pin|passcode|verification|verify|token|login|sign[- ]?in|2fa|auth|one[- ]time)\b[^0-9]{0,28}\b([0-9]{4,8}|[0-9]{3}[- ][0-9]{3})\b/i);
        if (!m) m = text.match(/\b([0-9]{4,8}|[0-9]{3}[- ][0-9]{3})\b[^a-zA-Z0-9]{0,18}\b(?:is your|verification|code|otp|pin)\b/i);
        if (!m || !m[1]) return "";
        return m[1].replace(/[- ]/g, "");
    }

    function copyOtp(code) {
        if (!code || code === "") return;
        copyOtpProc.running = false;
        copyOtpProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", code];
        copyOtpProc.running = true;
    }

    function dismissApp(appName) {
        var nextH = [];
        for (var i = 0; i < nc.history.length; i++) {
            var item = nc.history[i];
            if (item.appName === appName) {
                try {
                    if (item.ref) {
                        item.ref.tracked = false;
                        item.ref.dismiss();
                    }
                } catch (e) {}
                nc.dismissToast(item.id);
                nc.markSeenId(item.id);
            } else {
                nextH.push(item);
            }
        }
        nc.history = nextH;
    }

    readonly property var feedModel: {
        if (!nc.groupByApp) return nc.history;
        var groups = {};
        var order = [];
        for (var i = 0; i < nc.history.length; i++) {
            var it = nc.history[i];
            var key = it.appName || "System";
            if (!groups[key]) {
                groups[key] = [];
                order.push(key);
            }
            groups[key].push(it);
        }
        var flat = [];
        for (var g = 0; g < order.length; g++) {
            var name = order[g];
            var list = groups[name];
            flat.push({ isGroupHeader: true, appName: name, count: list.length, id: -90000 - g });
            for (var k = 0; k < list.length; k++) {
                flat.push(list[k]);
            }
        }
        return flat;
    }

    // Suppress toast popups during initial Quickshell reload replay
    Timer {
        interval: 1500
        running: true
        repeat: false
        onTriggered: {
            nc._bootSuppress = false;
            nc._lastPlugged = nc.isPluggedIn();
            nc._powerArmed = true;
            nc.checkLowBattery();
        }
    }

    function formatPowerEta(sec) {
        if (isNaN(sec) || sec < 60 || sec > 172800) return "";
        var totalMins = Math.round(sec / 60);
        var h = Math.floor(totalMins / 60);
        var m = totalMins % 60;
        if (h > 0 && m > 0) return h + "h " + m + "m";
        if (h > 0) return h + "h";
        return m + "m";
    }

    function pushNativeNotification(appName, summary, body, iconName, syncTag, isCrit, durationMs, forcePopup) {
        var nid = -1000 - (++nc._sysSeq);
        var resolved = nc.resolveIcon(iconName, "ac-adapter", "battery");
        var entry = {
            id: nid,
            ref: null,
            syncTag: syncTag || "",
            appName: appName || "System",
            iconUrl: resolved,
            image: "",
            summary: summary || "",
            body: body || "",
            otpCode: nc.extractOtp(summary || "", body || ""),
            critical: !!isCrit,
            actions: [],
            timeMs: Date.now(),
            durationMs: durationMs !== undefined ? durationMs : 3600
        };

        var nextHist = [entry];
        for (var i = 0; i < nc.history.length && nextHist.length < 50; i++) {
            var old = nc.history[i];
            if (!(syncTag && old.syncTag === syncTag))
                nextHist.push(old);
        }
        nc.history = nextHist;
        nc.trackUnseenPriority(entry, null);

        if (!nc._bootSuppress && (!nc.noPopups || !!forcePopup)) {
            var nextToasts = [entry];
            for (var j = 0; j < nc.toasts.length && nextToasts.length < 4; j++) {
                var oldT = nc.toasts[j];
                if (!(syncTag && oldT.syncTag === syncTag))
                    nextToasts.push(oldT);
            }
            nc.toasts = nextToasts;
        }
    }

    function dismissBySyncTag(syncTag) {
        if (!syncTag || syncTag === "") return;
        nc.markSeenSyncTag(syncTag);
        var next = [];
        for (var i = 0; i < nc.toasts.length; i++) {
            if (nc.toasts[i].syncTag !== syncTag) next.push(nc.toasts[i]);
        }
        if (next.length !== nc.toasts.length) nc.toasts = next;
    }

    function isPluggedIn() {
        var dev = UPower.displayDevice;
        var plugged = !UPower.onBattery;
        if (dev && dev.ready) {
            if (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
                plugged = true;
            else if (dev.state === UPowerDeviceState.Discharging)
                plugged = false;
        }
        return plugged;
    }

    function checkLowBattery() {
        if (!nc._powerArmed) return;
        var dev = UPower.displayDevice;
        if (!dev || !dev.ready || !dev.isPresent) return;

        var plugged = nc.isPluggedIn();
        var pct = Math.max(0, Math.min(100, Math.round(dev.percentage * 100)));

        if (plugged) {
            if (nc._lastLowTier !== 0) {
                nc._lastLowTier = 0;
                nc.dismissBySyncTag("power-battery-low");
            }
            return;
        }

        var tier = 0;
        if (pct <= 5) tier = 5;
        else if (pct <= 10) tier = 10;
        else if (pct <= 15) tier = 15;

        if (tier === 0) {
            if (nc._lastLowTier !== 0 && pct >= nc._lastLowTier + 5) {
                nc._lastLowTier = 0;
            }
            return;
        }

        if (nc._lastLowTier !== 0 && tier >= nc._lastLowTier) return;
        nc._lastLowTier = tier;

        var etaE = nc.formatPowerEta(dev.timeToEmpty);
        var etaPart = etaE !== "" ? ("  ·  " + etaE) : "";

        if (tier === 5) {
            nc.pushNativeNotification(
                "Power",
                "Critical Battery",
                pct + "% remaining" + etaPart + "  ·  Plug in immediately",
                "battery-empty",
                "power-battery-low",
                true,
                0,
                true
            );
        } else if (tier === 10) {
            nc.pushNativeNotification(
                "Power",
                "Very Low Battery",
                pct + "% remaining" + etaPart + "  ·  Plug in charger",
                "battery-empty",
                "power-battery-low",
                true,
                0,
                true
            );
        } else {
            nc.pushNativeNotification(
                "Power",
                "Low Battery",
                pct + "% remaining" + etaPart,
                "battery-caution",
                "power-battery-low",
                true,
                7000,
                false
            );
        }
    }

    Timer {
        id: powerNotifyDebounce
        interval: 420
        repeat: false
        onTriggered: {
            if (!nc._powerArmed) return;
            var dev = UPower.displayDevice;
            var plugged = nc.isPluggedIn();
            if (plugged === nc._lastPlugged) return;
            nc._lastPlugged = plugged;

            var pct = (dev && dev.ready) ? Math.max(0, Math.min(100, Math.round(dev.percentage * 100))) : -1;
            if (plugged) {
                nc._lastLowTier = 0;
                nc.dismissBySyncTag("power-battery-low");
                var full = pct >= 99 || (dev && dev.state === UPowerDeviceState.FullyCharged);
                var etaF = (dev && dev.ready && !full) ? nc.formatPowerEta(dev.timeToFull) : "";
                var bodyIn = pct >= 0 ? (pct + "%" + (etaF !== "" ? ("  ·  " + etaF) : "")) : "";
                nc.pushNativeNotification(
                    "Power",
                    full ? "Battery Full" : "Charging",
                    bodyIn,
                    full ? "battery-full-charging" : "battery-good-charging",
                    "power-ac",
                    false,
                    3600
                );
            } else {
                if (pct >= 0 && pct <= 15) {
                    nc.checkLowBattery();
                } else {
                    var etaE = (dev && dev.ready) ? nc.formatPowerEta(dev.timeToEmpty) : "";
                    var bodyOut = pct >= 0 ? (pct + "%" + (etaE !== "" ? ("  ·  " + etaE) : "")) : "";
                    nc.pushNativeNotification(
                        "Power",
                        "On Battery",
                        bodyOut,
                        "battery-good",
                        "power-ac",
                        false,
                        3600
                    );
                }
            }
        }
    }

    Connections {
        target: UPower
        function onOnBatteryChanged() {
            if (!nc._powerArmed) {
                nc._lastPlugged = nc.isPluggedIn();
                return;
            }
            powerNotifyDebounce.restart();
        }
    }

    Connections {
        target: UPower.displayDevice
        function onStateChanged() {
            if (!nc._powerArmed) {
                nc._lastPlugged = nc.isPluggedIn();
                return;
            }
            powerNotifyDebounce.restart();
        }
        function onPercentageChanged() {
            nc.checkLowBattery();
        }
        function onReadyChanged() {
            if (nc._powerArmed) nc.checkLowBattery();
        }
    }

    Process {
        id: prefsReadProc
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/notify_prefs.json\" 2>/dev/null || true"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { nc._prefsBuf += chunk; }
        }
        onExited: {
            if (nc._prefsBuf && nc._prefsBuf.trim() !== "") {
                try {
                    var p = JSON.parse(nc._prefsBuf);
                    if (p && (p.mode === "all" || p.mode === "silent" || p.mode === "dnd")) {
                        nc.notifyMode = p.mode;
                    } else if (p) {
                        if (p.dnd) nc.notifyMode = "dnd";
                        else if (p.noPopups) nc.notifyMode = "silent";
                        else nc.notifyMode = "all";
                    }
                } catch (e) {}
            }
            nc.applySilentAudio(nc.soundMuted);
        }
    }

    Process { id: prefsWriteProc; running: false }
    Process { id: silentAudioProc; running: false }
    Process { id: silentBurstProc; running: false }

    function applySilentAudio(enable) {
        silentAudioProc.running = false;
        silentAudioProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/notify-silent.sh\" \"$1\"",
            "sh", enable ? "on" : "off"
        ];
        silentAudioProc.running = true;
    }

    function burstSilentApp(appName, desktopEntry) {
        if (!nc.soundMuted) return;
        silentBurstProc.running = false;
        silentBurstProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/notify-silent.sh\" burst \"$1\" \"$2\"",
            "sh", String(appName || ""), String(desktopEntry || "")
        ];
        silentBurstProc.running = true;
    }

    function savePrefs() {
        var payload = JSON.stringify({ mode: nc.notifyMode, dnd: nc.dnd, noPopups: nc.noPopups });
        prefsWriteProc.running = false;
        prefsWriteProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-themes/notify_prefs.json\"",
            "sh", payload
        ];
        prefsWriteProc.running = true;
    }

    // Refresh calendar + relative timestamps every 30s while drawer is open
    Timer {
        interval: 30000
        running: nc.drawerOpen
        repeat: true
        onTriggered: nc.clockTick++
    }

    function resolveImage(rawImg) {
        if (!rawImg || rawImg === "") return "";
        if (rawImg.startsWith("image://icon/")) {
            var name = rawImg.substring("image://icon/".length).split("?")[0];
            return Quickshell.iconPath(name, true) || "";
        }
        return rawImg;
    }

    function resolveIcon(appIcon, desktopEntry, appName) {
        var candidates = [appIcon, desktopEntry, appName];
        for (var i = 0; i < candidates.length; i++) {
            var c = candidates[i];
            if (!c || c === "") continue;
            if (c.startsWith("/") || c.startsWith("file://"))
                return c.startsWith("file://") ? c : ("file://" + c);
            var direct = Quickshell.iconPath(c, true);
            if (direct && direct !== "") return direct;
            var entry = DesktopEntries.heuristicLookup(c);
            if (entry && entry.icon) {
                var looked = Quickshell.iconPath(entry.icon, true);
                if (looked && looked !== "") return looked;
            }
        }
        return "";
    }

    function formatAge(ms, _tick) {
        var diff = Math.max(0, Math.floor((Date.now() - ms) / 1000));
        if (diff < 60) return "now";
        if (diff < 3600) return Math.floor(diff / 60) + "m";
        if (diff < 86400) return Math.floor(diff / 3600) + "h";
        return Math.floor(diff / 86400) + "d";
    }

    function toggleDrawer() {
        nc.clockTick++;
        nc.drawerOpen = !nc.drawerOpen;
    }

    function setMode(m) {
        var next = (m === "silent" || m === "dnd") ? m : "all";
        nc.notifyMode = next;
        if (next === "dnd") nc.toasts = [];
        nc.applySilentAudio(nc.soundMuted);
        nc.savePrefs();
    }

    function cycleMode() {
        if (nc.notifyMode === "all") nc.setMode("silent");
        else if (nc.notifyMode === "silent") nc.setMode("dnd");
        else nc.setMode("all");
    }

    function setDnd(enable) {
        if (enable) {
            if (nc.notifyMode !== "dnd") nc._preFocusMode = nc.notifyMode;
            nc.setMode("dnd");
        } else {
            nc.setMode(nc._preFocusMode || "all");
        }
    }

    function toggleDnd() {
        nc.cycleMode();
    }

    function setNoPopups(enable) {
        nc.setMode(enable ? "dnd" : "all");
    }

    function toggleNoPopups() {
        nc.setMode(nc.notifyMode === "silent" ? "all" : "silent");
    }

    function dismissToast(nid) {
        var next = [];
        for (var i = 0; i < nc.toasts.length; i++) {
            if (nc.toasts[i].id !== nid) next.push(nc.toasts[i]);
        }
        nc.toasts = next;
    }

    function dismissNotification(nid) {
        nc.dismissToast(nid);
        nc.markSeenId(nid);
        var next = [];
        for (var i = 0; i < nc.history.length; i++) {
            var item = nc.history[i];
            if (item.id === nid) {
                try {
                    if (item.ref) {
                        item.ref.tracked = false;
                        item.ref.dismiss();
                    }
                } catch (e) {}
            } else {
                next.push(item);
            }
        }
        nc.history = next;
    }

    function clearAll() {
        for (var i = 0; i < nc.history.length; i++) {
            try {
                if (nc.history[i].ref) {
                    nc.history[i].ref.tracked = false;
                    nc.history[i].ref.dismiss();
                }
            } catch (e) {}
        }
        // Sweep any server-tracked notifications (e.g. overflowed beyond 50) so nothing ever ghosts back
        var tracked = (server.trackedNotifications && server.trackedNotifications.values)
            ? server.trackedNotifications.values.slice() : [];
        for (var j = 0; j < tracked.length; j++) {
            try {
                if (tracked[j]) {
                    tracked[j].tracked = false;
                    tracked[j].dismiss();
                }
            } catch (e) {}
        }
        nc.history = [];
        nc.toasts = [];
        nc.clearUnseenBadge();
    }

    // Active MPRIS player helper
    function activePlayer() {
        var list = Mpris.players.values;
        if (!list || list.length === 0) return null;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    // Build 42-cell calendar model for current month (Mon-Sun)
    function buildCalendar(_tick) {
        var now = new Date();
        var year = now.getFullYear();
        var month = now.getMonth();
        var today = now.getDate();
        var firstDay = (new Date(year, month, 1).getDay() + 6) % 7; // Monday = 0
        var daysInMonth = new Date(year, month + 1, 0).getDate();
        var daysInPrev = new Date(year, month, 0).getDate();
        var cells = [];
        for (var i = 0; i < 42; i++) {
            var dayNum = i - firstDay + 1;
            if (dayNum <= 0) {
                cells.push({ day: daysInPrev + dayNum, current: false, today: false });
            } else if (dayNum > daysInMonth) {
                cells.push({ day: dayNum - daysInMonth, current: false, today: false });
            } else {
                cells.push({ day: dayNum, current: true, today: dayNum === today });
            }
        }
        // Drop trailing week if entirely next month
        if (!cells[35].current) cells = cells.slice(0, 35);
        return cells;
    }

    function dateInfo(_tick) {
        var now = new Date();
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        var d = now.getDate();
        return {
            dayNum: (d < 10 ? "0" : "") + d,
            weekday: days[now.getDay()],
            monthYear: months[now.getMonth()] + " " + now.getFullYear()
        };
    }

    NotificationServer {
        id: server
        keepOnReload: false
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: false

        onNotification: function(n) {
            var isTransient = !!n.transient;
            n.tracked = !isTransient;
            var nid = n.id;
            var img = nc.resolveImage(n.image);
            var iconUrl = nc.resolveIcon(n.appIcon, n.desktopEntry, n.appName);
            var isCrit = (n.urgency === NotificationUrgency.Critical);
            var timeoutMs = isCrit ? 0 : ((n.expireTimeout && n.expireTimeout > 0) ? Math.min(10000, Math.max(2500, Math.round(n.expireTimeout * 1000))) : 4500);
            var appNameStr = n.appName || "System";
            var bodyStr = n.body || "";
            var deStr = n.desktopEntry || "";
            var syncTag = "";
            try {
                if (!deStr && n.hints && n.hints["desktop-entry"])
                    deStr = String(n.hints["desktop-entry"]);
                if (n.hints && n.hints["x-canonical-private-synchronous"])
                    syncTag = String(n.hints["x-canonical-private-synchronous"]);
            } catch (e) {}
            if (syncTag === "" && appNameStr === "Bluetooth" && bodyStr !== "") {
                // Normalize "realme Buds Air7  (80%)" -> "bt:realme Buds Air7" so Connect replaces stale Disconnect
                syncTag = "bt:" + bodyStr.replace(/\s*\(\d+%\)\s*$/, "").trim();
            }

            var nowMs = Date.now();
            var entry = {
                id: nid,
                ref: n,
                syncTag: syncTag,
                appName: appNameStr,
                desktopEntry: deStr,
                appIcon: n.appIcon || "",
                iconUrl: iconUrl,
                image: img,
                summary: n.summary || "",
                body: bodyStr,
                otpCode: nc.extractOtp(n.summary || "", bodyStr),
                critical: isCrit,
                actions: n.actions || [],
                timeMs: nowMs,
                durationMs: timeoutMs,
                expiryMs: timeoutMs > 0 ? (nowMs + timeoutMs) : 0
            };

            // Replace same ID or same synchronous tag; untrack & dismiss superseded or overflowed items
            if (!isTransient) {
                var nextHist = [entry];
                for (var i = 0; i < nc.history.length; i++) {
                    var old = nc.history[i];
                    var replaced = (old.id === nid) || (syncTag !== "" && old.syncTag === syncTag);
                    if (replaced) {
                        if (old.id !== nid) {
                            try {
                                if (old.ref) {
                                    old.ref.tracked = false;
                                    old.ref.dismiss();
                                }
                            } catch (e) {}
                        }
                    } else if (nextHist.length < 50) {
                        nextHist.push(old);
                    } else {
                        try {
                            if (old.ref) {
                                old.ref.tracked = false;
                                old.ref.dismiss();
                            }
                        } catch (e) {}
                    }
                }
                nc.history = nextHist;
            }

            if (!n.lastGeneration && !nc._bootSuppress) {
                nc.trackUnseenPriority(entry, n.hints);
            }

            if (nc.soundMuted && !n.lastGeneration && !nc._bootSuppress) {
                nc.burstSilentApp(appNameStr, deStr);
            }

            if (!n.lastGeneration && !nc._bootSuppress && !nc.noPopups) {
                var nextToasts = [entry];
                for (var j = 0; j < nc.toasts.length && nextToasts.length < 4; j++) {
                    var oldT = nc.toasts[j];
                    if (oldT.id !== nid && !(syncTag !== "" && oldT.syncTag === syncTag))
                        nextToasts.push(oldT);
                }
                nc.toasts = nextToasts;
            }

            n.closed.connect(function() {
                nc.dismissToast(nid);
                nc.markSeenId(nid);
                var cleaned = [];
                for (var k = 0; k < nc.history.length; k++) {
                    if (nc.history[k].id !== nid) cleaned.push(nc.history[k]);
                }
                nc.history = cleaned;
            });
        }
    }

    // =====================================================================
    // FLOATING TOP-RIGHT UNSEEN PRIORITY ICON (ABOVE ALL APPS, NO BOX)
    // =====================================================================
    LazyLoader {
        active: nc.unseenPriorityCount > 0 && !nc.drawerOpen && nc.toasts.length === 0

        Variants {
            model: Quickshell.screens

            delegate: Component {
                PanelWindow {
                    id: badgeWin
                    required property var modelData
                    screen: modelData

                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "quickshell-notify-badge"
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    exclusionMode: ExclusionMode.Ignore
                    color: "transparent"

                    anchors {
                        top: true
                        right: true
                    }
                    margins {
                        top: (nc.barVisible && !nc.isSideBar) ? nc.topMargin : 10
                        right: 12
                    }

                    implicitWidth: badgeWrap.implicitWidth
                    implicitHeight: badgeWrap.implicitHeight

                    Item {
                        id: badgeWrap
                        readonly property color sigColor: nc.unseenHasCritical ? nc.dangerColor : nc.accentColor
                        implicitWidth: Math.max(26, badgeRow.implicitWidth + 6)
                        implicitHeight: 26
                        opacity: 0
                        scale: badgeMa.containsMouse ? 1.1 : 1.0

                        Component.onCompleted: {
                            opacity = 1;
                        }

                        Behavior on opacity {
                            NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic }
                        }

                        Row {
                            id: badgeRow
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󱅫"
                                color: badgeWrap.sigColor
                                style: Text.Outline
                                styleColor: "#D9040406"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 17
                            }

                            Text {
                                visible: nc.unseenPriorityCount > 1
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(nc.unseenPriorityCount)
                                color: nc.fgPrimary
                                style: Text.Outline
                                styleColor: "#D9040406"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: badgeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(ev) {
                                if (ev.button === Qt.RightButton) nc.clearUnseenBadge();
                                else nc.toggleDrawer();
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // LIVE FLOATING TOAST POPUPS (TOP-RIGHT)
    // =====================================================================
    LazyLoader {
        active: nc.toasts.length > 0 && !nc.drawerOpen

        PanelWindow {
            id: toastWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-notify-toast"
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                right: true
            }
            margins {
                top: nc.topMargin
                right: 12
            }

            implicitWidth: 360
            implicitHeight: Math.min(480, toastCol.implicitHeight + 8)

            ColumnLayout {
                id: toastCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: 8

                Repeater {
                    model: nc.toasts

                    delegate: Rectangle {
                        id: toastCard
                        required property var modelData
                        readonly property color sigColor: modelData.critical ? nc.dangerColor : nc.accentColor
                        Layout.fillWidth: true
                        implicitHeight: Math.max(52, toastInner.implicitHeight + 24)

                        readonly property int notifId: modelData.id
                        readonly property bool hovered: toastHover.hovered
                        readonly property bool isFresh: (Date.now() - (modelData.timeMs || 0)) < 400
                        property int remainingMs: (modelData.expiryMs > 0)
                            ? Math.max(250, modelData.expiryMs - Date.now())
                            : modelData.durationMs
                        property double _startedAt: 0

                        radius: nc.cardRadius
                        color: nc.surfaceBase
                        border.width: 1
                        border.color: modelData.critical ? "#58ef4444" : "#20FFFFFF"
                        opacity: isFresh ? 0 : 1
                        scale: isFresh ? 0.95 : 1.0

                        HoverHandler {
                            id: toastHover
                            onHoveredChanged: {
                                if (toastCard.modelData.durationMs <= 0) return;
                                if (hovered) {
                                    if (dismissTimer.running && toastCard._startedAt > 0) {
                                        toastCard.remainingMs = Math.max(50, toastCard.remainingMs - Math.round(Date.now() - toastCard._startedAt));
                                    }
                                    dismissTimer.stop();
                                } else if (toastCard.remainingMs > 0) {
                                    toastCard._startedAt = Date.now();
                                    dismissTimer.interval = toastCard.remainingMs;
                                    dismissTimer.start();
                                }
                            }
                        }

                        Component.onCompleted: {
                            opacity = 1;
                            scale = 1.0;
                            if (modelData.durationMs > 0) {
                                _startedAt = Date.now();
                                dismissTimer.interval = remainingMs;
                                dismissTimer.start();
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Motion.fast }
                        }

                        Timer {
                            id: dismissTimer
                            repeat: false
                            onTriggered: nc.dismissToast(toastCard.modelData.id)
                        }

                        // Surgical 2px left theme-accent bar (matches OsdOverlay)
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 12
                            anchors.bottomMargin: 12
                            width: 2
                            radius: 1
                            color: toastCard.sigColor
                            Behavior on color { ColorAnimation { duration: Motion.fast } }
                        }

                        ColumnLayout {
                            id: toastInner
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                // Notification photo/artwork
                                ClippingRectangle {
                                    visible: toastCard.modelData.image !== ""
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: nc.innerRadius
                                    color: nc.cardBg

                                    Image {
                                        anchors.fill: parent
                                        source: toastCard.modelData.image
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        sourceSize: Qt.size(72, 72)
                                        mipmap: true
                                    }
                                }

                                // Bare app icon (no squircle box)
                                IconImage {
                                    visible: toastCard.modelData.image === "" && toastCard.modelData.iconUrl !== ""
                                    Layout.alignment: Qt.AlignVCenter
                                    source: toastCard.modelData.iconUrl
                                    implicitSize: 22
                                    mipmap: true
                                }

                                // Bare fallback notification glyph (matches OsdOverlay)
                                Text {
                                    visible: toastCard.modelData.image === "" && toastCard.modelData.iconUrl === ""
                                    Layout.alignment: Qt.AlignVCenter
                                    text: toastCard.modelData.critical ? "󰀦" : "󰂚"
                                    color: toastCard.sigColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 17
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: toastCard.modelData.appName
                                            color: nc.fgMuted
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: "×"
                                            color: closeHover.containsMouse ? nc.fgPrimary : nc.fgMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14

                                            MouseArea {
                                                id: closeHover
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: nc.dismissToast(toastCard.modelData.id)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: toastCard.modelData.summary !== ""
                                        text: toastCard.modelData.summary
                                        color: nc.fgPrimary
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.bold: true
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: toastCard.modelData.body !== ""
                                        text: toastCard.modelData.body
                                        color: Qt.rgba(nc.fgPrimary.r, nc.fgPrimary.g, nc.fgPrimary.b, 0.80)
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            // Action pills + auto-detected Copy OTP pill
                            RowLayout {
                                Layout.fillWidth: true
                                visible: nc.hasVisibleActions(toastCard.modelData.actions) || (toastCard.modelData.otpCode && toastCard.modelData.otpCode !== "")
                                spacing: 6

                                Rectangle {
                                    visible: toastCard.modelData.otpCode && toastCard.modelData.otpCode !== ""
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: nc.innerRadius
                                    color: otpMa.containsMouse ? nc.accentColor : nc.cardBg
                                    border.width: 1
                                    border.color: nc.accentColor
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Copy " + (toastCard.modelData.otpCode || "")
                                        color: otpMa.containsMouse ? nc.fgOnAccent : nc.accentColor
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: otpMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            nc.copyOtp(toastCard.modelData.otpCode);
                                            nc.dismissToast(toastCard.notifId);
                                        }
                                    }
                                }

                                Repeater {
                                    model: toastCard.modelData.actions
                                    delegate: Rectangle {
                                        required property var modelData
                                        visible: String(modelData.text || "").trim() !== ""
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 28
                                        radius: nc.innerRadius
                                        color: actArea.containsMouse ? nc.accentColor : nc.cardBg
                                        border.width: 1
                                        border.color: actArea.containsMouse ? nc.accentColor : "#1AFFFFFF"
                                        Behavior on color { ColorAnimation { duration: Motion.fast } }

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 12
                                            horizontalAlignment: Text.AlignHCenter
                                            text: modelData.text || ""
                                            color: actArea.containsMouse ? nc.fgOnAccent : nc.fgPrimary
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: actArea.containsMouse ? Font.DemiBold : Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        MouseArea {
                                            id: actArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: nc.invokeAction(toastCard.modelData, modelData, false)
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: -1
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(ev) {
                                if (ev.button === Qt.RightButton) nc.dismissToast(toastCard.modelData.id);
                                else nc.activateNotification(toastCard.modelData, false);
                            }
                        }
                    }
                }
            }
        }
    }

    // =====================================================================
    // BESPOKE NOTIFICATION DRAWER (CALENDAR + MEDIA + TIMELINE)
    // =====================================================================
    LazyLoader {
        active: nc.drawerOpen

        PanelWindow {
            id: drawerWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-notify-drawer"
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
                id: drawerRoot
                anchors.fill: parent
                focus: true

                property int selectedFeedIdx: -1

                function stepNotification(delta) {
                    var m = nc.feedModel || [];
                    var indices = [];
                    for (var i = 0; i < m.length; i++) {
                        if (m[i] && !m[i].isGroupHeader) indices.push(i);
                    }
                    if (indices.length === 0) {
                        selectedFeedIdx = -1;
                        return;
                    }
                    var pos = indices.indexOf(selectedFeedIdx);
                    if (pos === -1) pos = (delta > 0) ? 0 : (indices.length - 1);
                    else pos = (pos + delta + indices.length) % indices.length;
                    selectedFeedIdx = indices[pos];
                    feedList.positionViewAtIndex(selectedFeedIdx, ListView.Contain);
                }

                function currentNotif() {
                    var m = nc.feedModel || [];
                    if (selectedFeedIdx >= 0 && selectedFeedIdx < m.length && m[selectedFeedIdx] && !m[selectedFeedIdx].isGroupHeader)
                        return m[selectedFeedIdx];
                    for (var i = 0; i < m.length; i++) {
                        if (m[i] && !m[i].isGroupHeader) return m[i];
                    }
                    return null;
                }

                Keys.onEscapePressed: nc.drawerOpen = false
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Q) {
                        nc.drawerOpen = false;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_J || ev.key === Qt.Key_Down) {
                        drawerRoot.stepNotification(1);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_K || ev.key === Qt.Key_Up) {
                        drawerRoot.stepNotification(-1);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        var act = drawerRoot.currentNotif();
                        if (act) nc.activateNotification(act, true);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_X) {
                        var del = drawerRoot.currentNotif();
                        if (del) nc.dismissNotification(del.id);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_C && (ev.modifiers & Qt.ShiftModifier)) {
                        nc.clearAll();
                        drawerRoot.selectedFeedIdx = -1;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_D && (ev.modifiers & Qt.ShiftModifier)) {
                        nc.toggleDnd();
                        ev.accepted = true;
                    }
                }

                // Invisible click-outside dismiss area
                MouseArea {
                    anchors.fill: parent
                    onClicked: nc.drawerOpen = false
                }

                // Right-docked pigmented OLED notification drawer
                Rectangle {
                    id: drawerPanel
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: nc.topMargin
                    // Fits its content; scrolls once it reaches the screen edge
                    height: Math.min(parent.height - nc.topMargin - 12,
                                     36 + calSection.implicitHeight + 1 + feedHeader.implicitHeight + 42
                                     + (nc.history.length === 0 ? 48 : Math.max(72, feedList.contentHeight + 2)))
                    anchors.rightMargin: 12
                    width: 392
                    radius: nc.cardRadius
                    color: nc.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    opacity: 0
                    transform: Translate { id: panelSlide; x: 28 }

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: nc.cardRadius
                        anchors.rightMargin: nc.cardRadius
                        height: 1
                        color: "#18FFFFFF"
                        z: 2
                    }

                    Component.onCompleted: {
                        opacity = 1;
                        panelSlide.x = 0;
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic }
                    }

                    NumberAnimation {
                        target: panelSlide
                        property: "x"
                        from: 28
                        to: 0
                        duration: Motion.slow
                        easing.type: Easing.OutExpo
                        running: true
                    }

                    // Absorb clicks inside panel
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        // ── 1. EDITORIAL DATE + SWISS CALENDAR ──
                        // ── 1. HEADER: DATE + CLEAN DND TOGGLE ──
                        RowLayout {
                            id: calSection
                            Layout.fillWidth: true
                            spacing: 12

                            readonly property var info: nc.dateInfo(nc.clockTick)

                            Text {
                                text: calSection.info.dayNum
                                color: nc.fgPrimary
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 24
                                font.bold: true
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: calSection.info.weekday
                                    color: nc.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: calSection.info.monthYear
                                    color: nc.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // 3-way notification mode selector: All (pop-up + sound) · Silent (pop-up, no sound) · DND (neither)
                            Row {
                                spacing: 4

                                Repeater {
                                    model: [
                                        { id: "all",    icon: "󰂚", label: "All" },
                                        { id: "silent", icon: "󰂟", label: "Silent" },
                                        { id: "dnd",    icon: "󰂛", label: "DND" }
                                    ]

                                    delegate: Rectangle {
                                        id: modeBtn
                                        required property var modelData
                                        readonly property bool active: nc.notifyMode === modelData.id
                                        height: 26
                                        width: modeBtnRow.implicitWidth + 14
                                        radius: nc.innerRadius
                                        color: active
                                            ? Qt.rgba(nc.accentColor.r, nc.accentColor.g, nc.accentColor.b, 0.18)
                                            : (modeBtnMa.containsMouse ? "#14FFFFFF" : "transparent")
                                        Behavior on color { ColorAnimation { duration: Motion.fast } }

                                        Row {
                                            id: modeBtnRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modeBtn.modelData.icon
                                                color: modeBtn.active ? nc.accentColor : (modeBtnMa.containsMouse ? nc.fgPrimary : nc.fgMuted)
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: modeBtn.modelData.label
                                                color: modeBtn.active ? nc.accentColor : (modeBtnMa.containsMouse ? nc.fgPrimary : nc.fgMuted)
                                                font.family: "Inter"
                                                font.pixelSize: 12
                                                font.weight: modeBtn.active ? Font.DemiBold : Font.Normal
                                            }
                                        }

                                        MouseArea {
                                            id: modeBtnMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: nc.setMode(modeBtn.modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        // Hairline divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: "#14FFFFFF"
                        }

                        // ── 2. FEED HEADER ──
                        RowLayout {
                            id: feedHeader
                            Layout.fillWidth: true
                            spacing: 12

                            Text {
                                text: nc.history.length > 0 ? ("Notifications  " + nc.history.length) : "Notifications"
                                color: nc.fgMuted
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                visible: nc.history.length > 1
                                text: nc.groupByApp ? "Grouped" : "Recent"
                                color: grpMa.containsMouse ? nc.fgPrimary : (nc.groupByApp ? nc.accentColor : nc.fgMuted)
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: nc.groupByApp ? Font.DemiBold : Font.Normal
                                Behavior on color { ColorAnimation { duration: Motion.fast } }

                                MouseArea {
                                    id: grpMa
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: nc.groupByApp = !nc.groupByApp
                                }
                            }

                            Text {
                                visible: nc.history.length > 0
                                text: "Clear"
                                color: clearMa.containsMouse ? nc.fgPrimary : nc.fgMuted
                                font.family: "Inter"
                                font.pixelSize: 12

                                MouseArea {
                                    id: clearMa
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: nc.clearAll()
                                }
                            }
                        }

                        // ── 4. NOTIFICATION FEED ──
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Quiet empty mark
                            Text {
                                anchors.centerIn: parent
                                visible: nc.history.length === 0
                                text: "Nothing new"
                                color: nc.fgMuted
                                font.family: "Inter"
                                font.pixelSize: 12
                            }

                            ListView {
                                id: feedList
                                anchors.fill: parent
                                visible: nc.history.length > 0
                                model: nc.feedModel
                                spacing: 8
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                SlimScrollBar { target: feedList }

                                delegate: Item {
                                    id: feedRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool kbSelected: drawerRoot.selectedFeedIdx === index && !modelData.isGroupHeader
                                    width: feedList.width - (feedList.contentHeight > feedList.height + 1 ? 10 : 0)
                                    implicitHeight: modelData.isGroupHeader ? 24 : card.implicitHeight

                                    // Group header when Grouped view is active
                                    RowLayout {
                                        visible: !!feedRow.modelData.isGroupHeader
                                        anchors.fill: parent
                                        anchors.leftMargin: 2
                                        anchors.rightMargin: 2
                                        spacing: 8

                                        Text {
                                            text: feedRow.modelData.appName || ""
                                            color: nc.fgPrimary
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        Text {
                                            text: String(feedRow.modelData.count || 0)
                                            color: nc.accentColor
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: "Clear app"
                                            color: grpClearMa.containsMouse ? nc.fgPrimary : nc.fgMuted
                                            font.family: "Inter"
                                            font.pixelSize: 12

                                            MouseArea {
                                                id: grpClearMa
                                                anchors.fill: parent
                                                anchors.margins: -5
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: nc.dismissApp(feedRow.modelData.appName)
                                            }
                                        }
                                    }

                                    Rectangle {
                                        id: card
                                        visible: !feedRow.modelData.isGroupHeader
                                        width: parent.width
                                        implicitHeight: cardInner.implicitHeight + 20
                                        radius: nc.innerRadius
                                        color: feedRow.kbSelected ? "#10FFFFFF" : (cardHover.containsMouse ? "#08FFFFFF" : "transparent")
                                        border.width: 0

                                        // Bottom hairline divider
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: 1
                                            color: "#0FFFFFFF"
                                        }

                                        // Surgical 2px left bar for keyboard selection or critical alert
                                        Rectangle {
                                            visible: feedRow.kbSelected || !!feedRow.modelData.critical
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.topMargin: 8
                                            anchors.bottomMargin: 8
                                            width: 2
                                            radius: 1
                                            color: feedRow.modelData.critical ? nc.dangerColor : nc.accentColor
                                        }

                                        MouseArea {
                                            id: cardHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: function(ev) {
                                                if (ev.button === Qt.RightButton) nc.dismissNotification(feedRow.modelData.id);
                                                else nc.activateNotification(feedRow.modelData, true);
                                            }
                                        }

                                        ColumnLayout {
                                            id: cardInner
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 11
                                            spacing: 6

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 10

                                                ClippingRectangle {
                                                    visible: !!(feedRow.modelData.image) || !!(feedRow.modelData.iconUrl)
                                                    Layout.preferredWidth: 34
                                                    Layout.preferredHeight: 34
                                                    Layout.alignment: Qt.AlignTop
                                                    radius: nc.innerRadius
                                                    color: nc.surfaceBase

                                                    Image {
                                                        anchors.fill: parent
                                                        visible: !!(feedRow.modelData.image)
                                                        source: feedRow.modelData.image || ""
                                                        fillMode: Image.PreserveAspectCrop
                                                        asynchronous: true
                                                        sourceSize: Qt.size(68, 68)
                                                        mipmap: true
                                                    }

                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: !(feedRow.modelData.image) && !!(feedRow.modelData.iconUrl)
                                                        source: feedRow.modelData.iconUrl || ""
                                                        implicitSize: 21
                                                        mipmap: true
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2

                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6

                                                        Text {
                                                            Layout.maximumWidth: 160
                                                            text: feedRow.modelData.appName || ""
                                                            color: nc.fgMuted
                                                            font.family: "Inter"
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                            elide: Text.ElideRight
                                                        }

                                                        Text {
                                                            text: feedRow.modelData.timeMs ? nc.formatAge(feedRow.modelData.timeMs, nc.clockTick) : ""
                                                            color: Qt.rgba(nc.fgMuted.r, nc.fgMuted.g, nc.fgMuted.b, 0.75)
                                                            font.family: "Inter"
                                                            font.pixelSize: 12
                                                        }

                                                        Item { Layout.fillWidth: true }

                                                        Text {
                                                            text: "×"
                                                            opacity: cardHover.containsMouse || itemClose.containsMouse ? 1.0 : 0.35
                                                            color: itemClose.containsMouse ? nc.fgPrimary : nc.fgMuted
                                                            font.family: "JetBrainsMono Nerd Font"
                                                            font.pixelSize: 14

                                                            MouseArea {
                                                                id: itemClose
                                                                anchors.fill: parent
                                                                anchors.margins: -6
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: nc.dismissNotification(feedRow.modelData.id)
                                                            }
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: !!(feedRow.modelData.summary)
                                                        text: feedRow.modelData.summary || ""
                                                        color: nc.fgPrimary
                                                        font.family: "Inter"
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                        wrapMode: Text.Wrap
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: !!(feedRow.modelData.body)
                                                        text: feedRow.modelData.body || ""
                                                        color: Qt.rgba(nc.fgPrimary.r, nc.fgPrimary.g, nc.fgPrimary.b, 0.72)
                                                        font.family: "Inter"
                                                        font.pixelSize: 12
                                                        wrapMode: Text.Wrap
                                                        maximumLineCount: 4
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                visible: nc.hasVisibleActions(feedRow.modelData.actions) || !!(feedRow.modelData.otpCode)
                                                spacing: 6

                                                Rectangle {
                                                    visible: !!(feedRow.modelData.otpCode)
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 26
                                                    radius: nc.innerRadius
                                                    color: dOtpMa.containsMouse ? nc.accentColor : "#FF040406"
                                                    border.width: 1
                                                    border.color: nc.accentColor
                                                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "Copy " + (feedRow.modelData.otpCode || "")
                                                        color: dOtpMa.containsMouse ? nc.fgOnAccent : nc.accentColor
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                    }

                                                    MouseArea {
                                                        id: dOtpMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: nc.copyOtp(feedRow.modelData.otpCode)
                                                    }
                                                }

                                                Repeater {
                                                    model: feedRow.modelData.actions || []
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        visible: String(modelData.text || "").trim() !== ""
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 26
                                                        radius: nc.innerRadius
                                                        color: dActMa.containsMouse ? nc.accentColor : "#FF040406"
                                                        border.width: 1
                                                        border.color: dActMa.containsMouse ? nc.accentColor : "#1AFFFFFF"
                                                        Behavior on color { ColorAnimation { duration: Motion.fast } }

                                                        Text {
                                                            anchors.centerIn: parent
                                                            width: parent.width - 12
                                                            horizontalAlignment: Text.AlignHCenter
                                                            text: modelData.text || ""
                                                            color: dActMa.containsMouse ? nc.fgOnAccent : nc.fgPrimary
                                                            font.family: "Inter"
                                                            font.pixelSize: 12
                                                            font.weight: dActMa.containsMouse ? Font.DemiBold : Font.Medium
                                                            elide: Text.ElideRight
                                                        }

                                                        MouseArea {
                                                            id: dActMa
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: nc.invokeAction(feedRow.modelData, modelData, true)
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
        }
    }
}
