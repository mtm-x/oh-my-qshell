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

    property var allApps: []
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
            var wOut = [];
            for (var wi = 0; wi < lp.allWindows.length; wi++) {
                var w = lp.allWindows[wi];
                if (q === "") {
                    wOut.push(w);
                } else {
                    var ws = lp.scoreText(w.title, q) + lp.scoreText(w.appClass, q) * 0.8;
                    if (ws > 0) wOut.push(Object.assign({ _s: ws }, w));
                }
            }
            if (q !== "") wOut.sort(function(a, b) { return b._s - a._s; });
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

        var out = [];
        for (var i = 0; i < lp.allApps.length; i++) {
            var a = lp.allApps[i];
            var freq = lp.freqMap[a.id] || 0;
            if (q === "") {
                out.push({
                    kind: "app",
                    id: a.id,
                    name: a.name,
                    subtitle: a.subtitle,
                    iconUrl: a.iconUrl,
                    initial: a.initial,
                    runInTerminal: a.runInTerminal,
                    entry: a.entry,
                    _s: freq * 100
                });
            } else {
                var sName = lp.scoreText(a.name, q);
                var sSub = lp.scoreText(a.subtitle, q) * 0.45;
                var sId = lp.scoreText(a.searchBlob, q) * 0.35;
                var best = Math.max(sName, sSub, sId);
                if (best > 0) {
                    out.push({
                        kind: "app",
                        id: a.id,
                        name: a.name,
                        subtitle: a.subtitle,
                        iconUrl: a.iconUrl,
                        initial: a.initial,
                        runInTerminal: a.runInTerminal,
                        entry: a.entry,
                        _s: best + Math.min(240, freq * 18)
                    });
                }
            }
        }

        out.sort(function(a, b) {
            if (b._s !== a._s) return b._s - a._s;
            return a.name.localeCompare(b.name);
        });
        return out;
    }

    function scoreText(haystack, needle) {
        if (!haystack || !needle) return 0;
        var h = haystack.toLowerCase();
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
        var candidates = [iconName, appId, appName];
        for (var i = 0; i < candidates.length; i++) {
            var c = candidates[i];
            if (!c || c === "") continue;
            if (c.startsWith("/")) return lp.toFileUrl(c);
            if (c.startsWith("file://")) return c;
            var p = Quickshell.iconPath(c, true);
            if (p && p !== "") return p;
            var low = c.toLowerCase();
            if (low !== c) {
                var p2 = Quickshell.iconPath(low, true);
                if (p2 && p2 !== "") return p2;
            }
        }
        return "";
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
                subtitle: sub,
                iconUrl: lp.resolveAppIcon(e.icon, e.id, e.name),
                initial: e.name.trim().charAt(0).toUpperCase() || "A",
                runInTerminal: !!e.runInTerminal,
                searchBlob: (id + " " + kw + " " + cats).toLowerCase(),
                entry: e
            });
        }
        lp.allApps = list;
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
            var iconClass = /^(kitty-ws-.+|kitty-session.*|floating-kitty|cliamp-scratchpad|bluetui-window|nmtui-window|tty-clock-window)$/i.test(appClass) ? "kitty" : appClass;
            var entry = iconClass ? DesktopEntries.heuristicLookup(iconClass) : null;
            var iconUrl = "";
            if (entry && entry.icon) iconUrl = Quickshell.iconPath(entry.icon, true);
            if (!iconUrl && iconClass) iconUrl = Quickshell.iconPath(iconClass.toLowerCase(), true);
            var title = t.title || appClass || "Window";
            list.push({
                kind: "window",
                id: t.address,
                address: t.address,
                name: title,
                subtitle: (appClass || "Window") + " · WS " + (t.workspace.name || t.workspace.id),
                appClass: appClass,
                wsName: (t.workspace.id < 10 ? "0" : "") + (t.workspace.name || String(t.workspace.id)),
                iconUrl: iconUrl,
                initial: (appClass || title).trim().charAt(0).toUpperCase() || "W",
                focusHistoryID: (ipc.focusHistoryID !== undefined) ? ipc.focusHistoryID : 999
            });
        }
        list.sort(function(a, b) {
            if (a.focusHistoryID !== b.focusHistoryID)
                return a.focusHistoryID - b.focusHistoryID;
            return a.wsName.localeCompare(b.wsName);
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
        lp.mode = (initialMode && initialMode !== "") ? initialMode : "apps";
        lp.query = "";
        lp.selectedIdx = 0;
        lp.rebuildApps();
        lp.rebuildWindows();
        lp.syncWall();
        lp.open = true;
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
            execProc.command = ["hyprctl", "dispatch", "focuswindow", "address:" + addr];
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
            } catch (e) {}
        }
    }

    Process { id: freqWriteProc; running: false }
    Process { id: execProc; running: false }

    // =====================================================================
    // 7 DEAD-CENTER THEME LAUNCHERS (LazyLoaded = 0 KB idle RAM)
    // =====================================================================
    LazyLoader {
        active: lp.open

        PanelWindow {
            id: launchWin

            property bool _focusReleased: false
            WlrLayershell.namespace: "quickshell-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: launchWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: launchWin._focusReleased = true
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
                opacity: 0

                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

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
                        Behavior on opacity { NumberAnimation { duration: 150 } }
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
                // 01. SUMI-INK — Centered Left-Poster Editorial Split
                // =========================================================
                Component {
                    id: sumiView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: sumiCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 810)
                            height: Math.min(parent.height - 100, 480)
                            radius: 5
                            color: lp.bgTint(0.957)
                            border.width: 1
                            border.color: "#22FFFFFF"
                            clip: true
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                sumiInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

                            MouseArea { anchors.fill: parent }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Left vertical live-wallpaper artwork column
                                Item {
                                    Layout.preferredWidth: 296
                                    Layout.fillHeight: true
                                    clip: true

                                    Rectangle { anchors.fill: parent; color: lp.tonalBg }
                                    Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            orientation: Gradient.Vertical
                                            GradientStop { position: 0.0; color: lp.bgTint(0.094) }
                                            GradientStop { position: 0.65; color: lp.bgTint(0.282) }
                                            GradientStop { position: 1.0; color: lp.bgTint(0.902) }
                                        }
                                    }

                                    // Clean mode tabs along bottom of poster
                                    Row {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 18
                                        spacing: 16

                                        Repeater {
                                            model: [
                                                { id: "apps", label: "APPS" },
                                                { id: "windows", label: "WIN" },
                                                { id: "run", label: "RUN" }
                                            ]
                                            delegate: Text {
                                                readonly property bool act: lp.effectiveMode === modelData.id
                                                text: modelData.label
                                                color: act ? "#ffffff" : lp.fgMuted
                                                font.family: lp.monoFont
                                                font.pixelSize: 10
                                                font.weight: act ? Font.DemiBold : Font.Normal
                                                font.letterSpacing: 1.4

                                                Rectangle {
                                                    visible: parent.act
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.bottom: parent.bottom
                                                    anchors.bottomMargin: -4
                                                    height: 2
                                                    color: lp.accentColor
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    anchors.margins: -5
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: { lp.setMode(modelData.id); sumiInput.forceActiveFocus(); }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                                        width: 1; color: "#1EFFFFFF"
                                    }
                                }

                                // Right pane: razor search + numbered list
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 54
                                        color: lp.tonalBg

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 20
                                            anchors.rightMargin: 20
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
                                                selectedTextColor: "#ffffff"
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

                                        Rectangle {
                                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                            height: 2; color: lp.accentColor
                                        }
                                    }

                                    ListView {
                                        id: sumiList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        clip: true
                                        topMargin: 8
                                        bottomMargin: 8
                                        boundsBehavior: Flickable.StopAtBounds

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                if (lp.selectedIdx >= 0) sumiList.positionViewAtIndex(lp.selectedIdx, ListView.Contain);
                                            }
                                        }
                                        SlimScrollBar { target: sumiList }

                                        delegate: Rectangle {
                                            readonly property bool isSel: index === lp.selectedIdx
                                            width: sumiList.width
                                            height: 44
                                            color: isSel ? lp.aTint(0.102) : (sMa.containsMouse ? "#0BFFFFFF" : "transparent")

                                            Rectangle {
                                                visible: isSel
                                                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                                width: 3; color: lp.accentColor
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 20
                                                anchors.rightMargin: 20
                                                spacing: 12

                                                Text {
                                                    text: (index < 9 ? "0" : "") + (index + 1)
                                                    color: isSel ? lp.accentColor : lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    Layout.preferredWidth: 18
                                                }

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
                                                        color: isSel ? lp.fgPrimary : lp.fgMuted
                                                        font.family: modelData.glyph ? lp.iconFont : lp.uiFont
                                                        font.pixelSize: 13
                                                        font.weight: Font.DemiBold
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.name || ""
                                                    color: isSel ? "#ffffff" : lp.fgPrimary
                                                    font.family: lp.uiFont
                                                    font.pixelSize: 13
                                                    font.weight: isSel ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: modelData.kind === "window" && !!(modelData.wsName)
                                                    text: modelData.wsName || ""
                                                    color: isSel ? lp.accentColor : lp.fgDim
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 10
                                                    font.weight: Font.DemiBold
                                                }
                                            }

                                            MouseArea {
                                                id: sMa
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
                }

                // =========================================================
                // 02. MONOLITH — Centered Detached Spotlight Pill + Glass Sheet
                // =========================================================
                Component {
                    id: monolithView

                    Item {
                        anchors.fill: parent

                        Column {
                            id: monoStack
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 660)
                            spacing: 10
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                monoInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

                            // Island 1: Floating Search Pill
                            Rectangle {
                                width: parent.width
                                height: 52
                                radius: 26
                                color: lp.bgTint(0.941)
                                border.width: 1
                                border.color: "#2CFFFFFF"

                                MouseArea { anchors.fill: parent }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 22
                                    anchors.rightMargin: 18
                                    spacing: 12

                                    Text {
                                        text: "󰍉"
                                        color: lp.accentColor
                                        font.family: lp.iconFont
                                        font.pixelSize: 16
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
                                        Keys.onPressed: function(ev) { lp.handleKey(ev, monoInput, 2); }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: monoInput.text === ""
                                            text: "Search..."
                                            color: lp.fgDim
                                            font.family: lp.uiFont
                                            font.pixelSize: 15
                                        }
                                    }

                                    Rectangle {
                                        visible: lp.calcResult !== ""
                                        Layout.preferredHeight: 26
                                        Layout.preferredWidth: mCalcTxt.implicitWidth + 16
                                        radius: 13
                                        color: lp.aTint(0.18)
                                        border.width: 1
                                        border.color: lp.aTint(0.56)
                                        Text {
                                            id: mCalcTxt
                                            anchors.centerIn: parent
                                            text: "= " + lp.calcResult
                                            color: lp.fgPrimary
                                            font.family: lp.monoFont
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lp.copyCalc() }
                                    }

                                    Row {
                                        spacing: 4
                                        Repeater {
                                            model: ["apps", "windows", "run"]
                                            delegate: Rectangle {
                                                readonly property bool act: lp.effectiveMode === modelData
                                                width: act ? 18 : 6
                                                height: 6
                                                radius: 3
                                                color: act ? lp.accentColor : "#3AFFFFFF"
                                                Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: { lp.setMode(modelData); monoInput.forceActiveFocus(); }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Island 2: Detached Glass Sheet with Ambient Wallpaper Bleed
                            Rectangle {
                                width: parent.width
                                height: Math.min(launchWin.screen.height - 180, 424)
                                radius: 20
                                color: lp.bgTint(0.925)
                                border.width: 1
                                border.color: "#1FFFFFFF"
                                clip: true

                                MouseArea { anchors.fill: parent }

                                Item {
                                    anchors.fill: parent
                                    opacity: 0.16
                                    Loader { anchors.fill: parent; sourceComponent: wallArtComp }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Vertical
                                        GradientStop { position: 0.0; color: lp.bgTint(0.471) }
                                        GradientStop { position: 1.0; color: lp.bgTint(0.91) }
                                    }
                                }

                                GridView {
                                    id: monoGrid
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    cellWidth: Math.max(160, Math.floor((width - 10) / 2))
                                    cellHeight: 54

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            if (lp.selectedIdx >= 0) monoGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                        }
                                    }
                                    SlimScrollBar { target: monoGrid }

                                    delegate: Item {
                                        width: monoGrid.cellWidth
                                        height: monoGrid.cellHeight
                                        readonly property bool isSel: index === lp.selectedIdx

                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            radius: 13
                                            color: isSel ? lp.aTint(0.20) : (mgMa.containsMouse ? "#14FFFFFF" : "transparent")
                                            border.width: isSel ? 1 : 0
                                            border.color: lp.aTint(0.58)
                                            Behavior on color { ColorAnimation { duration: 90 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 12
                                                spacing: 11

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
                                                        color: isSel ? lp.accentColor : lp.fgMuted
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
                                                id: mgMa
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
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                kinInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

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
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                nordInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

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
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                matchaInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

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
                // 06. TERRACOTTA — Volcanic Obsidian Left-Rail Gallery Folio
                // =========================================================
                Component {
                    id: terracottaView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: terraCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 840)
                            height: Math.min(parent.height - 100, 512)
                            radius: 10
                            color: lp.bgTint(0.965)
                            border.width: 1
                            border.color: lp.fgTint(0.122)
                            clip: true
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                terraInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 110 } }

                            MouseArea { anchors.fill: parent }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 0

                                // ── FAR-LEFT VERTICAL ARCHITECTURAL SPINE (Mirrors Left Rail) ──
                                Rectangle {
                                    Layout.preferredWidth: 44
                                    Layout.fillHeight: true
                                    color: lp.surfaceBg

                                    // Molten Kiln Seal Top
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.topMargin: 12
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 28
                                        height: 28
                                        radius: 6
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

                                    // Vertical Molten Accent Pillar
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 2
                                        height: 110
                                        radius: 1
                                        gradient: Gradient {
                                            orientation: Gradient.Vertical
                                            GradientStop { position: 0.0; color: lp.aTint(0.0) }
                                            GradientStop { position: 0.5; color: lp.aTint(0.8) }
                                            GradientStop { position: 1.0; color: lp.hiTint(0.0) }
                                        }
                                    }

                                    // Bottom Vertical Index Counter
                                    Column {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 14
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 2

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: ((lp.selectedIdx + 1) < 10 ? "0" : "") + (lp.selectedIdx + 1)
                                            color: lp.accentHi
                                            font.family: lp.monoFont
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 12
                                            height: 1
                                            color: lp.aTint(0.267)
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: String(lp.filteredItems ? lp.filteredItems.length : 0)
                                            color: lp.fgDim
                                            font.family: lp.monoFont
                                            font.pixelSize: 9
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    color: lp.fgTint(0.094)
                                }

                                // ── LEFT GALLERY PLATE: Framed Print + Molten Rule + Serif Colophon ──
                                Rectangle {
                                    Layout.preferredWidth: 256
                                    Layout.fillHeight: true
                                    color: lp.tonalBg

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 14

                                        // Framed Live Wallpaper Plate
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 256
                                            radius: 7
                                            color: lp.tonalBg
                                            border.width: 1
                                            border.color: lp.fgTint(0.122)
                                            clip: true

                                            Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                                            Rectangle {
                                                anchors.fill: parent
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: lp.bgTint(0.0) }
                                                    GradientStop { position: 0.72; color: lp.bgTint(0.078) }
                                                    GradientStop { position: 1.0; color: lp.bgTint(0.627) }
                                                }
                                            }
                                        }

                                        // Crisp 2px Molten Terracotta Rule
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 2
                                            color: lp.accentColor
                                        }

                                        // Selected Application Editorial Colophon
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 10
                                            visible: lp.selectedItem !== null

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 12

                                                Rectangle {
                                                    Layout.preferredWidth: 46
                                                    Layout.preferredHeight: 46
                                                    radius: 8
                                                    color: lp.tonalBg
                                                    border.width: 1
                                                    border.color: lp.aTint(0.22)

                                                    IconImage {
                                                        anchors.centerIn: parent
                                                        visible: !!(lp.selectedItem && lp.selectedItem.iconUrl !== "")
                                                        source: lp.selectedItem ? lp.selectedItem.iconUrl : ""
                                                        implicitSize: 30
                                                        mipmap: true
                                                    }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        visible: !!(lp.selectedItem && lp.selectedItem.iconUrl === "")
                                                        text: lp.selectedItem ? (lp.selectedItem.glyph || lp.selectedItem.initial || "A") : ""
                                                        color: lp.accentHi
                                                        font.family: (lp.selectedItem && lp.selectedItem.glyph) ? lp.iconFont : "Georgia"
                                                        font.pixelSize: 18
                                                        font.bold: true
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: lp.selectedItem ? lp.selectedItem.name : ""
                                                        color: lp.fgPrimary
                                                        font.family: "Georgia"
                                                        font.pixelSize: 16
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        text: "KILN STUDIO"
                                                        color: lp.accentColor
                                                        font.family: lp.monoFont
                                                        font.pixelSize: 9
                                                        font.letterSpacing: 1.2
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (lp.selectedItem && lp.selectedItem.subtitle) ? lp.selectedItem.subtitle : "Desktop Application"
                                                color: lp.fgMuted
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: 12
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
                                            }

                                            Item { Layout.fillHeight: true }

                                            // Molten Terracotta Action Button
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 34
                                                radius: 6
                                                color: lp.aTint(terraLaunchBtnMa.containsMouse ? 0.28 : 0.18)
                                                border.width: 1
                                                border.color: lp.aTint(terraLaunchBtnMa.containsMouse ? 0.78 : 0.58)
                                                Behavior on color { ColorAnimation { duration: 120 } }

                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: 8

                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "LAUNCH"
                                                        color: lp.fgPrimary
                                                        font.family: "IBM Plex Sans"
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                        font.letterSpacing: 1.4
                                                    }

                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: "↵"
                                                        color: lp.accentColor
                                                        font.family: lp.monoFont
                                                        font.pixelSize: 12
                                                        font.bold: true
                                                    }
                                                }

                                                MouseArea {
                                                    id: terraLaunchBtnMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: lp.activateSelected(false)
                                                }
                                            }
                                        }
                                    }
                                }

                                // Vertical Hairline Rule
                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    color: lp.fgTint(0.094)
                                }

                                // ── RIGHT STUDIO INDEX: Masthead Search + Numbered 2-Col Obsidian Ledger ──
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 0

                                    // Masthead Search Bar
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 60

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 18
                                            anchors.rightMargin: 18
                                            spacing: 12

                                            Text {
                                                text: "INDEX"
                                                color: lp.accentColor
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: 10
                                                font.bold: true
                                                font.letterSpacing: 1.4
                                            }

                                            Rectangle {
                                                Layout.preferredWidth: 1
                                                Layout.preferredHeight: 15
                                                color: lp.fgTint(0.133)
                                            }

                                            TextInput {
                                                id: terraInput
                                                Layout.fillWidth: true
                                                color: lp.fgPrimary
                                                selectionColor: lp.accentColor
                                                selectedTextColor: lp.fgOnAccent
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: 15
                                                font.weight: Font.Medium
                                                clip: true
                                                selectByMouse: true
                                                Component.onCompleted: text = lp.query
                                                Connections {
                                                    target: lp
                                                    function onQueryChanged() { if (terraInput.text !== lp.query) terraInput.text = lp.query; }
                                                }
                                                onTextChanged: if (lp.query !== text) { lp.query = text; lp.selectedIdx = 0; }
                                                Keys.onPressed: function(ev) { lp.handleKey(ev, terraInput, 2); }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: terraInput.text === ""
                                                    text: "Search applications..."
                                                    color: lp.fgDim
                                                    font.family: "Georgia"
                                                    font.italic: true
                                                    font.pixelSize: 14
                                                }
                                            }

                                            Rectangle {
                                                visible: lp.calcResult !== ""
                                                Layout.preferredWidth: terraCalcTxt.implicitWidth + 14
                                                Layout.preferredHeight: 26
                                                radius: 5
                                                color: lp.aTint(0.133)
                                                border.width: 1
                                                border.color: lp.aTint(0.333)

                                                Text {
                                                    id: terraCalcTxt
                                                    anchors.centerIn: parent
                                                    text: "= " + lp.calcResult
                                                    color: lp.accentHi
                                                    font.family: lp.monoFont
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: lp.copyCalc()
                                                }
                                            }
                                        }

                                        // Dynamic Molten Underline Rule
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: terraInput.activeFocus ? 2 : 1
                                            color: terraInput.activeFocus ? lp.accentColor : lp.fgTint(0.102)
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                        }
                                    }

                                    // 2-Column Numbered Obsidian Index
                                    GridView {
                                        id: terraGrid
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.margins: 12
                                        model: lp.filteredItems
                                        currentIndex: lp.selectedIdx
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds
                                        cellWidth: Math.max(180, Math.floor((width - 10) / 2))
                                        cellHeight: 48

                                        Connections {
                                            target: lp
                                            function onKeyboardMoved() {
                                                if (lp.selectedIdx >= 0) terraGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                            }
                                        }
                                        SlimScrollBar { target: terraGrid }

                                        delegate: Item {
                                            id: terraTile
                                            width: terraGrid.cellWidth
                                            height: terraGrid.cellHeight
                                            readonly property bool isSel: index === lp.selectedIdx
                                            readonly property string numStr: (index + 1 < 10 ? "0" : "") + (index + 1)

                                            Rectangle {
                                                anchors.fill: parent
                                                anchors.margins: 3
                                                radius: 7
                                                color: terraTile.isSel ? lp.tonalBg : (tMa.containsMouse ? lp.fgTint(0.078) : lp.tonalBg)
                                                border.width: 1
                                                border.color: terraTile.isSel ? lp.accentColor : lp.fgTint(0.071)
                                                Behavior on color { ColorAnimation { duration: 100 } }

                                                // Left Molten Terracotta Ember Bar on Selected Tile
                                                Rectangle {
                                                    visible: terraTile.isSel
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 3
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 3
                                                    height: 22
                                                    radius: 1.5
                                                    color: lp.accentColor
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: terraTile.isSel ? 12 : 10
                                                    anchors.rightMargin: 10
                                                    spacing: 9

                                                    Text {
                                                        text: terraTile.numStr
                                                        color: terraTile.isSel ? lp.accentHi : lp.fgDim
                                                        font.family: lp.monoFont
                                                        font.pixelSize: 10
                                                        font.bold: terraTile.isSel
                                                    }

                                                    Item {
                                                        Layout.preferredWidth: 22; Layout.preferredHeight: 22
                                                        IconImage {
                                                            anchors.centerIn: parent
                                                            visible: modelData.iconUrl !== ""
                                                            source: modelData.iconUrl
                                                            implicitSize: 20
                                                            mipmap: true
                                                        }
                                                        Text {
                                                            anchors.centerIn: parent
                                                            visible: modelData.iconUrl === ""
                                                            text: modelData.glyph || modelData.initial || "A"
                                                            color: terraTile.isSel ? lp.accentHi : lp.fgMuted
                                                            font.family: modelData.glyph ? lp.iconFont : "Georgia"
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.name || ""
                                                        color: terraTile.isSel ? lp.fgPrimary : lp.fgMuted
                                                        font.family: "IBM Plex Sans"
                                                        font.pixelSize: 13
                                                        font.weight: terraTile.isSel ? Font.DemiBold : Font.Normal
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                MouseArea {
                                                    id: tMa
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
                    }
                }

                // =========================================================
                // 07. YOZAKURA — Centered Plum-Veil Wallpaper Orb Gallery
                // =========================================================
                Component {
                    id: yozakuraView

                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: yzCard
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 80, 680)
                            height: Math.min(parent.height - 100, 524)
                            radius: 24
                            color: lp.tonalBg
                            border.width: 1
                            border.color: lp.aTint(0.227)
                            clip: true
                            scale: 0.96
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                yzInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            MouseArea { anchors.fill: parent }

                            Loader { anchors.fill: parent; sourceComponent: wallArtComp }

                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0.0; color: lp.bgTint(0.776) }
                                    GradientStop { position: 0.45; color: lp.bgTint(0.863) }
                                    GradientStop { position: 1.0; color: lp.bgTint(0.949) }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 24
                                anchors.rightMargin: 24
                                anchors.topMargin: 24
                                anchors.bottomMargin: 18
                                spacing: 18

                                // Centered blossom capsule search
                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: Math.min(yzCard.width - 48, 410)
                                    Layout.preferredHeight: 42
                                    radius: 21
                                    color: lp.tonalTint(0.847)
                                    border.width: 1
                                    border.color: yzInput.activeFocus ? lp.accentColor : lp.aTint(0.227)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 18
                                        anchors.rightMargin: 18
                                        spacing: 10

                                        Text {
                                            text: lp.themeMark
                                            color: lp.accentColor
                                            font.family: "Noto Sans CJK JP"
                                            font.pixelSize: 14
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
                                            Keys.onPressed: function(ev) { lp.handleKey(ev, yzInput, 4); }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: yzInput.text === ""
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

                                // 4-Column Circular Blossom Orb Gallery
                                GridView {
                                    id: yzGrid
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: lp.filteredItems
                                    currentIndex: lp.selectedIdx
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    cellWidth: Math.max(120, Math.floor((width - 10) / 4))
                                    cellHeight: 108

                                    Connections {
                                        target: lp
                                        function onKeyboardMoved() {
                                            if (lp.selectedIdx >= 0) yzGrid.positionViewAtIndex(lp.selectedIdx, GridView.Contain);
                                        }
                                    }
                                    SlimScrollBar { target: yzGrid }

                                    delegate: Item {
                                        width: yzGrid.cellWidth
                                        height: yzGrid.cellHeight
                                        readonly property bool isSel: index === lp.selectedIdx

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 12
                                            spacing: 8

                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 54; height: 54
                                                radius: 27
                                                color: isSel ? lp.aTint(0.227) : (yMa.containsMouse ? lp.aTint(0.11) : lp.tonalTint(0.4))
                                                border.width: isSel ? 2 : 1
                                                border.color: isSel ? lp.accentColor : lp.aTint(0.165)
                                                scale: isSel ? 1.06 : 1.0
                                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                                Behavior on color { ColorAnimation { duration: 100 } }

                                                IconImage {
                                                    anchors.centerIn: parent
                                                    visible: modelData.iconUrl !== ""
                                                    source: modelData.iconUrl
                                                    implicitSize: 32
                                                    mipmap: true
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: modelData.iconUrl === ""
                                                    text: modelData.glyph || modelData.initial || "A"
                                                    color: isSel ? "#ffffff" : lp.accentColor
                                                    font.family: modelData.glyph ? lp.iconFont : lp.uiFont
                                                    font.pixelSize: 18
                                                    font.weight: Font.DemiBold
                                                }
                                            }

                                            Text {
                                                width: parent.width
                                                text: modelData.name || ""
                                                color: isSel ? "#ffffff" : lp.fgMuted
                                                font.family: lp.uiFont
                                                font.pixelSize: 12
                                                font.weight: isSel ? Font.DemiBold : Font.Normal
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: yMa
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
                            scale: 0.97
                            opacity: 0

                            Component.onCompleted: {
                                scale = 1.0;
                                opacity = 1.0;
                                saffronInput.forceActiveFocus();
                            }
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                            Behavior on opacity { NumberAnimation { duration: 120 } }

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
