import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: lp

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#1EFFFFFF"
    property int panelRadius: 12
    property string launcherStyle: "auto"
    readonly property string effectiveStyle: (lp.launcherStyle === "auto" || lp.launcherStyle === "") ? lp.themeId : lp.launcherStyle

    property color accentHi: "#ece7df"
    property color surfaceBg: "#07070a"
    property color tonalBg: "#121216"
    property color fgPrimary: "#ece7df"
    property color fgMuted: "#9e9a93"
    property color fgDim: "#68655f"
    property string themeMark: "墨"

    function aTint(alpha) { return Qt.rgba(lp.accentColor.r, lp.accentColor.g, lp.accentColor.b, alpha); }
    function hiTint(alpha) { return Qt.rgba(lp.accentHi.r, lp.accentHi.g, lp.accentHi.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(lp.fgPrimary.r, lp.fgPrimary.g, lp.fgPrimary.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(lp.surfaceBg.r, lp.surfaceBg.g, lp.surfaceBg.b, alpha); }
    function tonalTint(alpha) { return Qt.rgba(lp.tonalBg.r, lp.tonalBg.g, lp.tonalBg.b, alpha); }

    property bool open: false
    property string mode: "apps" // "apps" | "windows" | "run"
    property string query: ""
    property int selectedIdx: 0
    signal keyboardMoved()
    signal opened()

    property bool _warmed: false
    property bool _appsDirty: true
    property int _lastRawAppCount: -1
    property var _iconCache: ({})

    property var allApps: []
    property var defaultApps: []
    property var allWindows: []
    property var freqMap: ({})
    property var runHistory: []

    property string wallSource: ""
    property string _wallStamp: ""
    property string _freqBuf: ""
    property string _wallBuf: ""

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    readonly property string effectiveMode: {
        var q = lp.query.trim();
        if (q.startsWith("@")) return "windows";
        if (q.startsWith(">")) return "run";
        return lp.mode;
    }

    readonly property string effectiveQuery: {
        var q = lp.query.trim();
        if (q.startsWith("@") || q.startsWith(">"))
            return q.substring(1).trim();
        return q;
    }

    readonly property string calcResult: {
        var raw = lp.query.trim();
        if (raw === "") return "";
        var explicit = raw.startsWith("=");
        var expr = explicit ? raw.substring(1).trim() : raw;
        if (expr === "") return "";
        if (!explicit && !/[+\-*/%^]/.test(expr)) return "";
        if (!/^[0-9+\-*/().%\s^]+$/.test(expr)) return "";
        if (!/[0-9]/.test(expr)) return "";
        try {
            var val = Function("\"use strict\"; return (" + expr.replace(/\^/g, "**") + ");")();
            if (typeof val !== "number" || !isFinite(val)) return "";
            if (Math.abs(val - Math.round(val)) < 1e-10)
                return String(Math.round(val));
            return String(Number(val.toFixed(6)));
        } catch (e) {
            return "";
        }
    }

    readonly property bool isPureCalc: lp.calcResult !== "" && (lp.query.trim().startsWith("=") || lp.filteredItems.length === 0)

    readonly property var selectedItem: {
        var items = lp.filteredItems;
        if (!items || items.length === 0) return null;
        var idx = Math.max(0, Math.min(lp.selectedIdx, items.length - 1));
        return items[idx];
    }

    readonly property var filteredItems: {
        var m = lp.effectiveMode;
        var q = lp.effectiveQuery.toLowerCase();

        if (m === "windows") {
            if (q === "") return lp.allWindows;
            var wOut = [];
            for (var wi = 0; wi < lp.allWindows.length; wi++) {
                var w = lp.allWindows[wi];
                var ws = lp.scoreLower(w.titleLower, q) + lp.scoreLower(w.classLower, q) * 0.8;
                if (ws > 0) wOut.push(Object.assign({ _s: ws }, w));
            }
            wOut.sort(function(a, b) { return b._s - a._s; });
            return wOut;
        }

        if (m === "run") {
            var rOut = [];
            if (q !== "") {
                rOut.push({
                    kind: "run",
                    id: "__run_cmd__",
                    name: lp.effectiveQuery,
                    subtitle: "Shell command",
                    iconUrl: "",
                    glyph: "󰆍"
                });
            }
            for (var ri = 0; ri < lp.runHistory.length; ri++) {
                var cmd = lp.runHistory[ri];
                if (!cmd || cmd === lp.effectiveQuery) continue;
                if (q === "" || cmd.toLowerCase().indexOf(q) !== -1) {
                    rOut.push({
                        kind: "run",
                        id: "hist:" + cmd,
                        name: cmd,
                        subtitle: "Recent",
                        iconUrl: "",
                        glyph: "󰋚"
                    });
                }
            }
            return rOut;
        }

        // Fast O(1) path for default launcher open (zero loop, zero allocation, zero sort)
        if (q === "") return lp.defaultApps;

        var out = [];
        var apps = lp.allApps;
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i];
            var sName = lp.scoreLower(a.nameLower, q);
            var sSub = lp.scoreLower(a.subLower, q) * 0.45;
            var sId = lp.scoreLower(a.searchBlob, q) * 0.35;
            var best = Math.max(sName, sSub, sId);
            if (best > 0) {
                var freq = lp.freqMap[a.id] || 0;
                out.push({
                    kind: "app",
                    id: a.id,
                    name: a.name,
                    nameLower: a.nameLower,
                    subtitle: a.subtitle,
                    iconUrl: a.iconUrl,
                    initial: a.initial,
                    runInTerminal: a.runInTerminal,
                    entry: a.entry,
                    _s: best + Math.min(240, freq * 18)
                });
            }
        }

        out.sort(function(a, b) {
            if (b._s !== a._s) return b._s - a._s;
            return a.nameLower < b.nameLower ? -1 : (a.nameLower > b.nameLower ? 1 : 0);
        });
        return out;
    }

    function scoreLower(h, needle) {
        if (!h || !needle) return 0;
        if (h === needle) return 1200;
        if (h.startsWith(needle)) return 900 - Math.min(80, h.length - needle.length);
        var idx = h.indexOf(needle);
        if (idx !== -1) {
            var prev = idx > 0 ? h.charAt(idx - 1) : " ";
            var boundary = (prev === " " || prev === "-" || prev === "_" || prev === "." || prev === "/");
            return (boundary ? 650 : 420) - Math.min(60, idx * 2);
        }
        var hi = 0, streak = 0, bonus = 0;
        for (var ni = 0; ni < needle.length; ni++) {
            var found = h.indexOf(needle.charAt(ni), hi);
            if (found === -1) return 0;
            if (found === hi) {
                streak++;
                bonus += streak * 10;
            } else {
                streak = 0;
                if (found > 0 && " -_./".indexOf(h.charAt(found - 1)) !== -1)
                    bonus += 14;
            }
            hi = found + 1;
        }
        return 140 + Math.min(180, bonus) - Math.min(60, h.length);
    }

    function toFileUrl(path) {
        if (!path || path === "") return "";
        return "file://" + path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function resolveAppIcon(iconName, appId, appName) {
        var key = (iconName || "") + "|" + (appId || "") + "|" + (appName || "");
        var cached = lp._iconCache[key];
        if (cached !== undefined) return cached;

        var candidates = [iconName, appId, appName];
        var resolved = "";
        for (var i = 0; i < candidates.length; i++) {
            var c = candidates[i];
            if (!c || c === "") continue;
            if (c.startsWith("/")) { resolved = lp.toFileUrl(c); break; }
            if (c.startsWith("file://")) { resolved = c; break; }
            var p = Quickshell.iconPath(c, true);
            if (p && p !== "") { resolved = p; break; }
            var low = c.toLowerCase();
            if (low !== c) {
                var p2 = Quickshell.iconPath(low, true);
                if (p2 && p2 !== "") { resolved = p2; break; }
            }
        }
        lp._iconCache[key] = resolved;
        return resolved;
    }

    function rebuildDefaultApps() {
        var apps = lp.allApps;
        var out = new Array(apps.length);
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i];
            var freq = lp.freqMap[a.id] || 0;
            out[i] = {
                kind: "app",
                id: a.id,
                name: a.name,
                nameLower: a.nameLower,
                subtitle: a.subtitle,
                iconUrl: a.iconUrl,
                initial: a.initial,
                runInTerminal: a.runInTerminal,
                entry: a.entry,
                _s: freq * 100
            };
        }
        out.sort(function(a, b) {
            if (b._s !== a._s) return b._s - a._s;
            return a.nameLower < b.nameLower ? -1 : (a.nameLower > b.nameLower ? 1 : 0);
        });
        lp.defaultApps = out;
    }

    function rebuildApps() {
        var raw = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        var list = [];
        var seen = ({});
        for (var i = 0; i < raw.length; i++) {
            var e = raw[i];
            if (!e || !e.name || e.noDisplay) continue;
            var id = e.id || e.name;
            if (seen[id]) continue;
            seen[id] = true;
            var sub = (e.genericName && e.genericName !== e.name) ? e.genericName : (e.comment || "");
            var kw = "";
            if (e.keywords && e.keywords.length) {
                try { kw = e.keywords.join(" "); } catch (err) { kw = ""; }
            }
            var cats = "";
            if (e.categories && e.categories.length) {
                try { cats = e.categories.join(" "); } catch (err2) { cats = ""; }
            }
            list.push({
                id: id,
                name: e.name,
                nameLower: e.name.toLowerCase(),
                subtitle: sub,
                subLower: sub.toLowerCase(),
                iconUrl: lp.resolveAppIcon(e.icon, e.id, e.name),
                initial: e.name.trim().charAt(0).toUpperCase() || "A",
                runInTerminal: !!e.runInTerminal,
                searchBlob: (id + " " + kw + " " + cats).toLowerCase(),
                entry: e
            });
        }
        lp._lastRawAppCount = raw.length;
        lp._appsDirty = false;
        lp.allApps = list;
        lp.rebuildDefaultApps();
    }

    function rebuildWindows() {
        Hyprland.refreshToplevels();
        var toplevels = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        var list = [];
        for (var i = 0; i < toplevels.length; i++) {
            var t = toplevels[i];
            if (!t || !t.workspace || t.workspace.id <= 0) continue;
            var ipc = t.lastIpcObject || {};
            var appClass = ipc.class || ipc.initialClass || (t.wayland ? (t.wayland.appId || "") : "");
            var iconClass = /^(kitty-ws-.+|kitty-session.*|floating-kitty|bluetui-window|nmtui-window|tty-clock-window)$/i.test(appClass) ? "kitty" : appClass;
            var winKey = "win|" + iconClass;
            var iconUrl = lp._iconCache[winKey];
            if (iconUrl === undefined) {
                iconUrl = "";
                var entry = iconClass ? DesktopEntries.heuristicLookup(iconClass) : null;
                if (entry && entry.icon) iconUrl = Quickshell.iconPath(entry.icon, true);
                if (!iconUrl && iconClass) iconUrl = Quickshell.iconPath(iconClass.toLowerCase(), true);
                lp._iconCache[winKey] = iconUrl;
            }
            var title = t.title || appClass || "Window";
            list.push({
                kind: "window",
                id: t.address,
                address: t.address,
                name: title,
                titleLower: title.toLowerCase(),
                subtitle: (appClass || "Window") + " · WS " + (t.workspace.name || t.workspace.id),
                appClass: appClass,
                classLower: (appClass || "").toLowerCase(),
                wsName: (t.workspace.id < 10 ? "0" : "") + (t.workspace.name || String(t.workspace.id)),
                iconUrl: iconUrl,
                initial: (appClass || title).trim().charAt(0).toUpperCase() || "W",
                focusHistoryID: (ipc.focusHistoryID !== undefined) ? ipc.focusHistoryID : 999
            });
        }
        list.sort(function(a, b) {
            if (a.focusHistoryID !== b.focusHistoryID)
                return a.focusHistoryID - b.focusHistoryID;
            return a.wsName < b.wsName ? -1 : (a.wsName > b.wsName ? 1 : 0);
        });
        lp.allWindows = list;
    }

    function syncWall() {
        lp._wallBuf = "";
        wallSyncProc.running = false;
        wallSyncProc.running = true;
    }

    function loadFreq() {
        lp._freqBuf = "";
        freqReadProc.running = false;
        freqReadProc.running = true;
    }

    function saveFreq() {
        var payload = JSON.stringify({ freq: lp.freqMap, run: lp.runHistory.slice(0, 20) });
        freqWriteProc.running = false;
        freqWriteProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s' \"$1\" > \"$HOME/.config/hypr-themes/launcher_freq.json\"",
            "sh", payload
        ];
        freqWriteProc.running = true;
    }

    function bumpFreq(appId) {
        if (!appId) return;
        var next = Object.assign({}, lp.freqMap);
        next[appId] = (next[appId] || 0) + 1;
        lp.freqMap = next;
        lp.rebuildDefaultApps();
        lp.saveFreq();
    }

    function recordRun(cmd) {
        var next = [cmd];
        for (var i = 0; i < lp.runHistory.length && next.length < 20; i++) {
            if (lp.runHistory[i] !== cmd) next.push(lp.runHistory[i]);
        }
        lp.runHistory = next;
        lp.saveFreq();
    }

    function toggle(initialMode) {
        if (lp.open) {
            if (initialMode && initialMode !== "" && initialMode !== lp.mode) {
                lp.mode = initialMode;
                lp.selectedIdx = 0;
                if (initialMode === "windows") lp.rebuildWindows();
                return;
            }
            lp.close();
            return;
        }
        var nextMode = (initialMode && initialMode !== "") ? initialMode : "apps";
        lp.mode = nextMode;
        lp.query = "";
        lp.selectedIdx = 0;

        var rawCount = DesktopEntries.applications ? DesktopEntries.applications.values.length : 0;
        if (lp.allApps.length === 0 || lp._appsDirty || rawCount !== lp._lastRawAppCount)
            lp.rebuildApps();
        if (nextMode === "windows")
            lp.rebuildWindows();
        if (lp.wallSource === "")
            lp.syncWall();

        lp._warmed = true;
        lp.open = true;
        lp.opened();
    }

    function close() {
        lp.open = false;
    }

    function cycleMode(dir) {
        var order = ["apps", "windows", "run"];
        var idx = order.indexOf(lp.mode);
        if (idx < 0) idx = 0;
        lp.mode = order[(idx + dir + order.length) % order.length];
        lp.selectedIdx = 0;
        if (lp.mode === "windows") lp.rebuildWindows();
    }

    function setMode(m) {
        if (lp.query.startsWith("@") || lp.query.startsWith(">"))
            lp.query = lp.effectiveQuery;
        lp.mode = m;
        lp.selectedIdx = 0;
        if (m === "windows") lp.rebuildWindows();
    }

    function copyCalc() {
        if (lp.calcResult === "") return;
        execProc.running = false;
        execProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", lp.calcResult];
        execProc.running = true;
        lp.close();
    }

    function activateItem(item, inTerminal) {
        if (!item) return;
        lp.close();

        if (item.kind === "app") {
            lp.bumpFreq(item.id);
            var e = item.entry;
            if (!e) return;
            try {
                if (item.runInTerminal || inTerminal) {
                    var cmdList = e.command && e.command.length > 0 ? e.command : [];
                    if (cmdList.length > 0) {
                        Quickshell.execDetached({
                            command: ["kitty", "-e"].concat(cmdList),
                            workingDirectory: e.workingDirectory || ""
                        });
                    } else {
                        e.execute();
                    }
                } else {
                    e.execute();
                }
            } catch (err) {}
            return;
        }

        if (item.kind === "window" && item.address) {
            var addr = item.address.startsWith("0x") ? item.address : ("0x" + item.address);
            execProc.running = false;
            execProc.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' }))"];
            execProc.running = true;
            return;
        }

        if (item.kind === "run" && item.name) {
            lp.recordRun(item.name);
            if (inTerminal) {
                Quickshell.execDetached(["kitty", "-e", "sh", "-c", item.name + "; echo ''; read -n 1 -s -r -p 'Press any key to close...'"]);
            } else {
                Quickshell.execDetached(["sh", "-c", item.name]);
            }
        }
    }

    function activateSelected(inTerminal) {
        if (lp.isPureCalc) {
            lp.copyCalc();
            return;
        }
        var items = lp.filteredItems;
        if (items.length === 0) return;
        var idx = Math.max(0, Math.min(lp.selectedIdx, items.length - 1));
        lp.activateItem(items[idx], inTerminal);
    }

    function handleKey(ev, input, cols) {
        var n = lp.filteredItems.length;
        if (ev.key === Qt.Key_Escape) {
            if (input.text !== "") input.text = "";
            else lp.close();
            ev.accepted = true;
        } else if (ev.key === Qt.Key_Tab) {
            lp.cycleMode(1);
            ev.accepted = true;
        } else if (ev.key === Qt.Key_Backtab) {
            lp.cycleMode(-1);
            ev.accepted = true;
        } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
            lp.activateSelected(!!(ev.modifiers & Qt.ShiftModifier));
            ev.accepted = true;
        } else if (ev.key === Qt.Key_Down || ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_J)) {
            if (n > 0) { lp.selectedIdx = (lp.selectedIdx + cols < n) ? (lp.selectedIdx + cols) : (lp.selectedIdx % cols); lp.keyboardMoved(); }
            ev.accepted = true;
        } else if (ev.key === Qt.Key_Up || ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_K)) {
            if (n > 0) { lp.selectedIdx = (lp.selectedIdx - cols >= 0) ? (lp.selectedIdx - cols) : (n - 1); lp.keyboardMoved(); }
            ev.accepted = true;
        } else if ((ev.modifiers & Qt.AltModifier) && ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) {
            var pick = ev.key - Qt.Key_1;
            if (pick < n) {
                lp.selectedIdx = pick;
                lp.activateItem(lp.filteredItems[pick], !!(ev.modifiers & Qt.ShiftModifier));
            }
            ev.accepted = true;
        } else if (cols > 1 && ev.key === Qt.Key_Right && input.text === "") {
            if (n > 0) { lp.selectedIdx = (lp.selectedIdx + 1) % n; lp.keyboardMoved(); }
            ev.accepted = true;
        } else if (cols > 1 && ev.key === Qt.Key_Left && input.text === "") {
            if (n > 0) { lp.selectedIdx = (lp.selectedIdx - 1 + n) % n; lp.keyboardMoved(); }
            ev.accepted = true;
        }
    }

    onFilteredItemsChanged: {
        if (lp.selectedIdx >= lp.filteredItems.length)
            lp.selectedIdx = Math.max(0, lp.filteredItems.length - 1);
    }

    onEffectiveModeChanged: {
        if (lp.open && lp.effectiveMode === "windows")
            lp.rebuildWindows();
    }

    Connections {
        target: DesktopEntries.applications
        ignoreUnknownSignals: true
        function onValuesChanged() { lp._appsDirty = true; }
    }

    Timer {
        id: warmTimer
        interval: 220
        running: true
        repeat: false
        onTriggered: {
            if (lp.allApps.length === 0 || lp._appsDirty) lp.rebuildApps();
            lp._warmed = true;
        }
    }

    Component.onCompleted: {
        lp.loadFreq();
        lp.syncWall();
    }

    Process {
        id: wallSyncProc
        running: false
        command: [
            "sh", "-c",
            "W=$(readlink -f \"$HOME/.config/hypr/current_wallpaper\" 2>/dev/null || true); " +
            "B=\"$HOME/.config/hypr-themes/launcher_banner.jpg\"; " +
            "if [ -n \"$W\" ] && [ -f \"$W\" ]; then " +
            "  WT=$(stat -c %Y \"$W\" 2>/dev/null || echo 0); " +
            "  BT=$(stat -c %Y \"$B\" 2>/dev/null || echo 0); " +
            "  LT=$(stat -c %Y \"$HOME/.config/hypr/current_wallpaper\" 2>/dev/null || echo 0); " +
            "  [ \"$LT\" -gt \"$WT\" ] && WT=\"$LT\"; " +
            "  if [ -f \"$B\" ] && [ -s \"$B\" ] && [ \"$BT\" -ge \"$WT\" ]; then " +
            "    printf '%s|%s\\n' \"$B\" \"$BT:$W\"; " +
            "  else " +
            "    printf '%s|%s\\n' \"$W\" \"$WT:$W\"; " +
            "    if command -v vipsthumbnail >/dev/null 2>&1; then " +
            "      TMP=\"${B%.jpg}.tmp.jpg\"; " +
            "      (vipsthumbnail \"$W\" --size 960x540 -o \"${TMP}[Q=84,strip]\" >/dev/null 2>&1 && mv -f \"$TMP\" \"$B\") & " +
            "    fi; " +
            "  fi; " +
            "elif [ -f \"$B\" ]; then " +
            "  printf '%s|%s\\n' \"$B\" \"$(stat -c %Y \"$B\" 2>/dev/null || echo 1)\"; " +
            "fi"
        ]
        stdout: SplitParser {
            onRead: function(line) { lp._wallBuf = line.trim(); }
        }
        onExited: {
            if (!lp._wallBuf) return;
            var parts = lp._wallBuf.split("|");
            var path = parts[0] || "";
            var stamp = parts.slice(1).join("|") || path;
            if (!path) return;
            var url = lp.toFileUrl(path);
            if (stamp !== lp._wallStamp || url !== lp.wallSource) {
                lp._wallStamp = stamp;
                if (lp.wallSource === url) {
                    lp.wallSource = "";
                    Qt.callLater(function() { lp.wallSource = url; });
                } else {
                    lp.wallSource = url;
                }
            }
        }
    }

    Process {
        id: freqReadProc
        running: false
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/launcher_freq.json\" 2>/dev/null || true"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { lp._freqBuf += chunk; }
        }
        onExited: {
            if (!lp._freqBuf || lp._freqBuf.trim() === "") return;
            try {
                var obj = JSON.parse(lp._freqBuf);
                if (obj && obj.freq) lp.freqMap = obj.freq;
                if (obj && Array.isArray(obj.run)) lp.runHistory = obj.run;
                if (lp.allApps.length > 0) lp.rebuildDefaultApps();
            } catch (e) {}
        }
    }

    Process { id: freqWriteProc; running: false }
    Process { id: execProc; running: false }

    // =====================================================================
    // 8 THEME LAUNCHERS (Pre-warmed persistent PanelWindow for <10ms open)
    // =====================================================================
    LazyLoader {
        id: winLoader
        active: lp._warmed || lp.open

        PanelWindow {
            id: launchWin
            visible: lp.open

            property bool _focusReleased: false
            WlrLayershell.namespace: "quickshell-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: !lp.open
                ? WlrKeyboardFocus.None
                : (launchWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                id: focusReleaseTimer
                interval: 60
                repeat: false
                onTriggered: launchWin._focusReleased = true
            }

            Connections {
                target: lp
                function onOpenChanged() {
                    if (lp.open) {
                        launchWin._focusReleased = false;
                        focusReleaseTimer.restart();
                    } else {
                        focusReleaseTimer.stop();
                        launchWin._focusReleased = false;
                    }
                }
            }

            Component.onCompleted: {
                if (lp.open) {
                    launchWin._focusReleased = false;
                    focusReleaseTimer.restart();
                }
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Rectangle {
                id: scrim
                anchors.fill: parent
                color: "#52000000"
                opacity: lp.open ? 1.0 : 0.0
                Behavior on opacity {
                    enabled: lp.open
                    NumberAnimation { duration: 70; easing.type: Easing.OutCubic }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: lp.close()
                }

                Component {
                    id: wallArtComp

                    Image {
                        anchors.fill: parent
                        source: lp.wallSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        smooth: true
                        mipmap: true
                        sourceSize: Qt.size(960, 540)
                        opacity: status === Image.Ready ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 80 } }
                    }
                }

                Loader {
                    id: viewLoader
                    anchors.fill: parent
                    sourceComponent: {
                        if (lp.effectiveStyle === "monolith") return monolithView;
                        if (lp.effectiveStyle === "kintsugi") return kintsugiView;
                        if (lp.effectiveStyle === "nordic") return nordicView;
                        if (lp.effectiveStyle === "matcha") return matchaView;
                        if (lp.effectiveStyle === "terracotta") return terracottaView;
                        if (lp.effectiveStyle === "yozakura") return yozakuraView;
                        if (lp.effectiveStyle === "saffron") return saffronView;
                        return sumiView;
                    }
                }

                // =========================================================
                // 01. SUMI-INK — Pitch-Black Architectural Index Split
                // =========================================================
                Component {
                    id: sumiView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: sumiCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 788)
                            height: Math.min(parent.height - 100, 468)
                            radius: 4
                            color: "#F4040406"
                            border.width: 1
                            border.color: "#1AFFFFFF"
                            clip: true
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) sumiInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    sumiList.positionViewAtBeginning();
                                    sumiInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) sumiInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            MouseArea { anchors.fill: parent }

                            // Surgical top-left accent rule
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                width: 88
                                height: 2
                                color: lp.accentColor
                                z: 2
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Top razor command bar + underline mode tabs
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 52
                                    color: "#08080B"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 18
                                        anchors.rightMargin: 18
                                        spacing: 12

                                        Text {
                                            text: lp.themeMark
                                            color: lp.accentColor
                                            font.family: "Noto Sans CJK JP"
                                            font.pixelSize: 15
                                            font.weight: Font.Bold
                                        }

                                        TextInput {
                                            id: sumiInput
                                            Layout.fillWidth: true
                                            color: lp.fgPrimary
                                            selectionColor: lp.accentColor
                                            selectedTextColor: lp.fgOnAccent
                                            font.family: lp.uiFont
                                            font.pixelSize: 14
                                            clip: true
                                            selectByMouse: true
                                            Component.onCompleted: text = lp.query
                                            Connections {
                                                target: lp
                                                function onQueryChanged() { if (sumiInput.text !== lp.query) sumiInput.text = lp.query; }
                                            }
                                            onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                            Keys.onPressed: function(ev) { lp.handleKey(ev, sumiInput, 1); }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: sumiInput.text === ""
                                                text: lp.effectiveMode === "windows" ? "Jump to window..." : (lp.effectiveMode === "run" ? "Run shell command..." : "Search apps, @win, >run...")
                                                color: lp.fgDim
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                            }
                                        }

                                        Text {
                                            visible: lp.calcResult !== ""
                                            text: "= " + lp.calcResult
                                            color: lp.accentColor
                                            font.family: lp.monoFont
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                        }

                                        Row {
                                            spacing: 14

                                            Repeater {
                                                model: [
                                                    { id: "apps", label: "APPS" },
                                                    { id: "windows", label: "WIN" },
                                                    { id: "run", label: "RUN" }
                                                ]
                                                delegate: Item {
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool act: lp.effectiveMode === modelData.id
                                                    width: sTabTxt.implicitWidth
                                                    height: 52

                                                    Text {
                                                        id: sTabTxt
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        color: parent.act ? lp.fgPrimary : lp.fgDim
                                                        font.family: lp.monoFont
                                                        font.pixelSize: 10
                                                        font.weight: parent.act ? Font.DemiBold : Font.Normal
                                                        font.letterSpacing: 1.2
                                                    }

                                                    Rectangle {
                                                        visible: parent.act
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        height: 2
                                                        color: lp.accentColor
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: -4
                                                        anchors.rightMargin: -4
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: { lp.setMode(modelData.id); sumiInput.forceActiveFocus(); }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 1
                                        color: "#16FFFFFF"
                                    }
                                }

                                // Split body: left precision list + right framed wallpaper & spec rail
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 0

                                    ListView {
                                        id: sumiList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        clip: true
                                        topMargin: 6
                                        bottomMargin: 6
                                        boundsBehavior: Flickable.StopAtBounds

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                if (lp.selectedIdx >= 0) sumiList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                            }
                                        }
                                        SlimScrollBar { target: sumiList }

                                        delegate: Rectangle {
                                            id: sumiRow
                                            required property var modelData
                                            required property int index
                                            readonly property bool isSel: index === lp.selectedIdx
                                            width: sumiList.width
                                            height: 42
                                            color: isSel ? "#11FFFFFF" : (sMa.containsMouse ? "#08FFFFFF" : "transparent")

                                            Rectangle {
                                                visible: sumiRow.isSel
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: 2
                                                color: lp.accentColor
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 16
                                                anchors.rightMargin: 16
                                                spacing: 11

                                                Text {
                                                    text: (sumiRow.index < 9 ? "0" : "") + (sumiRow.index + 1)
                                                    color: sumiRow.isSel ? lp.accentColor : lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    Layout.preferredWidth: 18
                                                }

                                                Item {
                                                    Layout.preferredWidth: 22
                                                    Layout.preferredHeight: 22
                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: sumiRow.modelData.iconUrl !== ""
                                                        source: sumiRow.modelData.iconUrl
                                                        implicitSize: 20
                                                        mipmap: true
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: sumiRow.modelData.iconUrl === ""
                                                        text: sumiRow.modelData.glyph || sumiRow.modelData.initial || "A"
                                                        color: sumiRow.isSel ? lp.accentColor : lp.fgMuted
                                                        font.family: sumiRow.modelData.glyph ? lp.iconFont : lp.uiFont
                                                        font.pixelSize: 12
                                                        font.weight: Font.DemiBold
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: sumiRow.modelData.name || ""
                                                    color: sumiRow.isSel ? "#ffffff" : lp.fgPrimary
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 13
                                                    font.weight: sumiRow.isSel ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: sumiRow.modelData.kind === "window" && !!(sumiRow.modelData.wsName)
                                                    text: "WS " + (sumiRow.modelData.wsName || "")
                                                    color: sumiRow.isSel ? lp.accentColor : lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                }

                                                Text {
                                                    visible: sumiRow.isSel && sumiRow.modelData.kind !== "window"
                                                    text: "↵"
                                                    color: lp.accentColor
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 12
                                                }
                                            }

                                            MouseArea {
                                                id: sMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: lp.selectedIdx = sumiRow.index
                                                onClicked: function(ev) { lp.activateItem(sumiRow.modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 1
                                        Layout.fillHeight: true
                                        color: "#16FFFFFF"
                                    }

                                    // Right inspector rail: crisp framed wallpaper + selected spec sheet
                                    Rectangle {
                                        Layout.preferredWidth: 274
                                        Layout.fillHeight: true
                                        color: "#070709"

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 12

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 162
                                                radius: 2
                                                color: "#0B0B0F"
                                                border.width: 1
                                                border.color: "#1AFFFFFF"
                                                clip: true

                                                Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                                                Rectangle {
                                                    anchors.fill: parent
                                                    gradient: Gradient {
                                                        orientation: Gradient.Vertical
                                                        GradientStop { position: 0.0; color: "#12040406" }
                                                        GradientStop { position: 0.7; color: "#28040406" }
                                                        GradientStop { position: 1.0; color: "#C8040406" }
                                                    }
                                                }

                                                Text {
                                                    anchors.left: parent.left
                                                    anchors.bottom: parent.bottom
                                                    anchors.margins: 10
                                                    text: String(lp.filteredItems.length) + " " + lp.effectiveMode.toUpperCase()
                                                    color: lp.fgMuted
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    font.letterSpacing: 1.1
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                spacing: 8
                                                visible: lp.selectedItem !== null

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 10

                                                    Item {
                                                        Layout.preferredWidth: 28
                                                        Layout.preferredHeight: 28
                                                        IconImage {
                                                            anchors.centerIn: parent
                                                            visible: !!(lp.selectedItem && lp.selectedItem.iconUrl !== "")
                                                            source: lp.selectedItem ? lp.selectedItem.iconUrl : ""
                                                            implicitSize: 26
                                                            mipmap: true
                                                        }
                                                        Text {
                                                            anchors.centerIn: parent
                                                            visible: !!(lp.selectedItem && lp.selectedItem.iconUrl === "")
                                                            text: lp.selectedItem ? (lp.selectedItem.glyph || lp.selectedItem.initial || "A") : ""
                                                            color: lp.accentColor
                                                            font.family: (lp.selectedItem && lp.selectedItem.glyph) ? lp.iconFont : lp.uiFont
                                                            font.pixelSize: 16
                                                            font.weight: Font.DemiBold
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: lp.selectedItem ? lp.selectedItem.name : ""
                                                        color: "#ffffff"
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 14
                                                        font.weight: Font.DemiBold
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: (lp.selectedItem && lp.selectedItem.subtitle) ? lp.selectedItem.subtitle : "Desktop application"
                                                    color: lp.fgMuted
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 12
                                                    wrapMode: Text.WordWrap
                                                    maximumLineCount: 4
                                                    elide: Text.ElideRight
                                                }

                                                Item { Layout.fillHeight: true }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 1
                                                color: "#14FFFFFF"
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "TAB mode"
                                                    color: lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: "⇧↵ term · ↵ open"
                                                    color: lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 02. MONOLITH — Pitch-Black Detached Command Blade + Sheet
                // =========================================================
                Component {
                    id: monolithView

                    Item {
                        anchors.fill: parent

                        Column {
                            id: monoStack
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 624)
                            spacing: 8
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) monoInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    monoList.positionViewAtBeginning();
                                    monoInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) monoInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            // Blade 1: Architectural Command Bar
                            Rectangle {
                                width: parent.width
                                height: 50
                                radius: 8
                                color: "#F4040406"
                                border.width: 1
                                border.color: monoInput.activeFocus ? lp.accentColor : "#1EFFFFFF"

                                MouseArea { anchors.fill: parent }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 12

                                    Text {
                                        text: "󰍉"
                                        color: lp.accentColor
                                        font.family: lp.iconFont
                                        font.pixelSize: 15
                                    }

                                    TextInput {
                                        id: monoInput
                                        Layout.fillWidth: true
                                        color: lp.fgPrimary
                                        selectionColor: lp.accentColor
                                        selectedTextColor: lp.fgOnAccent
                                        font.family: lp.uiFont
                                        font.pixelSize: 15
                                        clip: true
                                        selectByMouse: true
                                        Component.onCompleted: text = lp.query
                                        Connections {
                                            target: lp
                                            function onQueryChanged() { if (monoInput.text !== lp.query) monoInput.text = lp.query; }
                                        }
                                        onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                        Keys.onPressed: function(ev) { lp.handleKey(ev, monoInput, 1); }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: monoInput.text === ""
                                            text: lp.effectiveMode === "windows" ? "Switch window..." : (lp.effectiveMode === "run" ? "Execute command..." : "Search apps...")
                                            color: lp.fgDim
                                            font.family: lp.uiFont
                                            font.pixelSize: 15
                                        }
                                    }

                                    Text {
                                        visible: lp.calcResult !== ""
                                        text: "= " + lp.calcResult
                                        color: lp.accentColor
                                        font.family: lp.monoFont
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                    }

                                    Row {
                                        spacing: 12
                                        Repeater {
                                            model: [
                                                { id: "apps", label: "Apps" },
                                                { id: "windows", label: "Win" },
                                                { id: "run", label: "Run" }
                                            ]
                                            delegate: Item {
                                                required property var modelData
                                                required property int index
                                                readonly property bool act: lp.effectiveMode === modelData.id
                                                width: mTabTxt.implicitWidth
                                                height: 50

                                                Text {
                                                    id: mTabTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: parent.act ? lp.fgPrimary : lp.fgDim
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 12
                                                    font.weight: parent.act ? Font.DemiBold : Font.Normal
                                                }

                                                Rectangle {
                                                    visible: parent.act
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.bottom: parent.bottom
                                                    height: 2
                                                    color: lp.accentColor
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: -4
                                                    anchors.rightMargin: -4
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: { lp.setMode(modelData.id); monoInput.forceActiveFocus(); }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Blade 2: Pitch-Black Precision Results Sheet
                            Rectangle {
                                width: parent.width
                                height: Math.min(launchWin.screen.height - 180, 396)
                                radius: 8
                                color: "#F2040406"
                                border.width: 1
                                border.color: "#1AFFFFFF"
                                clip: true

                                MouseArea { anchors.fill: parent }

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    ListView {
                                        id: monoList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        clip: true
                                        topMargin: 6
                                        bottomMargin: 6
                                        boundsBehavior: Flickable.StopAtBounds

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                if (lp.selectedIdx >= 0) monoList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                            }
                                        }
                                        SlimScrollBar { target: monoList }

                                        delegate: Rectangle {
                                            id: monoRow
                                            required property var modelData
                                            required property int index
                                            readonly property bool isSel: index === lp.selectedIdx
                                            width: monoList.width
                                            height: 46
                                            color: isSel ? "#11FFFFFF" : (mgMa.containsMouse ? "#08FFFFFF" : "transparent")

                                            Rectangle {
                                                visible: monoRow.isSel
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: 2
                                                color: lp.accentColor
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 16
                                                anchors.rightMargin: 16
                                                spacing: 12

                                                Item {
                                                    Layout.preferredWidth: 26
                                                    Layout.preferredHeight: 26
                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: monoRow.modelData.iconUrl !== ""
                                                        source: monoRow.modelData.iconUrl
                                                        implicitSize: 24
                                                        mipmap: true
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: monoRow.modelData.iconUrl === ""
                                                        text: monoRow.modelData.glyph || monoRow.modelData.initial || "A"
                                                        color: monoRow.isSel ? lp.accentColor : lp.fgMuted
                                                        font.family: monoRow.modelData.glyph ? lp.iconFont : lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: Font.DemiBold
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: monoRow.modelData.name || ""
                                                        color: monoRow.isSel ? "#ffffff" : lp.fgPrimary
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: monoRow.isSel ? Font.DemiBold : Font.Normal
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: (monoRow.modelData.subtitle || "") !== ""
                                                        text: monoRow.modelData.subtitle || ""
                                                        color: lp.fgDim
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 11
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Text {
                                                    visible: monoRow.modelData.kind === "window" && !!(monoRow.modelData.wsName)
                                                    text: "WS " + (monoRow.modelData.wsName || "")
                                                    color: monoRow.isSel ? lp.accentColor : lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                }

                                                Text {
                                                    visible: monoRow.isSel && monoRow.modelData.kind !== "window"
                                                    text: "↵"
                                                    color: lp.accentColor
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 12
                                                }
                                            }

                                            MouseArea {
                                                id: mgMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: lp.selectedIdx = monoRow.index
                                                onClicked: function(ev) { lp.activateItem(monoRow.modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: "#14FFFFFF"
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 28
                                        color: "#070709"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 16
                                            anchors.rightMargin: 16

                                            Text {
                                                text: String(lp.filteredItems.length) + " " + lp.effectiveMode.toUpperCase()
                                                color: lp.fgDim
                                                font.family: lp.monoFont
                                                font.pixelSize: 10
                                                font.letterSpacing: 0.8
                                            }

                                            Item { Layout.fillWidth: true }

                                            Text {
                                                text: "TAB mode  ·  ⇧↵ term  ·  ESC close"
                                                color: lp.fgDim
                                                font.family: lp.monoFont
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 03. VELVET INDIGO (kintsugi) — Centered Sculpted Indigo + Right Rounded Art
                // =========================================================
                Component {
                    id: kintsugiView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: kinCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 820)
                            height: Math.min(parent.height - 100, 488)
                            radius: 18
                            color: lp.bgTint(0.949)
                            border.width: 1
                            border.color: lp.aTint(0.157)
                            clip: true
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) kinInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    kinGrid.positionViewAtBeginning();
                                    kinInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) kinInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            MouseArea { anchors.fill: parent }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 16

                                // Left pane: Sculpted search pill + 2-column lavender grid
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 46
                                        radius: 13
                                        color: lp.tonalBg
                                        border.width: 1
                                        border.color: kinInput.activeFocus ? lp.accentColor : lp.aTint(0.133)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 26
                                                Layout.preferredHeight: 26
                                                radius: 8
                                                color: lp.aTint(0.118)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: lp.themeMark
                                                    color: lp.accentHi
                                                    font.family: "Noto Sans CJK JP"
                                                    font.pixelSize: 13
                                                    font.weight: Font.Bold
                                                }
                                            }

                                            TextInput {
                                                id: kinInput
                                                Layout.fillWidth: true
                                                color: lp.fgPrimary
                                                selectionColor: lp.accentColor
                                                selectedTextColor: lp.fgOnAccent
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                                clip: true
                                                selectByMouse: true
                                                Component.onCompleted: text = lp.query
                                                Connections {
                                                    target: lp
                                                    function onQueryChanged() { if (kinInput.text !== lp.query) kinInput.text = lp.query; }
                                                }
                                                onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                                Keys.onPressed: function(ev) { lp.handleKey(ev, kinInput, 2); }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: kinInput.text === ""
                                                    text: "Search..."
                                                    color: lp.fgDim
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 14
                                                }
                                            }

                                            Text {
                                                visible: lp.calcResult !== ""
                                                text: "= " + lp.calcResult
                                                color: lp.accentHi
                                                font.family: lp.monoFont
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                            }
                                        }
                                    }

                                    GridView {
                                        id: kinGrid
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds
                                        cellWidth: Math.max(160, Math.floor((width - 10) / 2))
                                        cellHeight: 54

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                if (lp.selectedIdx >= 0) kinGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                            }
                                        }
                                        SlimScrollBar { target: kinGrid }

                                        delegate: Item {
                                            width: kinGrid.cellWidth
                                            height: kinGrid.cellHeight
                                            readonly property bool isSel: index === lp.selectedIdx

                                            Rectangle {
                                                anchors.fill: parent
                                                anchors.margins: 4
                                                radius: 12
                                                color: isSel ? lp.aTint(0.20) : (kMa.containsMouse ? lp.aTint(0.094) : lp.tonalBg)
                                                border.width: 1
                                                border.color: isSel ? lp.aTint(0.62) : lp.aTint(0.078)
                                                Behavior on color { ColorAnimation { duration: 100 } }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 12
                                                    anchors.rightMargin: 12
                                                    spacing: 10

                                                    Item {
                                                        Layout.preferredWidth: 26; Layout.preferredHeight: 26
                                                        IconImage {
                                                            anchors.centerIn: parent
                                                            visible: modelData.iconUrl !== ""
                                                            source: modelData.iconUrl
                                                            implicitSize: 24
                                                            mipmap: true
                                                        }
                                                        Text {
                                                            anchors.centerIn: parent
                                                            visible: modelData.iconUrl === ""
                                                            text: modelData.glyph || modelData.initial || "A"
                                                            color: isSel ? lp.accentColor : lp.accentHi
                                                            font.family: modelData.glyph ? lp.iconFont : lp.uiFont
                                                            font.pixelSize: 13
                                                            font.weight: Font.DemiBold
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.name || ""
                                                        color: lp.fgPrimary
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: isSel ? Font.DemiBold : Font.Normal
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                MouseArea {
                                                    id: kMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onEntered: lp.selectedIdx = index
                                                    onClicked: function(ev) { lp.activateItem(modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Right pane: Rounded live wallpaper portrait + soft mode pills
                                Rectangle {
                                    Layout.preferredWidth: 240
                                    Layout.fillHeight: true
                                    radius: 14
                                    color: lp.tonalBg
                                    border.width: 1
                                    border.color: lp.aTint(0.157)
                                    clip: true

                                    Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            orientation: Gradient.Vertical
                                            GradientStop { position: 0.0; color: lp.bgTint(0.078) }
                                            GradientStop { position: 0.65; color: lp.bgTint(0.282) }
                                            GradientStop { position: 1.0; color: lp.bgTint(0.902) }
                                        }
                                    }

                                    Row {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 14
                                        spacing: 6

                                        Repeater {
                                            model: [
                                                { id: "apps", label: "Apps" },
                                                { id: "windows", label: "Win" },
                                                { id: "run", label: "Run" }
                                            ]
                                            delegate: Rectangle {
                                                readonly property bool act: lp.effectiveMode === modelData.id
                                                height: 26
                                                width: kModeLbl.implicitWidth + 18
                                                radius: 13
                                                color: act ? lp.aTint(0.24) : lp.tonalTint(0.722)
                                                border.width: 1
                                                border.color: act ? lp.aTint(0.68) : lp.aTint(0.149)

                                                Text {
                                                    id: kModeLbl
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: act ? lp.fgPrimary : lp.fgMuted
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 11
                                                    font.weight: act ? Font.DemiBold : Font.Medium
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: { lp.setMode(modelData.id); kinInput.forceActiveFocus(); }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 04. NORDIC — Centered Frosted Minimal Spotlight
                // =========================================================
                Component {
                    id: nordicView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: nordCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 580)
                            height: Math.min(parent.height - 100, 500)
                            radius: 16
                            color: lp.bgTint(0.933)
                            border.width: 1
                            border.color: lp.aTint(0.188)
                            clip: true
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) nordInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    nordList.positionViewAtBeginning();
                                    nordInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) nordInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                // Clean inset panoramic wallpaper strip
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 108
                                    radius: 11
                                    color: lp.tonalBg
                                    border.width: 1
                                    border.color: lp.aTint(0.157)
                                    clip: true

                                    Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            orientation: Gradient.Vertical
                                            GradientStop { position: 0.0; color: lp.bgTint(0.078) }
                                            GradientStop { position: 1.0; color: lp.bgTint(0.533) }
                                        }
                                    }
                                }

                                // Frosted search bar
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: 10
                                    color: lp.tonalBg
                                    border.width: 1
                                    border.color: nordInput.activeFocus ? lp.accentColor : lp.aTint(0.141)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        spacing: 10

                                        Text {
                                            text: lp.themeMark
                                            color: lp.accentColor
                                            font.family: "Noto Sans CJK JP"
                                            font.pixelSize: 14
                                        }

                                        TextInput {
                                            id: nordInput
                                            Layout.fillWidth: true
                                            color: lp.fgPrimary
                                            selectionColor: lp.accentColor
                                            selectedTextColor: lp.fgOnAccent
                                            font.family: lp.uiFont
                                            font.pixelSize: 14
                                            clip: true
                                            selectByMouse: true
                                            Component.onCompleted: text = lp.query
                                            Connections {
                                                target: lp
                                                function onQueryChanged() { if (nordInput.text !== lp.query) nordInput.text = lp.query; }
                                            }
                                            onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                            Keys.onPressed: function(ev) { lp.handleKey(ev, nordInput, 1); }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: nordInput.text === ""
                                                text: "Search apps..."
                                                color: lp.fgDim
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                            }
                                        }

                                        Text {
                                            visible: lp.calcResult !== ""
                                            text: "= " + lp.calcResult
                                            color: lp.accentHi
                                            font.family: lp.monoFont
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                        }
                                    }
                                }

                                // Crisp single-column glacial list
                                ListView {
                                    id: nordList
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    spacing: 4
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            if (lp.selectedIdx >= 0) nordList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                        }
                                    }
                                    SlimScrollBar { target: nordList }

                                    delegate: Rectangle {
                                        readonly property bool isSel: index === lp.selectedIdx
                                        width: nordList.width - (nordList.contentHeight > nordList.height + 1 ? 10 : 0)
                                        height: 44
                                        radius: 10
                                        color: isSel ? lp.aTint(0.20) : (nMa.containsMouse ? lp.aTint(0.071) : "transparent")
                                        border.width: isSel ? 1 : 0
                                        border.color: lp.aTint(0.58)
                                        Behavior on color { ColorAnimation { duration: 90 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 13
                                            anchors.rightMargin: 13
                                            spacing: 12

                                            Item {
                                                Layout.preferredWidth: 24; Layout.preferredHeight: 24
                                                IconImage {
                                                    anchors.centerIn: parent
                                                    visible: modelData.iconUrl !== ""
                                                    source: modelData.iconUrl
                                                    implicitSize: 22
                                                    mipmap: true
                                                }
                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: modelData.iconUrl === ""
                                                    text: modelData.glyph || modelData.initial || "A"
                                                    color: lp.accentColor
                                                    font.family: modelData.glyph ? lp.iconFont : lp.uiFont
                                                    font.pixelSize: 12
                                                    font.weight: Font.DemiBold
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.name || ""
                                                color: isSel ? lp.fgPrimary : lp.fgMuted
                                                font.family: lp.uiFont
                                                font.pixelSize: 13
                                                font.weight: isSel ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: nMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: lp.selectedIdx = index
                                            onClicked: function(ev) { lp.activateItem(modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 05. MATCHA — Sumi-Pine Obsidian & Ceremonial Jade Zen Bento
                // =========================================================
                Component {
                    id: matchaView

                    Item {
                        anchors.fill: parent

                        Row {
                            id: bentoRow
                            anchors.centerIn: parent
                            spacing: 10
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) matchaInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    matchaList.positionViewAtBeginning();
                                    matchaInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) matchaInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            // Left Bento Card: Sumi-Pine Obsidian Search + Bamboo-Accent List
                            Rectangle {
                                width: 458
                                height: 478
                                radius: 14
                                color: lp.bgTint(0.961)
                                border.width: 1
                                border.color: lp.fgTint(0.11)
                                clip: true

                                // Crisp ceremonial matcha top hairline
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 24
                                    anchors.rightMargin: 24
                                    height: 1
                                    color: lp.aTint(0.267)
                                }

                                MouseArea { anchors.fill: parent }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 44
                                        radius: 10
                                        color: lp.tonalBg
                                        border.width: 1
                                        border.color: matchaInput.activeFocus ? lp.accentColor : lp.fgTint(0.11)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 14
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 26
                                                Layout.preferredHeight: 26
                                                radius: 7
                                                color: lp.aTint(0.11)
                                                border.width: 1
                                                border.color: lp.aTint(0.212)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: lp.themeMark
                                                    color: lp.accentColor
                                                    font.family: "Noto Sans CJK JP"
                                                    font.pixelSize: 13
                                                    font.bold: true
                                                }
                                            }

                                            TextInput {
                                                id: matchaInput
                                                Layout.fillWidth: true
                                                color: lp.fgPrimary
                                                selectionColor: lp.accentColor
                                                selectedTextColor: lp.fgOnAccent
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                                clip: true
                                                selectByMouse: true
                                                Component.onCompleted: text = lp.query
                                                Connections {
                                                    target: lp
                                                    function onQueryChanged() { if (matchaInput.text !== lp.query) matchaInput.text = lp.query; }
                                                }
                                                onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                                Keys.onPressed: function(ev) { lp.handleKey(ev, matchaInput, 1); }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: matchaInput.text === ""
                                                    text: "Search..."
                                                    color: lp.fgDim
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 14
                                                }
                                            }

                                            Text {
                                                visible: lp.calcResult !== ""
                                                text: "= " + lp.calcResult
                                                color: lp.accentColor
                                                font.family: lp.monoFont
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                            }
                                        }
                                    }

                                    ListView {
                                        id: matchaList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        spacing: 4
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                if (lp.selectedIdx >= 0) matchaList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                            }
                                        }
                                        SlimScrollBar { target: matchaList }

                                        delegate: Rectangle {
                                            id: matchaRowItem
                                            readonly property bool isSel: index === lp.selectedIdx
                                            width: matchaList.width - (matchaList.contentHeight > matchaList.height + 1 ? 10 : 0)
                                            height: 44
                                            radius: 9
                                            color: isSel ? lp.aTint(0.094) : (mMa.containsMouse ? lp.fgTint(0.055) : "transparent")
                                            border.width: isSel ? 1 : 0
                                            border.color: lp.aTint(0.267)

                                            // Signature vertical ceremonial matcha bamboo indicator
                                            Rectangle {
                                                visible: matchaRowItem.isSel
                                                anchors.left: parent.left
                                                anchors.leftMargin: 4
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 3
                                                height: 20
                                                radius: 1.5
                                                color: lp.accentColor
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 15
                                                anchors.rightMargin: 12
                                                spacing: 12

                                                Item {
                                                    Layout.preferredWidth: 24; Layout.preferredHeight: 24
                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: modelData.iconUrl !== ""
                                                        source: modelData.iconUrl
                                                        implicitSize: 22
                                                        mipmap: true
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: modelData.iconUrl === ""
                                                        text: modelData.glyph || modelData.initial || "A"
                                                        color: isSel ? lp.accentColor : lp.fgMuted
                                                        font.family: modelData.glyph ? lp.iconFont : lp.uiFont
                                                        font.pixelSize: 12
                                                        font.weight: Font.DemiBold
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.name || ""
                                                    color: isSel ? lp.fgPrimary : lp.fgMuted
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 13
                                                    font.weight: isSel ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: isSel
                                                    text: "↵"
                                                    color: lp.accentColor
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 12
                                                }
                                            }

                                            MouseArea {
                                                id: mMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: lp.selectedIdx = index
                                                onClicked: function(ev) { lp.activateItem(modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                            }
                                        }
                                    }
                                }
                            }

                            // Right Bento Stack: Framed Live Wallpaper + Refined App Spotlight
                            Column {
                                width: 292
                                spacing: 10

                                Rectangle {
                                    width: parent.width
                                    height: 282
                                    radius: 14
                                    color: lp.tonalBg
                                    border.width: 1
                                    border.color: lp.fgTint(0.11)
                                    clip: true

                                    MouseArea { anchors.fill: parent }
                                    Loader { anchors.fill: parent; sourceComponent: wallArtComp }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 186
                                    radius: 14
                                    color: lp.bgTint(0.961)
                                    border.width: 1
                                    border.color: lp.fgTint(0.11)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: lp.activateSelected(false)
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 18
                                        spacing: 10
                                        visible: lp.selectedItem !== null

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 12

                                            Rectangle {
                                                Layout.preferredWidth: 50
                                                Layout.preferredHeight: 50
                                                radius: 12
                                                color: lp.tonalBg
                                                border.width: 1
                                                border.color: lp.aTint(0.173)

                                                IconImage {
                                                    anchors.centerIn: parent
                                                    visible: !!(lp.selectedItem && lp.selectedItem.iconUrl !== "")
                                                    source: lp.selectedItem ? lp.selectedItem.iconUrl : ""
                                                    implicitSize: 34
                                                    mipmap: true
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: !!(lp.selectedItem && lp.selectedItem.iconUrl === "")
                                                    text: lp.selectedItem ? (lp.selectedItem.glyph || lp.selectedItem.initial || "A") : ""
                                                    color: lp.accentColor
                                                    font.family: (lp.selectedItem && lp.selectedItem.glyph) ? lp.iconFont : lp.uiFont
                                                    font.pixelSize: 18
                                                    font.weight: Font.DemiBold
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 3

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: lp.selectedItem ? lp.selectedItem.name : ""
                                                    color: lp.fgPrimary
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 15
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    text: "ENTER TO LAUNCH"
                                                    color: lp.accentColor
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    font.letterSpacing: 0.8
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: (lp.selectedItem && lp.selectedItem.subtitle) ? lp.selectedItem.subtitle : "Application"
                                            color: lp.fgDim
                                            font.family: lp.uiFont
                                            font.pixelSize: 12
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 3
                                            elide: Text.ElideRight
                                        }

                                        Item { Layout.fillHeight: true }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 06. TERRACOTTA — Left-Docked Pitch-Black Studio Drawer
                // =========================================================
                Component {
                    id: terracottaView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: terraCard
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: lp.open ? 60 : 48
                            width: Math.min(parent.width - 96, 436)
                            height: Math.min(parent.height - 96, 620)
                            radius: 8
                            color: "#F4040406"
                            border.width: 1
                            border.color: "#1AFFFFFF"
                            clip: true
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) terraInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    terraList.positionViewAtBeginning();
                                    terraInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) terraInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on anchors.leftMargin { enabled: lp.open; NumberAnimation { duration: 80; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            MouseArea { anchors.fill: parent }

                            // Crisp 2px left architectural spine
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: 2
                                color: lp.accentColor
                                z: 2
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Compact wallpaper header with integrated underline mode tabs
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 102
                                    clip: true

                                    Rectangle { anchors.fill: parent; color: "#09090D" }
                                    Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            orientation: Gradient.Vertical
                                            GradientStop { position: 0.0; color: "#1A040406" }
                                            GradientStop { position: 0.55; color: "#78040406" }
                                            GradientStop { position: 1.0; color: "#EE040406" }
                                        }
                                    }

                                    RowLayout {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: 18
                                        anchors.rightMargin: 18
                                        anchors.bottomMargin: 10
                                        spacing: 12

                                        Text {
                                            text: lp.themeMark
                                            color: lp.accentColor
                                            font.family: "Noto Sans CJK JP"
                                            font.pixelSize: 16
                                            font.weight: Font.Bold
                                        }

                                        Item { Layout.fillWidth: true }

                                        Row {
                                            spacing: 14

                                            Repeater {
                                                model: [
                                                    { id: "apps", label: "APPS" },
                                                    { id: "windows", label: "WIN" },
                                                    { id: "run", label: "RUN" }
                                                ]
                                                delegate: Item {
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool act: lp.effectiveMode === modelData.id
                                                    width: tTabTxt.implicitWidth
                                                    height: 24

                                                    Text {
                                                        id: tTabTxt
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        color: parent.act ? "#ffffff" : lp.fgMuted
                                                        font.family: lp.monoFont
                                                        font.pixelSize: 10
                                                        font.weight: parent.act ? Font.DemiBold : Font.Normal
                                                        font.letterSpacing: 1.2
                                                    }

                                                    Rectangle {
                                                        visible: parent.act
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        height: 2
                                                        color: lp.accentColor
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        anchors.margins: -4
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: { lp.setMode(modelData.id); terraInput.forceActiveFocus(); }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 1
                                        color: "#16FFFFFF"
                                    }
                                }

                                // Inline hairline search strip
                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 56

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        anchors.topMargin: 8
                                        anchors.bottomMargin: 4
                                        radius: 6
                                        color: "#070709"
                                        border.width: 1
                                        border.color: terraInput.activeFocus ? lp.accentColor : "#1AFFFFFF"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Text {
                                                text: "󰍉"
                                                color: lp.accentColor
                                                font.family: lp.iconFont
                                                font.pixelSize: 14
                                            }

                                            TextInput {
                                                id: terraInput
                                                Layout.fillWidth: true
                                                color: lp.fgPrimary
                                                selectionColor: lp.accentColor
                                                selectedTextColor: lp.fgOnAccent
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                                clip: true
                                                selectByMouse: true
                                                Component.onCompleted: text = lp.query
                                                Connections {
                                                    target: lp
                                                    function onQueryChanged() { if (terraInput.text !== lp.query) terraInput.text = lp.query; }
                                                }
                                                onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                                Keys.onPressed: function(ev) { lp.handleKey(ev, terraInput, 1); }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: terraInput.text === ""
                                                    text: lp.effectiveMode === "windows" ? "Jump to window..." : (lp.effectiveMode === "run" ? "Run command..." : "Search apps...")
                                                    color: lp.fgDim
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 14
                                                }
                                            }

                                            Text {
                                                visible: lp.calcResult !== ""
                                                text: "= " + lp.calcResult
                                                color: lp.accentColor
                                                font.family: lp.monoFont
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                            }
                                        }
                                    }
                                }

                                // Full-height precision vertical ledger
                                ListView {
                                    id: terraList
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    clip: true
                                    topMargin: 4
                                    bottomMargin: 6
                                    boundsBehavior: Flickable.StopAtBounds

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            if (lp.selectedIdx >= 0) terraList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                        }
                                    }
                                    SlimScrollBar { target: terraList }

                                    delegate: Rectangle {
                                        id: terraRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === lp.selectedIdx
                                        width: terraList.width
                                        height: 46
                                        color: isSel ? "#11FFFFFF" : (tMa.containsMouse ? "#08FFFFFF" : "transparent")

                                        Rectangle {
                                            visible: terraRow.isSel
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: 2
                                            color: lp.accentColor
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 16
                                            anchors.rightMargin: 16
                                            spacing: 11

                                            Item {
                                                Layout.preferredWidth: 24
                                                Layout.preferredHeight: 24
                                                IconImage {
                                                    anchors.centerIn: parent
                                                    visible: terraRow.modelData.iconUrl !== ""
                                                    source: terraRow.modelData.iconUrl
                                                    implicitSize: 22
                                                    mipmap: true
                                                }
                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: terraRow.modelData.iconUrl === ""
                                                    text: terraRow.modelData.glyph || terraRow.modelData.initial || "A"
                                                    color: terraRow.isSel ? lp.accentColor : lp.fgMuted
                                                    font.family: terraRow.modelData.glyph ? lp.iconFont : lp.uiFont
                                                    font.pixelSize: 13
                                                    font.weight: Font.DemiBold
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: terraRow.modelData.name || ""
                                                    color: terraRow.isSel ? "#ffffff" : lp.fgPrimary
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 13
                                                    font.weight: terraRow.isSel ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    visible: (terraRow.modelData.subtitle || "") !== ""
                                                    text: terraRow.modelData.subtitle || ""
                                                    color: lp.fgDim
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            Text {
                                                text: terraRow.modelData.kind === "window" && terraRow.modelData.wsName
                                                    ? ("WS " + terraRow.modelData.wsName)
                                                    : ((terraRow.index < 9 ? "0" : "") + (terraRow.index + 1))
                                                color: terraRow.isSel ? lp.accentColor : lp.fgDim
                                                font.family: lp.monoFont
                                                font.pixelSize: 10
                                                font.weight: terraRow.isSel ? Font.DemiBold : Font.Normal
                                            }
                                        }

                                        MouseArea {
                                            id: tMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: lp.selectedIdx = terraRow.index
                                            onClicked: function(ev) { lp.activateItem(terraRow.modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: "#14FFFFFF"
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    color: "#070709"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 16
                                        anchors.rightMargin: 16

                                        Text {
                                            text: String(lp.filteredItems.length) + " " + lp.effectiveMode.toUpperCase()
                                            color: lp.fgDim
                                            font.family: lp.monoFont
                                            font.pixelSize: 10
                                            font.letterSpacing: 0.8
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: "TAB mode · ⇧↵ term"
                                            color: lp.fgDim
                                            font.family: lp.monoFont
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 07. YOZAKURA — Pitch-Black 3-Column Architectural Grid
                // =========================================================
                Component {
                    id: yozakuraView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: yzCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 764)
                            height: Math.min(parent.height - 100, 476)
                            radius: 10
                            color: "#F4040406"
                            border.width: 1
                            border.color: "#1AFFFFFF"
                            clip: true
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) yzInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    yzGrid.positionViewAtBeginning();
                                    yzInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) yzInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Top razor search header + underline mode tabs
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 52
                                    color: "#08080B"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 18
                                        anchors.rightMargin: 18
                                        spacing: 12

                                        Text {
                                            text: lp.themeMark
                                            color: lp.accentColor
                                            font.family: "Noto Sans CJK JP"
                                            font.pixelSize: 15
                                            font.weight: Font.Bold
                                        }

                                        TextInput {
                                            id: yzInput
                                            Layout.fillWidth: true
                                            color: lp.fgPrimary
                                            selectionColor: lp.accentColor
                                            selectedTextColor: lp.fgOnAccent
                                            font.family: lp.uiFont
                                            font.pixelSize: 14
                                            clip: true
                                            selectByMouse: true
                                            Component.onCompleted: text = lp.query
                                            Connections {
                                                target: lp
                                                function onQueryChanged() { if (yzInput.text !== lp.query) yzInput.text = lp.query; }
                                            }
                                            onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                            Keys.onPressed: function(ev) { lp.handleKey(ev, yzInput, 3); }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: yzInput.text === ""
                                                text: lp.effectiveMode === "windows" ? "Jump to window..." : (lp.effectiveMode === "run" ? "Run command..." : "Search apps, @win, >run...")
                                                color: lp.fgDim
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                            }
                                        }

                                        Text {
                                            visible: lp.calcResult !== ""
                                            text: "= " + lp.calcResult
                                            color: lp.accentColor
                                            font.family: lp.monoFont
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                        }

                                        Row {
                                            spacing: 12

                                            Repeater {
                                                model: [
                                                    { id: "apps", label: "Apps" },
                                                    { id: "windows", label: "Win" },
                                                    { id: "run", label: "Run" }
                                                ]
                                                delegate: Item {
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool act: lp.effectiveMode === modelData.id
                                                    width: yTabTxt.implicitWidth
                                                    height: 52

                                                    Text {
                                                        id: yTabTxt
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        color: parent.act ? lp.fgPrimary : lp.fgDim
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 12
                                                        font.weight: parent.act ? Font.DemiBold : Font.Normal
                                                    }

                                                    Rectangle {
                                                        visible: parent.act
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.bottom: parent.bottom
                                                        height: 2
                                                        color: lp.accentColor
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: -4
                                                        anchors.rightMargin: -4
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: { lp.setMode(modelData.id); yzInput.forceActiveFocus(); }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 1
                                        color: "#16FFFFFF"
                                    }
                                }

                                // 3-Column Precision Architectural Grid (zero orbs, zero squircle icon boxes)
                                GridView {
                                    id: yzGrid
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.margins: 10
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    cellWidth: Math.max(180, Math.floor((width - 10) / 3))
                                    cellHeight: 66

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            if (lp.selectedIdx >= 0) yzGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                        }
                                    }
                                    SlimScrollBar { target: yzGrid }

                                    delegate: Item {
                                        id: yzCell
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === lp.selectedIdx
                                        width: yzGrid.cellWidth
                                        height: yzGrid.cellHeight

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            radius: 6
                                            color: yzCell.isSel ? "#11FFFFFF" : (yMa.containsMouse ? "#08FFFFFF" : "transparent")
                                            border.width: yzCell.isSel ? 1 : 0
                                            border.color: lp.accentColor
                                            clip: true

                                            Rectangle {
                                                visible: yzCell.isSel
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: 2
                                                color: lp.accentColor
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 12
                                                spacing: 10

                                                Item {
                                                    Layout.preferredWidth: 28
                                                    Layout.preferredHeight: 28

                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: yzCell.modelData.iconUrl !== ""
                                                        source: yzCell.modelData.iconUrl
                                                        implicitSize: 26
                                                        mipmap: true
                                                    }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: yzCell.modelData.iconUrl === ""
                                                        text: yzCell.modelData.glyph || yzCell.modelData.initial || "A"
                                                        color: yzCell.isSel ? lp.accentColor : lp.fgMuted
                                                        font.family: yzCell.modelData.glyph ? lp.iconFont : lp.uiFont
                                                        font.pixelSize: 15
                                                        font.weight: Font.DemiBold
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: yzCell.modelData.name || ""
                                                        color: yzCell.isSel ? "#ffffff" : lp.fgPrimary
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: yzCell.isSel ? Font.DemiBold : Font.Normal
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: (yzCell.modelData.subtitle || "") !== ""
                                                        text: yzCell.modelData.kind === "window" && yzCell.modelData.wsName
                                                            ? ("WS " + yzCell.modelData.wsName + " · " + (yzCell.modelData.appClass || ""))
                                                            : (yzCell.modelData.subtitle || "")
                                                        color: lp.fgDim
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 11
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: yMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: lp.selectedIdx = yzCell.index
                                                onClicked: function(ev) { lp.activateItem(yzCell.modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 1
                                    color: "#14FFFFFF"
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    color: "#070709"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 16
                                        anchors.rightMargin: 16
                                        spacing: 12

                                        Text {
                                            Layout.fillWidth: true
                                            text: lp.selectedItem ? (lp.selectedItem.subtitle || lp.selectedItem.name || "") : "No matches"
                                            color: lp.fgMuted
                                            font.family: lp.uiFont
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: String(lp.filteredItems.length) + " " + lp.effectiveMode.toUpperCase() + "  ·  ⇧↵ term"
                                            color: lp.fgDim
                                            font.family: lp.monoFont
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =========================================================
                // 08. SAFFRON — Top-Docked Obsidian Command Crown & 2-Col Grid
                // =========================================================
                Component {
                    id: saffronView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: saffronCard
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: 56
                            width: Math.min(parent.width - 80, 720)
                            height: Math.min(parent.height - 112, 468)
                            radius: 20
                            color: lp.bgTint(0.961)
                            border.width: 1
                            border.color: lp.fgTint(0.102)
                            clip: true
                            scale: lp.open ? 1.0 : 0.985
                            opacity: lp.open ? 1.0 : 0.0

                            Component.onCompleted: {
                                if (lp.open) saffronInput.forceActiveFocus();
                            }
                            Connections {
                                target: lp
                                function onOpened() {
                                    saffronGrid.positionViewAtBeginning();
                                    saffronInput.forceActiveFocus();
                                    Qt.callLater(function() { if (lp.open) saffronInput.forceActiveFocus(); });
                                }
                            }
                            Behavior on scale { enabled: lp.open; NumberAnimation { duration: 75; easing.type: Easing.OutCubic } }
                            Behavior on opacity { enabled: lp.open; NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }

                            // Signature saffron crown top gradient edge
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 36
                                anchors.rightMargin: 36
                                height: 2
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: lp.aTint(0.0) }
                                    GradientStop { position: 0.30; color: lp.aTint(0.8) }
                                    GradientStop { position: 0.50; color: lp.accentHi }
                                    GradientStop { position: 0.70; color: lp.aTint(0.8) }
                                    GradientStop { position: 1.0; color: lp.aTint(0.0) }
                                }
                            }

                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                // Top Command Row: Search Bar + Segmented Mode Switcher
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 44
                                        radius: 12
                                        color: lp.tonalBg
                                        border.width: 1
                                        border.color: saffronInput.activeFocus ? lp.accentColor : lp.fgTint(0.11)
                                        Behavior on border.color { ColorAnimation { duration: 130 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 26
                                                Layout.preferredHeight: 26
                                                radius: 8
                                                color: lp.aTint(0.18)
                                                border.width: 1
                                                border.color: lp.aTint(0.56)

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: lp.themeMark
                                                    color: lp.accentColor
                                                    font.family: "Noto Sans CJK JP"
                                                    font.pixelSize: 13
                                                    font.bold: true
                                                }
                                            }

                                            TextInput {
                                                id: saffronInput
                                                Layout.fillWidth: true
                                                color: lp.fgPrimary
                                                selectionColor: lp.accentColor
                                                selectedTextColor: lp.fgOnAccent
                                                font.family: lp.uiFont
                                                font.pixelSize: 14
                                                clip: true
                                                selectByMouse: true
                                                Component.onCompleted: text = lp.query
                                                Connections {
                                                    target: lp
                                                    function onQueryChanged() { if (saffronInput.text !== lp.query) saffronInput.text = lp.query; }
                                                }
                                                onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                                Keys.onPressed: function(ev) { lp.handleKey(ev, saffronInput, 2); }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: saffronInput.text === ""
                                                    text: lp.effectiveMode === "windows" ? "Jump to window..." : (lp.effectiveMode === "run" ? "Run command..." : "Search applications...")
                                                    color: lp.fgDim
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 14
                                                }
                                            }

                                            Rectangle {
                                                visible: lp.calcResult !== ""
                                                Layout.preferredWidth: sCalcTxt.implicitWidth + 16
                                                Layout.preferredHeight: 26
                                                radius: 8
                                                color: lp.aTint(0.141)
                                                border.width: 1
                                                border.color: lp.aTint(0.282)

                                                Text {
                                                    id: sCalcTxt
                                                    anchors.centerIn: parent
                                                    text: "= " + lp.calcResult
                                                    color: lp.accentHi
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 12
                                                    font.weight: Font.DemiBold
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: lp.copyCalc()
                                                }
                                            }
                                        }
                                    }

                                    // Segmented Mode Tray with Spring-Sliding Saffron Pill (240ms OutExpo)
                                    Rectangle {
                                        id: sModeTray
                                        readonly property var modeList: [
                                            { id: "apps", label: "Apps" },
                                            { id: "windows", label: "Wins" },
                                            { id: "run", label: "Run" }
                                        ]
                                        readonly property int activeIdx: lp.effectiveMode === "windows" ? 1 : (lp.effectiveMode === "run" ? 2 : 0)
                                        readonly property int segW: 58

                                        Layout.preferredWidth: segW * 3 + 6
                                        Layout.preferredHeight: 44
                                        radius: 12
                                        color: lp.tonalBg
                                        border.width: 1
                                        border.color: lp.fgTint(0.086)

                                        Rectangle {
                                            x: 3 + sModeTray.activeIdx * sModeTray.segW
                                            y: 3
                                            width: sModeTray.segW
                                            height: parent.height - 6
                                            radius: 9
                                            color: lp.aTint(0.20)
                                            border.width: 1
                                            border.color: lp.aTint(0.58)
                                            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                                        }

                                        Row {
                                            anchors.fill: parent
                                            anchors.margins: 3

                                            Repeater {
                                                model: sModeTray.modeList

                                                delegate: Item {
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool isCur: index === sModeTray.activeIdx
                                                    width: sModeTray.segW
                                                    height: sModeTray.height - 6

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        color: isCur ? lp.fgPrimary : lp.fgMuted
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 12
                                                        font.weight: isCur ? Font.DemiBold : Font.Medium
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            lp.setMode(modelData.id);
                                                            saffronInput.forceActiveFocus();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 2-Column Tactile App Grid
                                GridView {
                                    id: saffronGrid
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    cellWidth: Math.floor((width - 10) / 2)
                                    cellHeight: 56
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            if (lp.selectedIdx >= 0) saffronGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                        }
                                    }
                                    SlimScrollBar { target: saffronGrid }

                                    delegate: Item {
                                        id: sGridCell
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === lp.selectedIdx
                                        width: saffronGrid.cellWidth
                                        height: saffronGrid.cellHeight

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            radius: 12
                                            color: sGridCell.isSel ? lp.aTint(0.125) : (sCellMa.containsMouse ? lp.tonalBg : "transparent")
                                            border.width: sGridCell.isSel ? 1 : 0
                                            border.color: lp.aTint(0.322)
                                            Behavior on color { ColorAnimation { duration: 110 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 12
                                                spacing: 11

                                                Rectangle {
                                                    Layout.preferredWidth: 34
                                                    Layout.preferredHeight: 34
                                                    radius: 9
                                                    color: sGridCell.isSel ? lp.aTint(0.157) : lp.tonalBg
                                                    border.width: 1
                                                    border.color: sGridCell.isSel ? lp.aTint(0.267) : lp.fgTint(0.071)

                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: sGridCell.modelData.iconUrl !== ""
                                                        source: sGridCell.modelData.iconUrl
                                                        implicitSize: 22
                                                        mipmap: true
                                                    }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: sGridCell.modelData.iconUrl === ""
                                                        text: sGridCell.modelData.glyph || sGridCell.modelData.initial || "A"
                                                        color: sGridCell.isSel ? lp.accentHi : lp.fgMuted
                                                        font.family: sGridCell.modelData.glyph ? lp.iconFont : lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: Font.DemiBold
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: sGridCell.modelData.name || ""
                                                        color: sGridCell.isSel ? lp.fgPrimary : lp.fgMuted
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: sGridCell.isSel ? Font.DemiBold : Font.Normal
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: (sGridCell.modelData.subtitle || "") !== ""
                                                        text: sGridCell.modelData.subtitle || ""
                                                        color: sGridCell.isSel ? lp.fgMuted : lp.fgDim
                                                        font.family: lp.uiFont
                                                        font.pixelSize: 11
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Text {
                                                    visible: sGridCell.isSel
                                                    text: "↵"
                                                    color: lp.accentColor
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: sCellMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: lp.selectedIdx = sGridCell.index
                                                onClicked: function(ev) { lp.activateItem(sGridCell.modelData, !!(ev.modifiers & Qt.ShiftModifier)); }
                                            }
                                        }
                                    }
                                }

                                // Quiet Tonal Footer: Active Item Detail + Count
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: 9
                                    color: lp.tonalBg
                                    border.width: 1
                                    border.color: lp.fgTint(0.071)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 10

                                        Rectangle {
                                            Layout.preferredWidth: 6
                                            Layout.preferredHeight: 6
                                            radius: 3
                                            color: lp.accentColor
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: lp.selectedItem ? ((lp.selectedItem.subtitle || lp.selectedItem.name || "")) : "No matching results"
                                            color: lp.fgMuted
                                            font.family: lp.uiFont
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: lp.filteredItems.length + (lp.filteredItems.length === 1 ? " item" : " items")
                                            color: lp.fgDim
                                            font.family: lp.monoFont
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
}
