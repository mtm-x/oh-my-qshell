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
    property var tokens: null
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#1AFFFFFF"
    property int panelRadius: 10
    property string launcherStyle: "auto"

    property color accentHi: "#ece7df"
    property color surfaceBg: "#07070a"
    property color tonalBg: "#121216"
    property color fgPrimary: "#f2efe9"
    property color fgMuted: "#86827b"
    property color fgDim: "#5e5a54"
    property string themeMark: ""

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color oledSurface: tokens ? tokens.surfaceModal : "#E0050507"
    readonly property color innerSurface: tokens ? tokens.surfaceElevated : "#F00A0A0E"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    // 4 layouts: spotlight | split | grid | shelf
    readonly property string resolvedLayout: {
        var s = (lp.launcherStyle === "auto" || lp.launcherStyle === "") ? lp.themeId : lp.launcherStyle;
        if (s === "shelf") return "shelf";
        if (s === "grid" || s === "kintsugi" || s === "yozakura" || s === "saffron") return "grid";
        if (s === "split" || s === "sumi-ink" || s === "matcha" || s === "terracotta") return "split";
        return "spotlight";
    }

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

    // Safe zero-eval recursive-descent arithmetic parser (+ - * / % ^ parentheses)
    function evalMath(expr) {
        var pos = 0;
        var s = expr.replace(/\s+/g, "");
        if (s.length === 0) return NaN;

        function parseExpr() {
            var left = parseTerm();
            while (pos < s.length && (s[pos] === "+" || s[pos] === "-")) {
                var op = s[pos++];
                var right = parseTerm();
                left = (op === "+") ? (left + right) : (left - right);
            }
            return left;
        }
        function parseTerm() {
            var left = parsePow();
            while (pos < s.length && (s[pos] === "*" || s[pos] === "/" || s[pos] === "%")) {
                var op = s[pos++];
                var right = parsePow();
                if (op === "*") left *= right;
                else if (op === "/") left = (right === 0) ? NaN : (left / right);
                else left = (right === 0) ? NaN : (left % right);
            }
            return left;
        }
        function parsePow() {
            var base = parseUnary();
            if (pos < s.length && s[pos] === "^") {
                pos++;
                return Math.pow(base, parsePow());
            }
            return base;
        }
        function parseUnary() {
            if (pos < s.length && s[pos] === "+") { pos++; return parseUnary(); }
            if (pos < s.length && s[pos] === "-") { pos++; return -parseUnary(); }
            return parsePrimary();
        }
        function parsePrimary() {
            if (pos < s.length && s[pos] === "(") {
                pos++;
                var v = parseExpr();
                if (pos >= s.length || s[pos] !== ")") return NaN;
                pos++;
                return v;
            }
            var start = pos;
            var hasDot = false;
            while (pos < s.length) {
                var ch = s[pos];
                if (ch >= "0" && ch <= "9") pos++;
                else if (ch === "." && !hasDot) { hasDot = true; pos++; }
                else break;
            }
            if (pos === start) return NaN;
            return parseFloat(s.slice(start, pos));
        }
        var res = parseExpr();
        return (pos === s.length) ? res : NaN;
    }

    readonly property string calcResult: {
        var raw = lp.query.trim();
        if (raw === "") return "";
        var explicit = raw.startsWith("=");
        var expr = explicit ? raw.substring(1).trim() : raw;
        if (expr === "") return "";
        if (!explicit && !/[+\-*/%^]/.test(expr)) return "";
        if (!/^[0-9+\-*/().%\s^]+$/.test(expr) || !/[0-9]/.test(expr)) return "";
        var val = lp.evalMath(expr);
        if (typeof val !== "number" || !isFinite(val)) return "";
        if (Math.abs(val - Math.round(val)) < 1e-10) return String(Math.round(val));
        return String(Number(val.toFixed(6)));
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
                if (found > 0 && " -_./".indexOf(h.charAt(found - 1)) !== -1) bonus += 14;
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
            if (a.focusHistoryID !== b.focusHistoryID) return a.focusHistoryID - b.focusHistoryID;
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
        if (nextMode === "windows") lp.rebuildWindows();
        if (lp.wallSource === "") lp.syncWall();

        lp._warmed = true;
        lp.open = true;
        lp.opened();
    }

    function close() { lp.open = false; }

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
        } else if (cols > 1 && (((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_L) || (ev.key === Qt.Key_Right && input.cursorPosition === input.text.length))) {
            if (n > 0) { lp.selectedIdx = (lp.selectedIdx + 1) % n; lp.keyboardMoved(); }
            ev.accepted = true;
        } else if (cols > 1 && (((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_H) || (ev.key === Qt.Key_Left && input.cursorPosition === 0))) {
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
        stdout: SplitParser { onRead: function(line) { lp._wallBuf = line.trim(); } }
        onExited: {
            if (!lp._wallBuf) return;
            var parts = lp._wallBuf.split("|");
            var path = parts[0] || "";
            var stamp = parts.slice(1).join("|") || path;
            if (!path) return;
            // Banner path never changes, so the version makes Qt drop its cached copy
            var url = lp.toFileUrl(path) + "?v=" + Qt.md5(stamp);
            if (stamp !== lp._wallStamp || url !== lp.wallSource) {
                lp._wallStamp = stamp;
                lp.wallSource = url;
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

    // Pre-warmed PanelWindow (<10ms open)
    LazyLoader {
        id: winLoader
        active: lp._warmed || lp.open

        PanelWindow {
            id: launchWin
            visible: lp.open

            WlrLayershell.namespace: "quickshell-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: lp.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Rectangle {
                id: scrim
                anchors.fill: parent
                color: "#9E040406"
                opacity: lp.open ? 1.0 : 0.0
                Behavior on opacity { enabled: lp.open; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: lp.close()
                }

                // Shared clean search header + quiet mode switcher
                Component {
                    id: headerBlock
                    ColumnLayout {
                        id: hdr
                        property int navCols: 1
                        property alias searchInput: inp
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            spacing: 12

                            Text {
                                text: lp.effectiveMode === "windows" ? "󰖯" : (lp.effectiveMode === "run" ? "󰆍" : "󰍉")
                                color: lp.accentColor
                                font.family: lp.monoFont
                                font.pixelSize: 17
                            }

                            TextInput {
                                id: inp
                                Layout.fillWidth: true
                                color: lp.fgPrimary
                                selectionColor: lp.accentColor
                                selectedTextColor: lp.fgOnAccent
                                font.family: lp.uiFont
                                font.pixelSize: 17
                                clip: true
                                selectByMouse: true
                                text: lp.query
                                onTextChanged: {
                                    if (lp.query !== text) {
                                        lp.query = text;
                                        lp.selectedIdx = 0;
                                    }
                                }
                                Keys.onPressed: function(ev) { lp.handleKey(ev, inp, hdr.navCols); }

                                Connections {
                                    target: lp
                                    function onOpened() {
                                        inp.text = "";
                                        inp.forceActiveFocus();
                                    }
                                    function onQueryChanged() {
                                        if (inp.text !== lp.query) inp.text = lp.query;
                                    }
                                }

                                Component.onCompleted: if (lp.open) inp.forceActiveFocus()

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: inp.text === ""
                                    text: lp.effectiveMode === "windows"
                                        ? "Switch window"
                                        : (lp.effectiveMode === "run" ? "Run command" : "Search")
                                    color: lp.fgDim
                                    font.family: lp.uiFont
                                    font.pixelSize: 17
                                }
                            }

                            // Clean inline math result (borderless, clickable to copy)
                            Text {
                                visible: lp.calcResult !== ""
                                text: "= " + lp.calcResult
                                color: lp.accentColor
                                font.family: lp.monoFont
                                font.pixelSize: 14
                                font.bold: true

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: lp.copyCalc()
                                }
                            }

                            // Quiet mode tabs right-aligned in header (no separate noisy strip)
                            Row {
                                visible: lp.calcResult === ""
                                spacing: 2

                                Repeater {
                                    model: [
                                        { id: "apps", label: "Apps" },
                                        { id: "windows", label: "Windows" },
                                        { id: "run", label: "Run" }
                                    ]
                                    delegate: Rectangle {
                                        id: mTab
                                        required property var modelData
                                        readonly property bool active: lp.effectiveMode === modelData.id
                                        width: mTxt.implicitWidth + 16
                                        height: 26
                                        radius: lp.innerRadius
                                        color: "transparent"

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: mTxt.implicitWidth
                                            height: 2
                                            radius: 1
                                            color: lp.accentColor
                                            visible: mTab.active
                                        }

                                        Text {
                                            id: mTxt
                                            anchors.centerIn: parent
                                            text: mTab.modelData.label
                                            color: mTab.active ? lp.fgPrimary : (mMa.containsMouse ? "#c6c1b8" : lp.fgMuted)
                                            font.family: lp.uiFont
                                            font.pixelSize: 12
                                            font.weight: mTab.active ? Font.DemiBold : Font.Normal
                                        }

                                        MouseArea {
                                            id: mMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                lp.setMode(mTab.modelData.id);
                                                inp.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: "#12FFFFFF"
                        }
                    }
                }

                // Shared effortless list row (tonal selection, zero chalk borders)
                Component {
                    id: listRowDelegate
                    Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === lp.selectedIdx

                        width: ListView.view
                            ? (ListView.view.width - (ListView.view.contentHeight > ListView.view.height + 1 ? 12 : 0))
                            : 400
                        height: 48
                        radius: lp.innerRadius
                        color: sel ? "#16FFFFFF" : (rowMa.containsMouse ? "#0AFFFFFF" : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            Item {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26

                                IconImage {
                                    anchors.centerIn: parent
                                    visible: (rowItem.modelData.iconUrl || "") !== ""
                                    source: rowItem.modelData.iconUrl || ""
                                    implicitSize: 24
                                    mipmap: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: (rowItem.modelData.iconUrl || "") === ""
                                    text: rowItem.modelData.glyph || rowItem.modelData.initial || "·"
                                    color: rowItem.sel ? lp.accentColor : lp.fgMuted
                                    font.family: lp.monoFont
                                    font.pixelSize: 14
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.modelData.name || ""
                                    color: rowItem.sel ? lp.fgPrimary : "#d8d4cc"
                                    font.family: lp.uiFont
                                    font.pixelSize: 14
                                    font.weight: rowItem.sel ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: (rowItem.modelData.subtitle || "") !== ""
                                    text: rowItem.modelData.subtitle || ""
                                    color: lp.fgMuted
                                    font.family: lp.uiFont
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                visible: rowItem.modelData.kind === "window"
                                text: rowItem.modelData.wsName || ""
                                color: rowItem.sel ? lp.accentColor : lp.fgDim
                                font.family: lp.monoFont
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Text {
                                visible: rowItem.sel && rowItem.modelData.kind !== "window"
                                text: "↵"
                                color: "#58FFFFFF"
                                font.family: lp.monoFont
                                font.pixelSize: 12
                            }
                        }

                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: lp.activateItem(rowItem.modelData, false)
                        }
                    }
                }

                // Only the active launcher layout is instantiated
                Loader {
                    id: viewLoader
                    anchors.fill: parent
                    sourceComponent: {
                        if (lp.resolvedLayout === "split") return splitView;
                        if (lp.resolvedLayout === "grid") return gridView;
                        if (lp.resolvedLayout === "shelf") return shelfView;
                        return spotlightView;
                    }
                }

                // ── 1. SPOTLIGHT (Fast Single-Column Command Bar) ──
                Component {
                    id: spotlightView
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            anchors.centerIn: parent
                            width: 560
                            height: 480
                            radius: lp.cardRadius
                            color: lp.oledSurface
                            border.width: 1
                            border.color: lp.hairline

                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Loader {
                                    Layout.fillWidth: true
                                    sourceComponent: headerBlock
                                    onLoaded: item.navCols = 1
                                }

                                ListView {
                                    id: spotList
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    spacing: 2
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    delegate: listRowDelegate

                                    SlimScrollBar { target: spotList }

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            spotList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 2. SPLIT (Editorial List + Clean Wallpaper Preview Pane) ──
                Component {
                    id: splitView
                    Item {
                        anchors.fill: parent

                        ClippingRectangle {
                            anchors.centerIn: parent
                            width: 780
                            height: 492
                            radius: lp.cardRadius
                            color: lp.oledSurface
                            border.width: 1
                            border.color: lp.hairline

                            MouseArea { anchors.fill: parent }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Left: Search + flat app list
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.margins: 16
                                    spacing: 10

                                    Loader {
                                        Layout.fillWidth: true
                                        sourceComponent: headerBlock
                                        onLoaded: item.navCols = 1
                                    }

                                    ListView {
                                        id: splitList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        spacing: 2
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds
                                        delegate: listRowDelegate

                                        SlimScrollBar { target: splitList }

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                splitList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                            }
                                        }
                                    }
                                }

                                // Right: wallpaper at full colour
                                Rectangle {
                                    Layout.preferredWidth: 276
                                    Layout.fillHeight: true
                                    color: lp.innerSurface

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: 1
                                        color: "#14FFFFFF"
                                        z: 5
                                    }

                                    Image {
                                        anchors.fill: parent
                                        source: lp.wallSource
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        smooth: true
                                        sourceSize: Qt.size(640, 480)
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 3. GRID (4-Column Visual App Deck) ──
                Component {
                    id: gridView
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            anchors.centerIn: parent
                            width: 720
                            height: 500
                            radius: lp.cardRadius
                            color: lp.oledSurface
                            border.width: 1
                            border.color: lp.hairline

                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                Loader {
                                    Layout.fillWidth: true
                                    sourceComponent: headerBlock
                                    onLoaded: item.navCols = 4
                                }

                                GridView {
                                    id: appGrid
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    cellWidth: Math.floor((width - (contentHeight > height + 1 ? 12 : 0)) / 4)
                                    cellHeight: 96
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    SlimScrollBar { target: appGrid }

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            appGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                        }
                                    }

                                    delegate: Item {
                                        id: gCell
                                        required property var modelData
                                        required property int index
                                        readonly property bool sel: index === lp.selectedIdx
                                        width: appGrid.cellWidth
                                        height: appGrid.cellHeight

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            radius: lp.innerRadius
                                            color: gCell.sel ? "#18FFFFFF" : (gMa.containsMouse ? "#0CFFFFFF" : "transparent")

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 7

                                                Item {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    Layout.preferredWidth: 42
                                                    Layout.preferredHeight: 42

                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: (gCell.modelData.iconUrl || "") !== ""
                                                        source: gCell.modelData.iconUrl || ""
                                                        implicitSize: 40
                                                        mipmap: true
                                                    }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: (gCell.modelData.iconUrl || "") === ""
                                                        text: gCell.modelData.glyph || gCell.modelData.initial || "·"
                                                        color: gCell.sel ? lp.accentColor : lp.fgMuted
                                                        font.family: lp.monoFont
                                                        font.pixelSize: 24
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: gCell.modelData.name || ""
                                                    color: gCell.sel ? lp.fgPrimary : "#c6c1b8"
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 12
                                                    font.weight: gCell.sel ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: gMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: lp.activateItem(gCell.modelData, false)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 4. SHELF (One Row of Icons Along the Bottom) ──
                Component {
                    id: shelfView
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 48
                            width: 960
                            height: 220
                            radius: lp.cardRadius
                            color: lp.oledSurface
                            border.width: 1
                            border.color: lp.hairline

                            MouseArea { anchors.fill: parent }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                Loader {
                                    Layout.fillWidth: true
                                    sourceComponent: headerBlock
                                    onLoaded: item.navCols = 8
                                }

                                ListView {
                                    id: shelf
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    orientation: ListView.Horizontal
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            shelf.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                        }
                                    }

                                    WheelHandler {
                                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                        onWheel: function(ev) {
                                            var d = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.angleDelta.x;
                                            var end = Math.max(0, shelf.contentWidth - shelf.width);
                                            shelf.contentX = Math.max(0, Math.min(end, shelf.contentX - d));
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: shelf.count === 0 && lp.query !== "" && lp.calcResult === ""
                                        text: "No results"
                                        color: lp.fgMuted
                                        font.family: lp.uiFont
                                        font.pixelSize: 14
                                    }

                                    delegate: Item {
                                        id: sCell
                                        required property var modelData
                                        required property int index
                                        readonly property bool sel: index === lp.selectedIdx
                                        width: shelf.width / 8
                                        height: shelf.height

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.leftMargin: 3
                                            anchors.rightMargin: 3
                                            radius: lp.innerRadius
                                            color: sCell.sel ? "#18FFFFFF" : (sMa.containsMouse ? "#0CFFFFFF" : "transparent")

                                            IconImage {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: 14
                                                visible: (sCell.modelData.iconUrl || "") !== ""
                                                source: sCell.modelData.iconUrl || ""
                                                implicitSize: 52
                                                mipmap: true
                                            }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: 14
                                                height: 52
                                                verticalAlignment: Text.AlignVCenter
                                                visible: (sCell.modelData.iconUrl || "") === ""
                                                text: sCell.modelData.glyph || sCell.modelData.initial || "·"
                                                color: sCell.sel ? lp.accentColor : lp.fgMuted
                                                font.family: lp.monoFont
                                                font.pixelSize: 24
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.margins: 6
                                                y: 76
                                                horizontalAlignment: Text.AlignHCenter
                                                text: sCell.modelData.name || ""
                                                color: sCell.sel ? lp.fgPrimary : "#c6c1b8"
                                                font.family: lp.uiFont
                                                font.pixelSize: 12
                                                font.weight: sCell.sel ? Font.DemiBold : Font.Normal
                                                wrapMode: Text.Wrap
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
                                            }

                                            MouseArea {
                                                id: sMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: lp.activateItem(sCell.modelData, false)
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
