import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    property bool open: false
    property int currentIndex: 0
    property var items: []

    // Active theme palette (synced via IPC or startup check — 0 extra RAM)
    property string activeThemeId: "sumi-ink"
    property string barStyle: "auto"
    property string launcherStyle: "auto"
    property string lockStyle: "auto"
    readonly property string effectiveBarId: (root.barStyle === "auto" || root.barStyle === "") ? root.activeThemeId : root.barStyle

    property color themeAccent: "#dc2626"
    property color themeAccentAlt: "#991b1b"
    property color themeAccentHi: "#ece7df"
    property color themeAccentAura: "#38dc2626"
    property color themeAccentPill: "#E6dc2626"
    property color themeFgOnAccent: "#ffffff"
    property color themeBg: "#DE07070A"
    property color themeSurfaceBg: "#07070a"
    property color themeTonalBg: "#121216"
    property color themeFgPrimary: "#ece7df"
    property color themeFgMuted: "#9e9a93"
    property color themeFgDim: "#68655f"
    property string themeMark: "墨"
    property color themeCardBg: "#FF111116"
    property color themeCardIdleBg: "#CC0B0B0F"
    property color themeBorder: "#1EFFFFFF"
    readonly property int themeOsdTop: {
        if (root.effectiveBarId === "terracotta") return 18;
        if (root.effectiveBarId === "sumi-ink") return 44;
        if (root.effectiveBarId === "nordic") return 46;
        if (root.effectiveBarId === "saffron") return 48;
        return 52;
    }
    property int themeRadius: 10

    // Visual 4-Deck Style Picker state (Theme · Bar · Launcher · Lock — LazyLoaded = 0 KB RAM when closed)
    property bool pickerOpen: false
    property int pickerTab: 0
    property int pickerIndex: 0
    property var themeWallpapers: ({})
    property int themeWallRev: 0
    readonly property var themeCatalog: [
        {
            id: "sumi-ink",
            num: "01",
            name: "Sumi-Ink",
            jp: "墨",
            style: "flat",
            barBg: "#000000",
            winBg: "#121216",
            winRadius: 2,
            accent: "#dc2626",
            fg: "#ece7df",
            swatches: ["#000000", "#16161c", "#ece7df", "#dc2626"]
        },
        {
            id: "monolith",
            num: "02",
            name: "Monolith",
            jp: "零",
            style: "floating",
            barBg: "#141418",
            winBg: "#141418",
            winRadius: 7,
            accent: "#f4f1ea",
            fg: "#f4f1ea",
            swatches: ["#09090b", "#18181c", "#f4f1ea", "#dc2626"]
        },
        {
            id: "kintsugi",
            num: "03",
            name: "Velvet",
            jp: "紫",
            style: "kintsugi",
            barBg: "#0b0b0f",
            winBg: "#14141c",
            winRadius: 14,
            accent: "#9a8ec2",
            fg: "#ebe9f2",
            swatches: ["#0b0b0f", "#181822", "#ebe9f2", "#9a8ec2"]
        },
        {
            id: "nordic",
            num: "04",
            name: "Nordic",
            jp: "霜",
            style: "nordic",
            barBg: "#0f131a",
            winBg: "#171e29",
            winRadius: 6,
            accent: "#7aa2c4",
            fg: "#e5ecf4",
            swatches: ["#0f131a", "#1c2432", "#e5ecf4", "#7aa2c4"]
        },
        {
            id: "matcha",
            num: "05",
            name: "Matcha",
            jp: "茶",
            style: "matcha",
            barBg: "#090c0a",
            winBg: "#111613",
            winRadius: 7,
            accent: "#a3c962",
            fg: "#f1efe6",
            swatches: ["#090c0a", "#161d18", "#f1efe6", "#a3c962"]
        },
        {
            id: "terracotta",
            num: "06",
            name: "Terracotta",
            jp: "陶",
            style: "terracotta",
            barBg: "#0a0807",
            winBg: "#14100e",
            winRadius: 5,
            accent: "#e05a33",
            fg: "#f5ede4",
            swatches: ["#0a0807", "#14100e", "#e6c296", "#e05a33"]
        },
        {
            id: "yozakura",
            num: "07",
            name: "Yozakura",
            jp: "桜",
            style: "yozakura",
            barBg: "#0e0b10",
            winBg: "#18121c",
            winRadius: 9,
            accent: "#dfa3b7",
            fg: "#f5eef2",
            swatches: ["#0e0b10", "#1e1624", "#f5eef2", "#dfa3b7"]
        },
        {
            id: "saffron",
            num: "08",
            name: "Saffron",
            jp: "黄",
            style: "saffron",
            barBg: "#0b0a07",
            winBg: "#14120c",
            winRadius: 10,
            accent: "#f4c430",
            fg: "#f7f3e6",
            swatches: ["#0b0a07", "#17150f", "#fde68a", "#f4c430"]
        }
    ]

    // Clean opaque matte theme transition overlay (LazyLoaded = 0 KB RAM when idle)
    property bool transitionActive: false
    property string pendingThemeId: ""
    property string transitionMark: ""
    property string transitionThemeName: "Sumi-Ink"
    property string transitionStyle: "shutter-part"
    property color transitionAccent: "#dc2626"
    property color transitionVeil: "#FF07070A"
    property color transitionText: "#f4f1ea"
    property string lastTransitionStyle: ""
    property var transitionCounters: ({})

    readonly property var themeTransitionPools: ({
        "sumi-ink":   ["shutter-part", "curtain-fade"],
        "monolith":   ["shutter-part", "slide-right", "curtain-fade"],
        "kintsugi":   ["curtain-fade", "shutter-part"],
        "nordic":     ["lift-up", "shutter-part", "curtain-fade"],
        "matcha":     ["lift-up", "curtain-fade", "shutter-part"],
        "terracotta": ["slide-right", "shutter-part", "curtain-fade"],
        "yozakura":   ["curtain-fade", "lift-up", "shutter-part"],
        "saffron":    ["lift-up", "shutter-part", "curtain-fade"]
    })

    function pickThemeTransitionStyle(id) {
        var pool = root.themeTransitionPools[id] || ["shutter-part", "curtain-fade"];
        var idx = root.transitionCounters[id] || 0;
        var chosen = pool[idx % pool.length];
        if (chosen === root.lastTransitionStyle && pool.length > 1) {
            idx += 1;
            chosen = pool[idx % pool.length];
        }
        var nextCounters = Object.assign({}, root.transitionCounters);
        nextCounters[id] = (idx + 1) % pool.length;
        root.transitionCounters = nextCounters;
        root.lastTransitionStyle = chosen;
        return chosen;
    }

    function applyThemePreset(id) {
        if (id === "saffron") {
            root.activeThemeId = "saffron";
            root.themeAccent = "#f4c430";
            root.themeAccentAlt = "#8c6b14";
            root.themeAccentHi = "#fde68a";
            root.themeAccentAura = "#34f4c430";
            root.themeAccentPill = "#EBf4c430";
            root.themeFgOnAccent = "#0b0a07";
            root.themeBg = "#EC0B0A07";
            root.themeSurfaceBg = "#0b0a07";
            root.themeTonalBg = "#17150f";
            root.themeFgPrimary = "#f7f3e6";
            root.themeFgMuted = "#c9c1ad";
            root.themeFgDim = "#7d7664";
            root.themeMark = "黄";
            root.themeCardBg = "#FF14120C";
            root.themeCardIdleBg = "#CC0F0D09";
            root.themeBorder = "#2EF4C430";
            root.themeRadius = 12;
        } else if (id === "terracotta") {
            root.activeThemeId = "terracotta";
            root.themeAccent = "#e05a33";
            root.themeAccentAlt = "#8a3319";
            root.themeAccentHi = "#e6c296";
            root.themeAccentAura = "#34e05a33";
            root.themeAccentPill = "#EBe05a33";
            root.themeFgOnAccent = "#0a0807";
            root.themeBg = "#EC0A0807";
            root.themeSurfaceBg = "#0a0807";
            root.themeTonalBg = "#1a1411";
            root.themeFgPrimary = "#f5ede4";
            root.themeFgMuted = "#bfaea0";
            root.themeFgDim = "#75665b";
            root.themeMark = "陶";
            root.themeCardBg = "#FF14100E";
            root.themeCardIdleBg = "#CC0D0A09";
            root.themeBorder = "#30E05A33";
            root.themeRadius = 8;
        } else if (id === "yozakura") {
            root.activeThemeId = "yozakura";
            root.themeAccent = "#dfa3b7";
            root.themeAccentAlt = "#6e4556";
            root.themeAccentHi = "#f5eef2";
            root.themeAccentAura = "#34dfa3b7";
            root.themeAccentPill = "#EBdfa3b7";
            root.themeFgOnAccent = "#0e0b10";
            root.themeBg = "#E60E0B10";
            root.themeSurfaceBg = "#0e0b10";
            root.themeTonalBg = "#1a141e";
            root.themeFgPrimary = "#f5eef2";
            root.themeFgMuted = "#cfb9c6";
            root.themeFgDim = "#8e7684";
            root.themeMark = "桜";
            root.themeCardBg = "#FF18121C";
            root.themeCardIdleBg = "#CC120E16";
            root.themeBorder = "#2CDFA3B7";
            root.themeRadius = 16;
        } else if (id === "nordic") {
            root.activeThemeId = "nordic";
            root.themeAccent = "#7aa2c4";
            root.themeAccentAlt = "#44627e";
            root.themeAccentHi = "#a8c7e0";
            root.themeAccentAura = "#307aa2c4";
            root.themeAccentPill = "#EB7aa2c4";
            root.themeFgOnAccent = "#0f131a";
            root.themeBg = "#E60F131A";
            root.themeSurfaceBg = "#0f131a";
            root.themeTonalBg = "#17202e";
            root.themeFgPrimary = "#e5ecf4";
            root.themeFgMuted = "#cfd9e5";
            root.themeFgDim = "#6c7d94";
            root.themeMark = "霜";
            root.themeCardBg = "#FF161C26";
            root.themeCardIdleBg = "#CC121720";
            root.themeBorder = "#28A8C7E0";
            root.themeRadius = 12;
        } else if (id === "matcha") {
            root.activeThemeId = "matcha";
            root.themeAccent = "#a3c962";
            root.themeAccentAlt = "#4a6630";
            root.themeAccentHi = "#cde0a0";
            root.themeAccentAura = "#30a3c962";
            root.themeAccentPill = "#EBa3c962";
            root.themeFgOnAccent = "#090c0a";
            root.themeBg = "#EA090C0A";
            root.themeSurfaceBg = "#090c0a";
            root.themeTonalBg = "#131b15";
            root.themeFgPrimary = "#f1efe6";
            root.themeFgMuted = "#b9c0b4";
            root.themeFgDim = "#6e786b";
            root.themeMark = "茶";
            root.themeCardBg = "#FF111613";
            root.themeCardIdleBg = "#CC0C100D";
            root.themeBorder = "#2AA3C962";
            root.themeRadius = 12;
        } else if (id === "kintsugi") {
            root.activeThemeId = "kintsugi";
            root.themeAccent = "#9a8ec2";
            root.themeAccentAlt = "#5a5378";
            root.themeAccentHi = "#c0b8d8";
            root.themeAccentAura = "#289a8ec2";
            root.themeAccentPill = "#EB9a8ec2";
            root.themeFgOnAccent = "#0b0b0f";
            root.themeBg = "#EB0B0B0F";
            root.themeSurfaceBg = "#0b0b0f";
            root.themeTonalBg = "#14141c";
            root.themeFgPrimary = "#ebe9f2";
            root.themeFgMuted = "#c0b8d8";
            root.themeFgDim = "#726f82";
            root.themeMark = "紫";
            root.themeCardBg = "#FF14141C";
            root.themeCardIdleBg = "#CC101016";
            root.themeBorder = "#249A8EC2";
            root.themeRadius = 14;
        } else if (id === "monolith") {
            root.activeThemeId = "monolith";
            root.themeAccent = "#f4f1ea";
            root.themeAccentAlt = "#a8a49c";
            root.themeAccentHi = "#f4f1ea";
            root.themeAccentAura = "#28f4f1ea";
            root.themeAccentPill = "#F0f4f1ea";
            root.themeFgOnAccent = "#09090b";
            root.themeBg = "#E00A0A0C";
            root.themeSurfaceBg = "#09090b";
            root.themeTonalBg = "#16161b";
            root.themeFgPrimary = "#f4f1ea";
            root.themeFgMuted = "#b6b2aa";
            root.themeFgDim = "#68655f";
            root.themeMark = "零";
            root.themeCardBg = "#FF151519";
            root.themeCardIdleBg = "#CC0E0E11";
            root.themeBorder = "#1FFFFFFF";
            root.themeRadius = 14;
        } else {
            root.activeThemeId = "sumi-ink";
            root.themeAccent = "#dc2626";
            root.themeAccentAlt = "#991b1b";
            root.themeAccentHi = "#ece7df";
            root.themeAccentAura = "#38dc2626";
            root.themeAccentPill = "#E6dc2626";
            root.themeFgOnAccent = "#ffffff";
            root.themeBg = "#DE07070A";
            root.themeSurfaceBg = "#07070a";
            root.themeTonalBg = "#121216";
            root.themeFgPrimary = "#ece7df";
            root.themeFgMuted = "#9e9a93";
            root.themeFgDim = "#68655f";
            root.themeMark = "墨";
            root.themeCardBg = "#FF111116";
            root.themeCardIdleBg = "#CC0B0B0F";
            root.themeBorder = "#1EFFFFFF";
            root.themeRadius = 10;
        }
    }

    function refreshThemeWallpapers() {
        loadThemeWallsProc.running = false;
        loadThemeWallsProc.running = true;
    }

    function openThemePicker(tabIdx) {
        var targetTab = (tabIdx !== undefined && tabIdx >= 0 && tabIdx <= 5) ? tabIdx : 0;
        if (root.pickerOpen && root.pickerTab === targetTab) {
            root.pickerOpen = false;
            return;
        }
        clockOverlay.close();
        powerMenu.close();
        root.refreshThemeWallpapers();
        root.pickerTab = targetTab;
        var idx = 0;
        for (var i = 0; i < root.themeCatalog.length; i++) {
            if (root.themeCatalog[i].id === root.activeThemeId) {
                idx = i;
                break;
            }
        }
        root.pickerIndex = idx;
        root.pickerOpen = true;
    }

    function setBarStyle(styleId, closeAfter) {
        var s = (styleId || "auto").trim();
        root.barStyle = s;
        if (closeAfter) root.pickerOpen = false;
        saveBarStyleProc.running = false;
        saveBarStyleProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/bar_style\"",
            "sh", s
        ];
        saveBarStyleProc.running = true;
    }

    function setLauncherStyle(styleId, closeAfter) {
        var s = (styleId || "auto").trim();
        root.launcherStyle = s;
        if (closeAfter) root.pickerOpen = false;
        saveLauncherStyleProc.running = false;
        saveLauncherStyleProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/launcher_style\"",
            "sh", s
        ];
        saveLauncherStyleProc.running = true;
    }

    function setLockStyle(styleId, closeAfter) {
        var s = (styleId || "auto").trim();
        root.lockStyle = s;
        if (closeAfter) root.pickerOpen = false;
        saveLockStyleProc.running = false;
        saveLockStyleProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/lock-apply.sh\" \"$1\" \"$2\"",
            "sh", s, root.activeThemeId
        ];
        saveLockStyleProc.running = true;
    }

    function selectThemeById(themeId) {
        if (!themeId || themeId === "") return;
        // Keep picker visible until the opaque curtain covers it (closed in onPeakReached)
        switchThemeProc.running = false;
        switchThemeProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/theme-switch.sh\" " + themeId
        ];
        switchThemeProc.running = true;
    }

    Process { id: saveBarStyleProc; running: false }
    Process { id: saveLauncherStyleProc; running: false }
    Process { id: saveLockStyleProc; running: false }

    Process {
        id: initStyleOverridesProc
        running: true
        command: [
            "sh", "-c",
            "d=\"$HOME/.config/hypr-themes\"; " +
            "b=$(cat \"$d/bar_style\" 2>/dev/null || echo auto); " +
            "l=$(cat \"$d/launcher_style\" 2>/dev/null || echo auto); " +
            "k=$(cat \"$d/lock_style\" 2>/dev/null || echo auto); " +
            "printf 'bar:%s\\nlauncher:%s\\nlock:%s\\n' \"$b\" \"$l\" \"$k\""
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s.startsWith("bar:")) {
                    var bv = s.substring(4).trim();
                    if (bv !== "") root.barStyle = bv;
                } else if (s.startsWith("launcher:")) {
                    var lv = s.substring(9).trim();
                    if (lv !== "") root.launcherStyle = lv;
                } else if (s.startsWith("lock:")) {
                    var kv = s.substring(5).trim();
                    if (kv !== "") root.lockStyle = kv;
                }
            }
        }
    }

    Process {
        id: loadThemeWallsProc
        running: true
        command: [
            "python3", "-c",
            "import hashlib, json, os, urllib.parse\n" +
            "p = os.path.expanduser('~/.config/hypr-themes/theme_wallpapers.json')\n" +
            "td = os.path.expanduser('~/.cache/wallthumbs')\n" +
            "out = {}\n" +
            "data = json.load(open(p, encoding='utf-8')) if os.path.isfile(p) else {}\n" +
            "for k, v in (data.items() if isinstance(data, dict) else []):\n" +
            "    if isinstance(v, str) and os.path.isfile(v):\n" +
            "        rp = os.path.realpath(v)\n" +
            "        h = hashlib.md5(rp.encode('utf-8', 'surrogateescape')).hexdigest()[:16]\n" +
            "        th = os.path.join(td, h + '.jpg')\n" +
            "        use = th if (os.path.isfile(th) and os.path.getsize(th) > 0) else rp\n" +
            "        out[str(k)] = 'file://' + urllib.parse.quote(use, safe='/')\n" +
            "cw = os.path.expanduser('~/.config/hypr/current_wallpaper')\n" +
            "if os.path.isfile(cw):\n" +
            "    rp = os.path.realpath(cw)\n" +
            "    h = hashlib.md5(rp.encode('utf-8', 'surrogateescape')).hexdigest()[:16]\n" +
            "    th = os.path.join(td, h + '.jpg')\n" +
            "    use = th if (os.path.isfile(th) and os.path.getsize(th) > 0) else rp\n" +
            "    out['_current'] = 'file://' + urllib.parse.quote(use, safe='/')\n" +
            "print(json.dumps(out))\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s === "" || s[0] !== "{") return;
                try {
                    root.themeWallpapers = JSON.parse(s);
                    root.themeWallRev += 1;
                } catch (e) {}
            }
        }
    }

    function selectThemeFromPicker(idx) {
        if (idx < 0 || idx >= root.themeCatalog.length)
            return;
        var chosen = root.themeCatalog[idx];
        // Keep picker visible until the opaque curtain covers it (closed in onPeakReached)
        switchThemeProc.running = false;
        switchThemeProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/theme-switch.sh\" " + chosen.id
        ];
        switchThemeProc.running = true;
    }

    Process {
        id: switchThemeProc
        running: false
    }

    Process {
        id: musicProc
        running: false
    }

    function playThemeTransition(id, mark) {
        var defaultMark = "墨";
        var tName = "Sumi-Ink";
        var tAccent = "#dc2626";
        var tVeil = "#FF07070A";
        var tText = "#ece7df";
        if (id === "monolith") {
            defaultMark = "零"; tName = "Monolith"; tAccent = "#f4f1ea"; tVeil = "#FF09090B"; tText = "#f4f1ea";
        } else if (id === "kintsugi") {
            defaultMark = "紫"; tName = "Velvet"; tAccent = "#9a8ec2"; tVeil = "#FF0B0B0F"; tText = "#f2f0f8";
        } else if (id === "nordic") {
            defaultMark = "霜"; tName = "Nordic"; tAccent = "#7aa2c4"; tVeil = "#FF0E131B"; tText = "#edf3fa";
        } else if (id === "matcha") {
            defaultMark = "茶"; tName = "Matcha"; tAccent = "#a3c962"; tVeil = "#FF090C0A"; tText = "#f1efe6";
        } else if (id === "terracotta") {
            defaultMark = "陶"; tName = "Terracotta"; tAccent = "#e05a33"; tVeil = "#FF0A0807"; tText = "#f5ede4";
        } else if (id === "yozakura") {
            defaultMark = "桜"; tName = "Yozakura"; tAccent = "#dfa3b7"; tVeil = "#FF0E0A10"; tText = "#f8f1f5";
        } else if (id === "saffron") {
            defaultMark = "黄"; tName = "Saffron"; tAccent = "#f4c430"; tVeil = "#FF0B0A07"; tText = "#f7f3e6";
        }
        root.pendingThemeId = id;
        root.transitionMark = mark || defaultMark;
        root.transitionThemeName = tName;
        root.transitionAccent = tAccent;
        root.transitionVeil = tVeil;
        root.transitionText = tText;
        root.transitionStyle = pickThemeTransitionStyle(id);
        root.transitionActive = false;
        root.transitionActive = true;
    }

    Process {
        id: initThemeProc
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/current\" 2>/dev/null || echo sumi-ink"]
        stdout: SplitParser {
            onRead: function(line) {
                var id = line.trim();
                if (id !== "")
                    root.applyThemePreset(id);
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event) return;
            var n = event.name || "";
            if (n === "fullscreen" || n === "workspace" || n === "workspacev2" || n === "focusedmon" || n === "moveworkspace") {
                Hyprland.refreshWorkspaces();
                Hyprland.refreshMonitors();
            }
        }
    }

    function showOsd(kind, value, muted, label) {
        osdOverlay.display(kind, value, muted, label);
    }

    function resolveIcon(appClass) {
        if (!appClass) return "";
        // Custom kitty classes (session-manager kitty-ws-N, scratchpads) -> kitty icon
        appClass = /^(kitty-ws-.+|kitty-session.*|floating-kitty|cliamp-scratchpad|bluetui-window|nmtui-window|tty-clock-window)$/i.test(appClass) ? "kitty" : appClass;
        var entry = DesktopEntries.heuristicLookup(appClass);
        if (entry && entry.icon)
            return Quickshell.iconPath(entry.icon, true);
        return Quickshell.iconPath(appClass.toLowerCase(), true);
    }

    function collectWindows() {
        Hyprland.refreshToplevels();
        var list = [];
        var toplevels = Hyprland.toplevels.values;
        for (var i = 0; i < toplevels.length; i++) {
            var t = toplevels[i];
            if (!t || !t.workspace || t.workspace.id <= 0)
                continue;
            var ipc = t.lastIpcObject || {};
            var appClass = ipc.class || ipc.initialClass || (t.wayland ? (t.wayland.appId || "") : "");
            list.push({
                address: t.address,
                title: t.title || appClass || "Window",
                appClass: appClass,
                iconUrl: resolveIcon(appClass),
                wsId: t.workspace.id,
                wsName: t.workspace.name || String(t.workspace.id),
                focusHistoryID: (ipc.focusHistoryID !== undefined) ? ipc.focusHistoryID : 999,
                wayland: t.wayland
            });
        }
        // Most-Recently-Used order: index 0 is current window, index 1 is previous window
        list.sort(function(a, b) {
            if (a.focusHistoryID !== b.focusHistoryID)
                return a.focusHistoryID - b.focusHistoryID;
            return a.wsId - b.wsId;
        });
        return list;
    }

    function step(delta) {
        if (!root.open) {
            var list = collectWindows();
            if (list.length === 0) {
                resetSubmapProc.running = true;
                return;
            }
            root.items = list;
            root.currentIndex = (list.length > 1) ? ((delta > 0) ? 1 : list.length - 1) : 0;
            root.open = true;
        } else {
            var n = root.items.length;
            if (n === 0) {
                cancel();
                return;
            }
            root.currentIndex = (root.currentIndex + delta + n) % n;
        }
    }

    function commit() {
        if (!root.open) {
            resetSubmapProc.running = true;
            return;
        }
        var idx = root.currentIndex;
        var target = (idx >= 0 && idx < root.items.length) ? root.items[idx] : null;
        root.open = false;
        Qt.callLater(function() {
            if (!root.open)
                root.items = [];
        });
        if (target && target.address) {
            var addr = target.address;
            if (!addr.startsWith("0x"))
                addr = "0x" + addr;
            focusProc.command = [
                "hyprctl", "eval",
                "hl.dispatch(hl.dsp.submap('reset')); hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' }))"
            ];
            focusProc.running = true;
        } else {
            resetSubmapProc.running = true;
        }
    }

    function cancel() {
        root.open = false;
        Qt.callLater(function() {
            if (!root.open)
                root.items = [];
        });
        resetSubmapProc.running = true;
    }

    Process {
        id: focusProc
        running: false
    }

    Process {
        id: resetSubmapProc
        running: false
        command: ["hyprctl", "eval", "hl.dispatch(hl.dsp.submap('reset'))"]
    }

    IpcHandler {
        target: "switcher"

        function next(): void   { root.step(1); }
        function prev(): void   { root.step(-1); }
        function commit(): void { root.commit(); }
        function cancel(): void { root.cancel(); }
    }

    IpcHandler {
        target: "caffeine"

        function toggle(): void {
            root.toggleCaffeine();
        }

        function status(): string {
            return root.caffeineActive ? "on" : "off";
        }
    }

    property bool caffeineActive: false

    function setCaffeine(en) {
        root.caffeineActive = en;
        saveCaffeineProc.running = false;
        saveCaffeineProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/caffeine\"",
            "sh", en ? "1" : "0"
        ];
        saveCaffeineProc.running = true;
    }

    function toggleCaffeine() {
        root.setCaffeine(!root.caffeineActive);
    }

    Process {
        id: initCaffeineProc
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/caffeine\" 2>/dev/null || echo 0"]
        stdout: SplitParser {
            onRead: function(line) {
                root.caffeineActive = (line.trim() === "1");
            }
        }
    }

    Process { id: saveCaffeineProc; running: false }

    Process {
        id: caffeineProc
        running: root.caffeineActive
        command: ["systemd-inhibit", "--what=idle", "--who=Caffeine", "--why=Caffeine mode active", "--mode=block", "sleep", "infinity"]
    }

    IpcHandler {
        target: "osd"

        function display(kind: string, value: int, muted: bool, label: string): void {
            root.showOsd(kind, value, muted, label);
        }
    }

    IpcHandler {
        target: "theme"

        function apply(id: string): void {
            root.applyThemePreset(id);
        }

        function picker(): void {
            root.openThemePicker(0);
        }

        function pickerTab(tab: string): void {
            if (tab === "bar") root.openThemePicker(1);
            else if (tab === "launcher") root.openThemePicker(2);
            else if (tab === "lock") root.openThemePicker(3);
            else if (tab === "clock") root.openThemePicker(4);
            else if (tab === "power") root.openThemePicker(5);
            else root.openThemePicker(0);
        }

        function setBar(id: string): void {
            root.setBarStyle(id, false);
        }

        function setLauncher(id: string): void {
            root.setLauncherStyle(id, false);
        }

        function setLock(id: string): void {
            root.setLockStyle(id, false);
        }

        function morph(id: string, mark: string): void {
            root.playThemeTransition(id, mark);
        }

        function toggleBar(): void {
            if (saffronBarLoader.item) saffronBarLoader.item.toggleBar();
            else if (terracottaBarLoader.item) terracottaBarLoader.item.toggleBar();
            else if (yozakuraBarLoader.item) yozakuraBarLoader.item.toggleBar();
            else if (kintsugiBarLoader.item) kintsugiBarLoader.item.toggleBar();
            else if (nordicBarLoader.item) nordicBarLoader.item.toggleBar();
            else if (matchaBarLoader.item) matchaBarLoader.item.toggleBar();
            else if (topBarLoader.item) topBarLoader.item.toggleBar();
        }
    }

    // Legacy TopBar (Sumi-Ink · Monolith — LazyLoaded only when active)
    LazyLoader {
        id: topBarLoader
        active: root.effectiveBarId === "sumi-ink" || root.effectiveBarId === "monolith"

        TopBar {
            themeId: root.effectiveBarId
            accentColor: root.themeAccent
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Theme 3: Kintsugi Seiji Architectural Ledger Top Bar (LazyLoaded — 0 KB when inactive)
    LazyLoader {
        id: kintsugiBarLoader
        active: root.effectiveBarId === "kintsugi"

        KintsugiBar {
            accentColor: root.themeAccent
            accentHi: root.themeAccentHi
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Theme 4: Nordic Frost Top Bar (LazyLoaded — 0 KB when inactive)
    LazyLoader {
        id: nordicBarLoader
        active: root.effectiveBarId === "nordic"

        NordicBar {
            accentColor: root.themeAccent
            accentHi: root.themeAccentHi
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Theme 5: Matcha Slate Top Dock Bar (LazyLoaded — 0 KB when inactive)
    LazyLoader {
        id: matchaBarLoader
        active: root.effectiveBarId === "matcha"

        MatchaBar {
            accentColor: root.themeAccent
            accentHi: root.themeAccentHi
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Theme 6: Terracotta Kiln-Clay Top Bar (LazyLoaded — 0 KB when inactive)
    LazyLoader {
        id: terracottaBarLoader
        active: root.effectiveBarId === "terracotta"

        TerracottaBar {
            accentColor: root.themeAccent
            accentHi: root.themeAccentHi
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Theme 7: Yozakura Night-Blossom Capsule Top Bar (LazyLoaded — 0 KB when inactive)
    LazyLoader {
        id: yozakuraBarLoader
        active: root.effectiveBarId === "yozakura"

        YozakuraBar {
            accentColor: root.themeAccent
            accentHi: root.themeAccentHi
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Theme 8: Saffron Recessed Top Crown Bar (LazyLoaded — 0 KB when inactive)
    LazyLoader {
        id: saffronBarLoader
        active: root.effectiveBarId === "saffron"

        SaffronBar {
            accentColor: root.themeAccent
            accentHi: root.themeAccentHi
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            unreadCount: notifyCenter.history.length
            dndActive: notifyCenter.dnd
            noPopupsActive: notifyCenter.noPopups
            caffeineActive: root.caffeineActive
            onToggleCaffeine: root.toggleCaffeine()
            focusLabel: focusPanel.barLabel
            focusRunning: focusPanel.running
            onToggleFocus: focusPanel.toggle()
            onToggleFocusRun: focusPanel.toggleRun()
            onToggleNotifications: notifyCenter.toggleDrawer()
            onToggleDnd: notifyCenter.toggleDnd()
            onToggleAudio: audioPanel.toggle()
            onToggleWifi: wifiPanel.toggle()
            onToggleClock: clockOverlay.toggle()
            onToggleMusic: {
                musicProc.running = false;
                musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
                musicProc.running = true;
            }
            onOpenThemePicker: root.openThemePicker()
            onToggleTheme: {
                switchThemeProc.running = false;
                switchThemeProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/theme-switch.sh\" --toggle"];
                switchThemeProc.running = true;
            }
            onOpenTrayMenu: function(item, ax) { trayMenu.openFor(item, ax); }
            onMediaHoverEnter: function(scr, ax, by) { barHoverCard.closeNow(); mediaPopup.enterBar(scr, ax, by); }
            onMediaHoverExit: mediaPopup.leaveBar()
            onWidgetHoverEnter: function(kind, scr, ax, ay, isSide) { mediaPopup.closeNow(); barHoverCard.enterItem(kind, scr, ax, ay, isSide); }
            onWidgetHoverExit: barHoverCard.leaveItem()
        }
    }

    // Hover Media Quick-Controls Dropdown (LazyLoaded = 0 KB idle RAM, shared across all 8 themes)
    MediaPopup {
        id: mediaPopup
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        bgColor: root.themeBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        onToggleMusic: {
            musicProc.running = false;
            musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
            musicProc.running = true;
        }
    }

    // Unified Bar Hover Dropdown (Calendar + Agenda · Speaker · Battery · Wi-Fi — 0 KB idle RAM)
    BarHoverCard {
        id: barHoverCard
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        blocked: wifiPanel.open || audioPanel.open || bluetoothPanel.open
        onHoveredOpened: mediaPopup.closeNow()
        onOpenWifiWithSsid: function(ssid) { wifiPanel.openForSsid(ssid); }
        onToggleTask: function(taskId) { focusPanel.toggleTaskById(taskId); }
        onFocusTask: function(taskId, mins) {
            barHoverCard.closeNow();
            focusPanel.startFocusForTask(taskId, mins);
        }
    }

    // Agenda background reminder + optional meeting Auto-DND + ICS URL sync
    property bool meetingDndOwned: false
    property string agendaRemBuf: ""

    IpcHandler {
        target: "agenda"

        function sync(): void {
            agendaSyncProc.running = false;
            agendaSyncProc.running = true;
        }

        function refresh(): void {
            barHoverCard.refreshAgenda();
        }
    }

    Process {
        id: agendaRemProc
        running: false
        command: ["sh", "-c", "python3 \"$HOME/.config/personal_scripts/agenda-fetch.py\" --check-reminders"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { root.agendaRemBuf += chunk; }
        }
        onExited: {
            var raw = root.agendaRemBuf.trim();
            root.agendaRemBuf = "";
            if (!raw) return;
            try {
                var st = JSON.parse(raw);
                if (st.autoDnd && st.inMeeting) {
                    if (!root.meetingDndOwned) {
                        root.meetingDndOwned = true;
                        notifyCenter.setDnd(true);
                    }
                } else if (root.meetingDndOwned) {
                    root.meetingDndOwned = false;
                    if (!(focusPanel.running && focusPanel.autoDnd && focusPanel.phase === "focus")) {
                        notifyCenter.setDnd(false);
                    }
                }
            } catch (e) {}
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            root.agendaRemBuf = "";
            agendaRemProc.running = false;
            agendaRemProc.running = true;
        }
    }

    Process {
        id: agendaSyncProc
        running: false
        command: ["sh", "-c", "python3 \"$HOME/.config/personal_scripts/agenda-fetch.py\" --sync-urls"]
        onExited: {
            if (barHoverCard.mounted && barHoverCard.mode === "clock")
                barHoverCard.refreshAgenda();
        }
    }

    Timer {
        interval: 900000
        running: true
        repeat: true
        onTriggered: {
            agendaSyncProc.running = false;
            agendaSyncProc.running = true;
        }
    }

    Timer {
        interval: 12000
        running: true
        repeat: false
        onTriggered: {
            agendaSyncProc.running = false;
            agendaSyncProc.running = true;
        }
    }

    IpcHandler {
        target: "media"

        function toggle(): void {
            mediaPopup.closeNow();
            mediaStudio.toggle();
        }

        function open(): void {
            mediaPopup.closeNow();
            mediaStudio.openStudio();
        }

        function close(): void {
            mediaStudio.close();
        }
    }

    // Dedicated Animated Music Visualizer Studio (SUPER + SHIFT + M — LazyLoaded = 0 KB idle RAM)
    MediaStudio {
        id: mediaStudio
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        bgColor: root.themeBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        onToggleMusic: {
            musicProc.running = false;
            musicProc.command = ["sh", "-c", "\"$HOME/.config/personal_scripts/music-scratchpad.sh\""];
            musicProc.running = true;
        }
    }

    // Native System Tray Context Menu (LazyLoaded = 0 KB idle RAM, shared across all 7 themes)
    TrayMenu {
        id: trayMenu
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        bgColor: root.themeBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        topMargin: root.themeOsdTop
    }

    IpcHandler {
        target: "audio"

        function toggle(): void {
            audioPanel.toggle();
        }

        function close(): void {
            audioPanel.close();
        }
    }

    // Native PipeWire Audio Popup (replaces pavucontrol — zero mic capture streams)
    AudioPanel {
        id: audioPanel
        themeId: root.activeThemeId
        isSideRail: root.effectiveBarId === "terracotta"
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        panelBg: root.themeBg
        cardBg: root.themeCardBg
        cardIdleBg: root.themeCardIdleBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius + 2
        topMargin: root.themeOsdTop
    }

    IpcHandler {
        target: "notify"

        function toggle(): void {
            notifyCenter.toggleDrawer();
        }

        function dnd(): void {
            notifyCenter.toggleDnd();
        }

        function noPopups(): void {
            notifyCenter.toggleNoPopups();
        }

        function clear(): void {
            notifyCenter.clearAll();
        }
    }

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            wallpaperPicker.toggle();
        }

        function random(): void {
            wallpaperPicker.toggle();
        }
    }

    IpcHandler {
        target: "power"

        function toggle(): void {
            powerMenu.toggle();
        }

        function picker(): void {
            root.openThemePicker(5);
        }

        function close(): void {
            powerMenu.close();
        }

        function setStyle(styleId: string): void {
            powerMenu.setStyleById(styleId);
        }
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): void {
            bluetoothPanel.toggle();
        }

        function close(): void {
            bluetoothPanel.close();
        }
    }

    IpcHandler {
        target: "wifi"

        function toggle(): void {
            wifiPanel.toggle();
        }

        function close(): void {
            wifiPanel.close();
        }
    }

    // Native NetworkManager Wi-Fi Popover (LazyLoaded = 0 KB idle RAM)
    WifiPanel {
        id: wifiPanel
        themeId: root.activeThemeId
        isSideRail: root.effectiveBarId === "terracotta"
        panelBg: root.themeBg
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        topMargin: root.themeOsdTop
        onOpened: barHoverCard.closeNow()
    }

    // Native BlueZ Bluetooth Popover (LazyLoaded = 0 KB idle RAM)
    BluetoothPanel {
        id: bluetoothPanel
        themeId: root.activeThemeId
        isSideRail: root.effectiveBarId === "terracotta"
        panelBg: root.themeBg
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        topMargin: root.themeOsdTop
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            clipboardPanel.toggle();
        }

        function close(): void {
            clipboardPanel.close();
        }
    }

    ClipboardPanel {
        id: clipboardPanel
        themeId: root.activeThemeId
        panelBg: root.themeBg
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Native Theme-Adaptive Application Launcher (SUPER + A — LazyLoaded = 0 KB idle RAM)
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            appLauncher.toggle("");
        }

        function mode(m: string): void {
            appLauncher.toggle(m);
        }

        function close(): void {
            appLauncher.close();
        }

        function syncWall(): void {
            appLauncher.syncWall();
        }
    }

    AppLauncher {
        id: appLauncher
        themeId: root.activeThemeId
        launcherStyle: root.launcherStyle
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentHi: root.themeAccentHi
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        fgDim: root.themeFgDim
        themeMark: root.themeMark
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Native QML File Chooser (xdg-desktop-portal FileChooser backend — LazyLoaded = 0 KB idle RAM)
    IpcHandler {
        target: "filechooser"

        function open(reqFile: string): void {
            fileChooserPanel.openFromRequest(reqFile);
        }

        function standalone(startDir: string): void {
            fileChooserPanel.openStandalone(startDir);
        }

        function cancel(reqId: string): void {
            fileChooserPanel.cancelRequest(reqId);
        }

        function ping(): string {
            return "ok";
        }
    }

    FileChooserPanel {
        id: fileChooserPanel
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Standalone Tileable QML File Manager (SUPER + ALT + E — LazyLoaded = 0 KB idle RAM)
    IpcHandler {
        target: "files"

        function toggle(startDir: string): void {
            fileManagerWindow.toggle(startDir);
        }

        function open(startDir: string): void {
            fileManagerWindow.openManager(startDir);
        }

        function close(): void {
            fileManagerWindow.close();
        }
    }

    FileManagerWindow {
        id: fileManagerWindow
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Productivity: Focus Hub (Pomodoro Timer + Persistent Task Manager — LazyLoaded = 0 KB idle)
    IpcHandler {
        target: "focus"

        function toggle(): void {
            focusPanel.toggle();
        }

        function toggleRun(): void {
            focusPanel.toggleRun();
        }

        function close(): void {
            focusPanel.close();
        }
    }

    FocusPanel {
        id: focusPanel
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        bgColor: root.themeBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
        onRequestDnd: function(enable) {
            notifyCenter.setDnd(enable);
        }
        onTasksChanged: {
            if (barHoverCard.mounted && barHoverCard.mode === "clock")
                barHoverCard.refreshAgenda();
        }
    }

    // Productivity: Studio Quick-Capture Notes (native floating/tileable window — LazyLoaded = 0 KB idle)
    IpcHandler {
        target: "notes"

        function toggle(): void {
            notesPanel.toggleFloat();
        }

        function toggleFloat(): void {
            notesPanel.toggleFloat();
        }

        function toggleTiled(): void {
            notesPanel.toggleTiled();
        }

        function close(): void {
            notesPanel.close();
        }
    }

    NotesPanel {
        id: notesPanel
        themeId: root.activeThemeId
        panelBg: root.themeBg
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Session Manager: Save/Restore Hyprland + Kitty + Vim Snapshots & Profiles (LazyLoaded = 0 KB idle)
    IpcHandler {
        target: "session"

        function toggle(): void {
            sessionPanel.toggle();
        }

        function open(): void {
            sessionPanel.openPanel();
        }

        function close(): void {
            sessionPanel.close();
        }

        function quickSave(): void {
            sessionPanel.quickSave();
        }
    }

    SessionPanel {
        id: sessionPanel
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    IpcHandler {
        target: "clock"

        function toggle(): void {
            clockOverlay.toggle();
        }

        function picker(): void {
            root.openThemePicker(4);
        }

        function close(): void {
            clockOverlay.close();
        }

        function setStyle(styleId: string): void {
            clockOverlay.setStyle(styleId);
        }
    }

    ClockOverlay {
        id: clockOverlay
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        borderColor: root.themeBorder
        onOpenStylePicker: root.openThemePicker(4)
    }

    IpcHandler {
        target: "capture"

        function toggle(): void {
            captureHud.toggle();
        }

        function close(): void {
            captureHud.close();
        }
    }

    CaptureHud {
        id: captureHud
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
    }

    IpcHandler {
        target: "calc"

        function toggle(): void {
            calcPanel.toggle();
        }

        function close(): void {
            calcPanel.close();
        }
    }

    CalculatorPanel {
        id: calcPanel
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
    }

    // Theme-Pigmented Tactile Volume / Brightness / Mic OSD (LazyLoaded = 0 KB idle RAM)
    OsdOverlay {
        id: osdOverlay
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
    }

    IpcHandler {
        target: "keybinds"

        function toggle(): void {
            keybindsPanel.toggle();
        }

        function close(): void {
            keybindsPanel.close();
        }
    }

    // Visual Live Keybindings Sheet (SUPER + / — LazyLoaded = 0 KB idle RAM)
    KeybindsPanel {
        id: keybindsPanel
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        bgColor: root.themeBg
        borderColor: root.themeBorder
    }

    // Bespoke Power Console (replaces wlogout; LazyLoaded = 0 KB idle RAM)
    PowerMenu {
        id: powerMenu
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        bgColor: root.themeBg
        cardBg: root.themeCardBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Coverflow Wallpaper Picker (LazyLoaded inside WallpaperPicker = 0 KB RAM when closed)
    WallpaperPicker {
        id: wallpaperPicker
        themeId: root.activeThemeId
        themeCatalog: root.themeCatalog
        accentColor: root.themeAccent
        accentAlt: root.themeAccentAlt
        accentAura: root.themeAccentAura
        fgOnAccent: root.themeFgOnAccent
        bgColor: root.themeBg
        borderColor: root.themeBorder
        panelRadius: root.themeRadius
    }

    // Unified Notification Center & Toasts across ALL themes
    NotifyCenter {
        id: notifyCenter
        themeId: root.activeThemeId
        accentColor: root.themeAccent
        fgOnAccent: root.themeFgOnAccent
        surfaceBg: root.themeSurfaceBg
        tonalBg: root.themeTonalBg
        fgPrimary: root.themeFgPrimary
        fgMuted: root.themeFgMuted
        panelRadius: root.themeRadius + 2
        topMargin: root.themeOsdTop
    }

    LazyLoader {
        active: root.open

        PanelWindow {
            id: overlay

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-switcher"
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            readonly property int cardW: 340
            readonly property int cardH: 236
            readonly property int cardGap: 18
            readonly property int padX: 28
            readonly property int padY: 24
            readonly property int maxVisible: Math.min(root.items.length, 4)

            implicitWidth: Math.min(screen.width - 72, maxVisible * cardW + Math.max(0, maxVisible - 1) * cardGap + padX * 2)
            implicitHeight: cardH + padY * 2 + 26

            Item {
                id: rootAnim
                anchors.fill: parent
                opacity: 0.85
                scale: 0.96

                Component.onCompleted: {
                    opacity = 1;
                    scale = 1.0;
                }

                Behavior on opacity {
                    NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }

                // Pitch-black live window switcher deck with surgical theme accent
                Rectangle {
                    id: deck
                    readonly property bool isSumi: root.activeThemeId === "sumi-ink"
                    readonly property int deckR: isSumi ? 4 : 10
                    readonly property int cardR: isSumi ? 3 : 8
                    readonly property int innerR: isSumi ? 2 : 6

                    anchors.fill: parent
                    radius: deckR
                    color: "#F0040406"
                    border.width: 1
                    border.color: "#1AFFFFFF"

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: deck.deckR
                        anchors.rightMargin: deck.deckR
                        height: 1
                        color: "#18FFFFFF"
                        z: 2
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: overlay.padX
                        anchors.rightMargin: overlay.padX
                        anchors.topMargin: overlay.padY
                        anchors.bottomMargin: 16
                        spacing: 14

                        ListView {
                            id: carousel
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            orientation: ListView.Horizontal
                            spacing: overlay.cardGap
                            clip: true
                            interactive: false
                            model: root.items
                            currentIndex: root.currentIndex
                            highlightMoveDuration: 180
                            highlightMoveVelocity: -1
                            highlightRangeMode: root.items.length > 4 ? ListView.ApplyRange : ListView.NoHighlightRange
                            preferredHighlightBegin: (width - overlay.cardW) / 2
                            preferredHighlightEnd: (width + overlay.cardW) / 2

                            delegate: Item {
                                id: cardSlot
                                width: overlay.cardW
                                height: overlay.cardH

                                readonly property bool selected: index === root.currentIndex
                                z: selected ? 10 : 1

                                Item {
                                    id: cardScale
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    scale: cardSlot.selected ? 1.03 : 0.94
                                    opacity: cardSlot.selected ? 1.0 : 0.56

                                    Behavior on scale {
                                        NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on opacity {
                                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: deck.cardR
                                        color: cardSlot.selected ? "#FF0A0A0E" : "#CC060608"
                                        border.width: cardSlot.selected ? 2 : 1
                                        border.color: cardSlot.selected ? root.themeAccent : "#16FFFFFF"

                                        Behavior on border.color {
                                            ColorAnimation { duration: 140 }
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 8

                                            // Rounded live window preview
                                            ClippingRectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: deck.innerR
                                                color: "#FF050507"

                                                ScreencopyView {
                                                    id: preview
                                                    anchors.centerIn: parent
                                                    live: true
                                                    captureSource: modelData.wayland
                                                    constraintSize: Qt.size(parent.width, parent.height)
                                                    width: {
                                                        if (sourceSize.width <= 0 || sourceSize.height <= 0)
                                                            return parent.width;
                                                        var r = Math.min(parent.width / sourceSize.width, parent.height / sourceSize.height);
                                                        return Math.round(sourceSize.width * r);
                                                    }
                                                    height: {
                                                        if (sourceSize.width <= 0 || sourceSize.height <= 0)
                                                            return parent.height;
                                                        var r = Math.min(parent.width / sourceSize.width, parent.height / sourceSize.height);
                                                        return Math.round(sourceSize.height * r);
                                                    }
                                                }

                                                // Subtle dark bottom vignette for readability
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.bottom: parent.bottom
                                                    height: 44
                                                    gradient: Gradient {
                                                        GradientStop { position: 0.0; color: "transparent" }
                                                        GradientStop { position: 1.0; color: "#CC050507" }
                                                    }
                                                }

                                                // Floating workspace pill (top-left)
                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.margins: 8
                                                    radius: 5
                                                    color: cardSlot.selected ? root.themeAccentPill : "#B807070A"
                                                    border.width: cardSlot.selected ? 0 : 1
                                                    border.color: "#24FFFFFF"
                                                    implicitWidth: wsText.implicitWidth + 14
                                                    implicitHeight: 22

                                                    Text {
                                                        id: wsText
                                                        anchors.centerIn: parent
                                                        text: (modelData.wsId < 10 ? "0" : "") + modelData.wsName
                                                        color: cardSlot.selected ? root.themeFgOnAccent : "#d4cfc7"
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                    }
                                                }

                                                // Fallback center icon if frame not ready yet
                                                IconImage {
                                                    anchors.centerIn: parent
                                                    visible: !preview.hasContent && modelData.iconUrl !== ""
                                                    source: modelData.iconUrl
                                                    implicitSize: 42
                                                    mipmap: true
                                                }
                                            }

                                            // Bottom metadata bar: app icon + title + class
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Layout.leftMargin: 4
                                                Layout.rightMargin: 4
                                                spacing: 9

                                                IconImage {
                                                    visible: modelData.iconUrl !== ""
                                                    source: modelData.iconUrl
                                                    implicitSize: 20
                                                    mipmap: true
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.title
                                                        color: cardSlot.selected ? "#f2ede6" : "#9c9690"
                                                        font.family: "Inter"
                                                        font.pixelSize: 12
                                                        font.bold: cardSlot.selected
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        visible: modelData.appClass !== ""
                                                        text: modelData.appClass
                                                        color: cardSlot.selected ? "#8a8580" : "#5a5652"
                                                        font.family: "Inter"
                                                        font.pixelSize: 10
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.currentIndex = index;
                                                root.commit();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Minimal indicator dots (no cluttered text footer)
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Repeater {
                                model: root.items.length
                                delegate: Rectangle {
                                    readonly property bool active: index === root.currentIndex
                                    width: active ? 22 : 6
                                    height: 5
                                    radius: 3
                                    color: active ? root.themeAccent : "#30FFFFFF"

                                    Behavior on width {
                                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on color {
                                        ColorAnimation { duration: 140 }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Visual 6-Deck Style Picker (Theme · Bar · Launcher · Lock | Clock · Power — LazyLoaded = 0 KB RAM when closed)
    LazyLoader {
        active: root.pickerOpen

        StyleDeckPicker {
            activeThemeId: root.activeThemeId
            barStyle: root.barStyle
            launcherStyle: root.launcherStyle
            lockStyle: root.lockStyle
            clockStyle: clockOverlay.clockStyle
            powerStyle: powerMenu.activeStyle
            accentColor: root.themeAccent
            fgOnAccent: root.themeFgOnAccent
            surfaceBg: root.themeSurfaceBg
            tonalBg: root.themeTonalBg
            fgPrimary: root.themeFgPrimary
            fgMuted: root.themeFgMuted
            fgDim: root.themeFgDim
            themeMark: root.themeMark
            themeCatalog: root.themeCatalog
            themeWallpapers: root.themeWallpapers
            themeWallRev: root.themeWallRev
            activeTab: root.pickerTab
            onCloseRequested: root.pickerOpen = false
            onSelectTheme: function(tid) { root.selectThemeById(tid); }
            onSelectBar: function(sid) { root.setBarStyle(sid, true); }
            onSelectLauncher: function(sid) { root.setLauncherStyle(sid, true); }
            onSelectLock: function(sid) { root.setLockStyle(sid, true); }
            onSelectClock: function(sid) { clockOverlay.setStyle(sid); root.pickerOpen = false; }
            onSelectPower: function(sid) { powerMenu.setStyleById(sid); root.pickerOpen = false; }
        }
    }

    // Quiet post-overlay GC (fires 1.8s after heavy overlays close, never mid-animation)
    Timer {
        id: idleGcTimer
        interval: 1800
        repeat: false
        onTriggered: gc()
    }

    onPickerOpenChanged: if (!pickerOpen) idleGcTimer.restart()
    onTransitionActiveChanged: if (!transitionActive) idleGcTimer.restart()

    Connections { target: wallpaperPicker; function onOpenChanged() { if (!wallpaperPicker.open) idleGcTimer.restart(); } }
    Connections { target: mediaStudio; function onOpenChanged() { if (!mediaStudio.open) idleGcTimer.restart(); } }
    Connections { target: appLauncher; function onOpenChanged() { if (!appLauncher.open) idleGcTimer.restart(); } }
    Connections { target: fileManagerWindow; function onOpenChanged() { if (!fileManagerWindow.open) idleGcTimer.restart(); } }
    Connections { target: fileChooserPanel; function onOpenChanged() { if (!fileChooserPanel.open) idleGcTimer.restart(); } }

    // Clean Opaque Matte Theme Transition Overlay (LazyLoaded = 0 KB RAM when idle)
    LazyLoader {
        active: root.transitionActive

        ThemeTransition {
            style: root.transitionStyle
            mark: root.transitionMark
            themeName: root.transitionThemeName
            accentColor: root.transitionAccent
            veilColor: root.transitionVeil
            textColor: root.transitionText
            onPeakReached: {
                root.pickerOpen = false;
                if (root.pendingThemeId !== "") {
                    root.applyThemePreset(root.pendingThemeId);
                }
            }
            onFinished: {
                root.pickerOpen = false;
                root.transitionActive = false;
            }
        }
    }
}
