import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts

Item {
    id: tc

    property var barState: null
    property int unreadCount: 0
    property bool dndActive: false
    property bool noPopupsActive: false
    property bool caffeineActive: false
    property string focusLabel: ""
    property bool focusRunning: false

    signal toggleLauncher()
    signal togglePower()
    signal toggleBluetooth()
    signal toggleNotifications()
    signal toggleDnd()
    signal toggleCaffeine()
    signal toggleFocus()
    signal toggleFocusRun()
    signal toggleAudio()
    signal toggleWifi()
    signal toggleClock()
    signal toggleMusic()
    signal openThemePicker()
    signal toggleTheme()
    signal openTrayMenu(var trayItem, int anchorX, int anchorY)
    signal mediaHoverEnter(var targetScreen, int anchorX, int barBottomY, bool isSide)
    signal mediaHoverExit()
    signal widgetHoverEnter(string kind, var targetScreen, int anchorX, int anchorY, bool isSide)
    signal widgetHoverExit()
    signal pinWidget(string kind, var targetScreen, int anchorX, int anchorY, bool isSide)


    property color accentColor: "#e05a33"
    property color accentHi: "#e6c296"
    property color fgOnAccent: "#0a0807"
    property color surfaceBg: "#0a0807"
    property color tonalBg: "#1a1411"
    property color fgPrimary: "#f5ede4"
    property color fgMuted: "#bfaea0"
    property color fgDim: "#75665b"
    property string themeMark: "陶"

    function aTint(alpha) { return Qt.rgba(tc.accentColor.r, tc.accentColor.g, tc.accentColor.b, alpha); }
    function hiTint(alpha) { return Qt.rgba(tc.accentHi.r, tc.accentHi.g, tc.accentHi.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(tc.fgPrimary.r, tc.fgPrimary.g, tc.fgPrimary.b, alpha); }
    function bgTint(alpha) { return "#000000"; }

    property bool barVisible: true

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: barState ? barState.sink : Pipewire.defaultAudioSink
    readonly property int volPct: barState ? barState.volPct : ((sink && sink.audio) ? Math.round(sink.audio.volume * 100) : 0)
    readonly property bool volMuted: barState ? barState.volMuted : ((sink && sink.audio) ? sink.audio.muted : false)

    readonly property var bat: barState ? barState.bat : UPower.displayDevice
    readonly property int batPct: barState ? barState.batPct : ((bat && bat.ready) ? Math.round(bat.percentage * 100) : -1)
    readonly property bool batCharging: barState ? barState.batCharging : ((bat && bat.ready) ? !UPower.onBattery : false)
    readonly property bool batPlugged: barState ? barState.batPlugged : (batCharging && batPct >= 98)
    readonly property bool btPowered: barState ? barState.btPowered : false
    readonly property int btConnectedCount: barState ? barState.btConnectedCount : 0
    readonly property string btIcon: barState ? barState.btIcon : "󰂯"

    readonly property var netInfo: {
        var devs = Networking.devices ? Networking.devices.values : [];
        var wifiDev = null;
        for (var i = 0; i < devs.length; i++) {
            var d = devs[i];
            if (!d) continue;
            if (d.type === DeviceType.Wired && d.connected)
                return { icon: "󰈀", connected: true };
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
            var ic = pct >= 75 ? "󰤨" : (pct >= 50 ? "󰤥" : (pct >= 25 ? "󰤢" : "󰤟"));
            return { icon: ic, connected: true };
        }
        return { icon: "󰤭", connected: false };
    }

    function activePlayer() {
        var list = Mpris.players ? Mpris.players.values : [];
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

    function volIcon() {
        if (volMuted || volPct === 0) return "󰖁";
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

    function toggleBar() { barVisible = !barVisible; }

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

    function normalizeAddr(addr) {
        if (!addr) return "";
        return addr.startsWith("0x") ? addr : ("0x" + addr);
    }

    function execSh(cmd) {
        runProc.running = false;
        runProc.command = ["sh", "-c", cmd];
        runProc.running = true;
    }

    function focusWindow(addr) {
        var a = normalizeAddr(addr);
        if (!a) return;
        execSh("hyprctl eval \"hl.dispatch(hl.dsp.focus({ window = 'address:" + a + "' }))\"");
    }

    function closeWindow(addr) {
        var a = normalizeAddr(addr);
        if (!a) return;
        execSh("hyprctl eval \"hl.dispatch(hl.dsp.window.close('address:" + a + "'))\"");
    }

    function fullscreenWindow(addr) {
        var a = normalizeAddr(addr);
        if (!a) return;
        execSh("hyprctl eval \"hl.dispatch(hl.dsp.focus({ window = 'address:" + a + "' })); hl.dispatch(hl.dsp.window.fullscreen(0))\"");
    }

    property var iconCache: ({})

    function resolveIcon(cls) {
        var raw = (cls || "").trim();
        if (!raw) return "";
        if (tc.iconCache[raw] !== undefined) return tc.iconCache[raw];
        var key = raw;
        raw = /^(kitty-ws-.+|kitty-session.*|floating-kitty|bluetui-window|nmtui-window|tty-clock-window)$/i.test(raw) ? "kitty" : raw;
        var low = raw.toLowerCase();
        var map = {
            "kitty": "kitty",
            "floating-kitty": "kitty",
            "zen": "zen-browser",
            "zen-browser": "zen-browser",
            "firefox": "firefox",
            "discord": "discord",
            "vesktop": "vesktop",
            "code": "visual-studio-code",
            "code-oss": "visual-studio-code",
            "antigravity": "antigravity",
            "thunar": "org.xfce.thunar",
            "org.kde.dolphin": "org.kde.dolphin",
            "sioyek": "sioyek",
            "spotify": "spotify",
            "steam": "steam",
            "obsidian": "obsidian",
            "gimp": "gimp",
            "blender": "blender",
            "vlc": "vlc",
            "mpv": "mpv",
            "com.obsproject.studio": "com.obsproject.Studio"
        };
        var candidates = [];
        if (map[low]) candidates.push(map[low]);
        candidates.push(low, raw);
        var entry = DesktopEntries.heuristicLookup(raw);
        if (entry && entry.icon) candidates.push(entry.icon);
        var resolved = "";
        for (var i = 0; i < candidates.length; i++) {
            var p = Quickshell.iconPath(candidates[i], true);
            if (p && p !== "") { resolved = p; break; }
        }
        tc.iconCache[key] = resolved;
        return resolved;
    }

    function resolvedTrayIcon(item) {
        if (!item) return "";
        if (item.icon && item.icon !== "") return item.icon;
        var id = (item.id || "").toLowerCase();
        if (id !== "") {
            var p = Quickshell.iconPath(id, true);
            if (p && p !== "") return p;
        }
        return "";
    }

    function trayFallbackGlyph(item) {
        if (!item) return "•";
        var label = (item.title || item.tooltipTitle || item.id || "").trim();
        return label.length > 0 ? label.charAt(0).toUpperCase() : "•";
    }

    SystemClock {
        id: tcClock
        enabled: tc.barVisible
        precision: SystemClock.Minutes
    }
    readonly property date now: tcClock.date || new Date()

    function pad2(n) { return n < 10 ? "0" + n : String(n); }
    function formatHours() { return pad2(now.getHours()); }
    function formatMinutes() { return pad2(now.getMinutes()); }
    function formatDayNum() { return pad2(now.getDate()); }
    function formatMonthShort() {
        var mos = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        return mos[now.getMonth()];
    }

    Process { id: runProc; running: false }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { Hyprland.refreshToplevels(); }
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }

    LazyLoader {
        active: tc.barVisible

        Variants {
            model: Quickshell.screens

            delegate: Component {
                PanelWindow {
                    id: tcWin
                    required property var modelData
                    screen: modelData
                    readonly property var hyprMon: Hyprland.monitorFor(modelData)
                    readonly property bool screenFullscreen: !!(hyprMon && hyprMon.activeWorkspace && hyprMon.activeWorkspace.hasFullscreen)

                    WlrLayershell.namespace: "quickshell-bar"
                    WlrLayershell.layer: WlrLayer.Top
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    visible: !screenFullscreen
                    exclusionMode: ExclusionMode.Auto

                anchors {
                    left: true
                    top: true
                    bottom: true
                }
                margins {
                    left: 10
                    top: 10
                    bottom: 10
                    right: 0
                }
                implicitWidth: 46
                color: "transparent"

                // ── LEFT VERTICAL VOLCANIC OBSIDIAN STUDIO RAIL ──
                Rectangle {
                    id: tcRail
                    anchors.fill: parent
                    radius: 10
                    color: tc.bgTint(0.949)
                    border.width: 1
                    border.color: tc.fgTint(0.102)
                    clip: true

                    // Top molten terracotta architectural crown notch
                    Rectangle {
                        anchors.top: parent.top
                        anchors.topMargin: 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 20
                        height: 2
                        radius: 1
                        color: tc.accentColor
                    }

                    // Bottom warm sand balance notch
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 14
                        height: 2
                        radius: 1
                        color: tc.hiTint(0.333)
                    }

                    // ── TOP GROUP: Molten 陶 Seal · Vertical Live Open App Icons ──
                    Column {
                        id: tcTopCol
                        readonly property var winList: tc.validWindows()
                        anchors.top: parent.top
                        anchors.topMargin: 9
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 7

                        // Molten Kiln Launcher Seal
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: 32
                            radius: 8
                            color: tcLaunchMa.containsMouse ? tc.accentColor : tc.aTint(0.122)
                            border.width: 1
                            border.color: tcLaunchMa.containsMouse ? tc.accentHi : tc.aTint(0.267)
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Text {
                                anchors.centerIn: parent
                                text: "✦"
                                color: tcLaunchMa.containsMouse ? tc.fgOnAccent : tc.accentHi
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                            }

                            MouseArea {
                                id: tcLaunchMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) tc.togglePower();
                                    else if (ev.button === Qt.MiddleButton) tc.openThemePicker();
                                    else tc.toggleLauncher();
                                }
                            }
                        }

                        Rectangle {
                            visible: tcTopCol.winList.length > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 18
                            height: 1
                            color: tc.fgTint(0.118)
                        }

                        // Vertical Live App Taskbar (Left: focus · Mid: close · Right: fullscreen)
                        Item {
                            visible: tcTopCol.winList.length > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34
                            height: Math.max(0, Math.min(tcWinStack.implicitHeight, tcCenterCol.y - 62))
                            clip: true

                            Column {
                                id: tcWinStack
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 4

                                Repeater {
                                    model: tcTopCol.winList

                                    delegate: Item {
                                        id: tcApp
                                        required property var modelData
                                        readonly property var ipcObj: modelData ? (modelData.lastIpcObject || {}) : {}
                                        readonly property string cls: ipcObj.class || ipcObj.initialClass || ((modelData && modelData.wayland) ? (modelData.wayland.appId || "") : "")
                                        readonly property string ico: tc.resolveIcon(cls)
                                        readonly property bool focused: modelData ? modelData.activated : false
                                        readonly property int wsId: (modelData && modelData.workspace) ? modelData.workspace.id : 0
                                        readonly property string fallbackChar: cls.length > 0 ? cls.charAt(0).toUpperCase() : "•"

                                        width: 32
                                        height: 30

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 7
                                            color: tcApp.focused ? tc.aTint(0.133) : (tcAppMa.containsMouse ? tc.fgTint(0.078) : "transparent")
                                            border.width: tcApp.focused ? 1 : 0
                                            border.color: tc.aTint(0.267)
                                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                                            // Glowing left molten ember pillar on active app
                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.leftMargin: 2
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 3
                                                height: tcApp.focused ? 16 : 0
                                                radius: 1.5
                                                color: tc.accentColor
                                                Behavior on height { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo } }
                                            }

                                            IconImage {
                                                id: tcAppImg
                                                anchors.centerIn: parent
                                                anchors.horizontalCenterOffset: tcApp.focused ? 2 : 0
                                                visible: tcApp.ico !== "" && status === Image.Ready
                                                source: tcApp.ico
                                                implicitSize: 18
                                                opacity: tcApp.focused ? 1.0 : (tcAppMa.containsMouse ? 0.96 : 0.62)
                                                mipmap: true
                                                Behavior on opacity { NumberAnimation { duration: Motion.mid } }
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                anchors.horizontalCenterOffset: tcApp.focused ? 2 : 0
                                                visible: !tcAppImg.visible
                                                text: tcApp.fallbackChar
                                                color: tcApp.focused ? tc.accentHi : tc.fgMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 12
                                                font.bold: true
                                            }

                                            Rectangle {
                                                visible: tcApp.wsId > 0
                                                anchors.bottom: parent.bottom
                                                anchors.right: parent.right
                                                width: tcApp.wsId >= 10 ? 15 : 12
                                                height: 12
                                                radius: 3
                                                color: "#EB040406"
                                                border.width: 1
                                                border.color: tcApp.focused ? tc.accentColor : "#26FFFFFF"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(tcApp.wsId)
                                                    color: tcApp.focused ? tc.accentColor : tc.fgPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: tcAppMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: function(ev) {
                                                    if (!tcApp.modelData) return;
                                                    if (ev.button === Qt.MiddleButton) tc.closeWindow(tcApp.modelData.address);
                                                    else if (ev.button === Qt.RightButton) tc.fullscreenWindow(tcApp.modelData.address);
                                                    else tc.focusWindow(tcApp.modelData.address);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── CENTER GROUP: Sculpted Stacked HH / MM Clock · Date · Live Media Orb ──
                    Column {
                        id: tcCenterCol
                        anchors.centerIn: parent
                        spacing: 8

                        // Stacked Vertical Architectural Clock Plaque
                        Rectangle {
                            id: tcClockPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34
                            height: 68
                            radius: 8
                            color: tcClockMa.containsMouse ? tc.aTint(0.11) : "#0c0c0c"
                            border.width: 1
                            border.color: tcClockMa.containsMouse ? tc.aTint(0.333) : tc.fgTint(0.102)
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.formatHours()
                                    color: tc.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    font.bold: true
                                }

                                // Molten Terracotta Horizon Divider
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 16
                                    height: 2
                                    radius: 1
                                    color: tc.accentColor
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.formatMinutes()
                                    color: tc.accentHi
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: tcClockMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = tcClockPill.mapToItem(null, 0, Math.round(tcClockPill.height / 2));
                                    tc.widgetHoverEnter("clock", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 120), true);
                                }
                                onExited: tc.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) {
                                        tc.toggleClock();
                                    } else {
                                        var p = tcClockPill.mapToItem(null, 0, Math.round(tcClockPill.height / 2));
                                        tc.pinWidget("clock", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 120), true);
                                    }
                                }
                            }
                        }

                        // Compact Stacked Date (13 / DEC)
                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 0

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: tc.formatDayNum()
                                color: tc.fgMuted
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: tc.formatMonthShort()
                                color: tc.fgDim
                                font.family: "Inter"
                                font.pixelSize: 9
                                font.letterSpacing: 0.6
                            }
                        }

                        // Live Media Orb (auto-hides when silent)
                        Rectangle {
                            id: tcMediaOrb
                            readonly property var pl: tc.activePlayer()
                            readonly property bool active: pl !== null && (pl.trackTitle || "") !== ""
                            visible: active
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: 32
                            radius: 8
                            color: tcMediaMa.containsMouse ? tc.aTint(0.18) : ((pl && pl.isPlaying) ? tc.aTint(0.11) : "#0c0c0c")
                            border.width: 1
                            border.color: (pl && pl.isPlaying) ? tc.aTint(0.333) : tc.fgTint(0.102)
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Text {
                                anchors.centerIn: parent
                                text: (tcMediaOrb.pl && tcMediaOrb.pl.isPlaying) ? "󰎈" : "󰏤"
                                color: (tcMediaOrb.pl && tcMediaOrb.pl.isPlaying) ? tc.accentColor : tc.fgDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                            }

                            MouseArea {
                                id: tcMediaMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    if (!tcMediaOrb.active) return;
                                    var p = tcMediaOrb.mapToItem(null, 0, Math.round(tcMediaOrb.height / 2));
                                    var targetY = Math.max(18, Math.min(tcWin.height - 260, Math.round(p.y)));
                                    tc.mediaHoverEnter(tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, targetY, true);
                                }
                                onExited: tc.mediaHoverExit()
                                onClicked: function(ev) {
                                    var pl = tcMediaOrb.pl;
                                    if (ev.button === Qt.RightButton) { if (pl) pl.next(); }
                                    else if (ev.button === Qt.MiddleButton) { if (pl) pl.togglePlaying(); }
                                    else tc.toggleMusic();
                                }
                            }
                        }
                    }

                    // ── BOTTOM GROUP: Pomodoro · Vertical Tray · Telemetry · 陶 · Bell ──
                    Column {
                        id: tcBottomCol
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 9
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 5

                        // Live Pomodoro Vertical Badge
                        Rectangle {
                            visible: tc.focusLabel !== ""
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34
                            height: 36
                            radius: 7
                            color: tc.focusRunning ? tc.accentColor : tc.aTint(0.118)

                            Column {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "󰔟"
                                    color: tc.focusRunning ? tc.fgOnAccent : tc.accentHi
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.focusLabel
                                    color: tc.focusRunning ? tc.fgOnAccent : tc.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) tc.toggleFocusRun();
                                    else tc.toggleFocus();
                                }
                            }
                        }

                        // Native Vertical System Tray Column
                        Column {
                            readonly property int trayCount: SystemTray.items ? SystemTray.items.values.length : 0
                            visible: trayCount > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3

                            Repeater {
                                model: SystemTray.items ? SystemTray.items.values : []

                                delegate: Rectangle {
                                    id: tcTrayBtn
                                    required property var modelData
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 28
                                    height: 26
                                    radius: 6
                                    color: tcTrayMa.pressed ? tc.aTint(0.18) : (tcTrayMa.containsMouse ? tc.aTint(0.11) : "transparent")
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                                    readonly property string icoSrc: tc.resolvedTrayIcon(modelData)

                                    IconImage {
                                        id: tcTrayImg
                                        anchors.centerIn: parent
                                        source: tcTrayBtn.icoSrc
                                        implicitSize: 15
                                        mipmap: true
                                        visible: tcTrayBtn.icoSrc !== "" && status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !tcTrayImg.visible
                                        text: tc.trayFallbackGlyph(tcTrayBtn.modelData)
                                        color: tcTrayMa.containsMouse ? tc.accentHi : tc.fgMuted
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: tcTrayMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(ev) {
                                            var it = tcTrayBtn.modelData;
                                            if (!it) return;
                                            var pt = tcTrayBtn.mapToItem(null, tcTrayBtn.width, Math.round(tcTrayBtn.height / 2));
                                            var menuAnchorX = tcWin.margins.left + tcWin.implicitWidth;
                                            var menuAnchorY = tcWin.margins.top + Math.round(pt.y);
                                            if (ev.button === Qt.RightButton) tc.openTrayMenu(it, menuAnchorX, menuAnchorY);
                                            else if (ev.button === Qt.MiddleButton) it.secondaryActivate();
                                            else {
                                                if (it.onlyMenu && it.hasMenu) tc.openTrayMenu(it, menuAnchorX, menuAnchorY);
                                                else it.activate();
                                            }
                                        }
                                        onWheel: function(w) {
                                            if (tcTrayBtn.modelData) tcTrayBtn.modelData.scroll(w.angleDelta.y, false);
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 18
                                height: 1
                                color: tc.fgTint(0.118)
                            }
                        }

                        // Volume Module (Icon + Pct + Molten Level Bar)
                        Rectangle {
                            id: tcVolPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34
                            height: 38
                            radius: 7
                            color: tcVolMa.containsMouse ? tc.aTint(0.11) : "#0c0c0c"
                            border.width: 1
                            border.color: tcVolMa.containsMouse ? tc.aTint(0.267) : tc.fgTint(0.078)

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.volIcon()
                                    color: tc.volMuted ? "#e04840" : tc.accentHi
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.volMuted ? "M" : String(tc.volPct)
                                    color: tc.volMuted ? "#e04840" : tc.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                }

                                // Micro Molten Level Bar
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 22
                                    height: 2
                                    radius: 1
                                    color: tc.fgTint(0.133)

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: tc.volMuted ? 0 : Math.min(parent.width, Math.round(parent.width * Math.min(100, tc.volPct) / 100))
                                        radius: 1
                                        color: tc.accentColor
                                    }
                                }
                            }

                            MouseArea {
                                id: tcVolMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = tcVolPill.mapToItem(null, 0, Math.round(tcVolPill.height / 2));
                                    tc.widgetHoverEnter("audio", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 100), true);
                                }
                                onExited: tc.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.MiddleButton || ev.button === Qt.RightButton) tc.toggleMute();
                                    else tc.toggleAudio();
                                }
                                onWheel: function(w) {
                                    tc.setVolumeFraction((tc.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                }
                            }
                        }

                        // Bluetooth
                        Rectangle {
                            id: tcBtPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: 24
                            radius: 7
                            color: tcBtMa.containsMouse ? tc.aTint(0.11) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: tc.btIcon
                                color: tc.btConnectedCount > 0 ? tc.accentColor : (tc.btPowered ? tc.fgMuted : tc.fgDim)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                            }

                            MouseArea {
                                id: tcBtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = tcBtPill.mapToItem(null, 0, Math.round(tcBtPill.height / 2));
                                    tc.widgetHoverEnter("bluetooth", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 90), true);
                                }
                                onExited: tc.widgetHoverExit()
                                onClicked: tc.toggleBluetooth()
                            }
                        }

                        // Network
                        Rectangle {
                            id: tcNetPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: 26
                            radius: 7
                            color: tcNetMa.containsMouse ? tc.aTint(0.11) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: tc.netInfo.icon
                                color: tc.netInfo.connected ? tc.fgMuted : tc.fgDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                            }

                            MouseArea {
                                id: tcNetMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = tcNetPill.mapToItem(null, 0, Math.round(tcNetPill.height / 2));
                                    tc.widgetHoverEnter("wifi", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 90), true);
                                }
                                onExited: tc.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) tc.execSh("nm-connection-editor");
                                    else tc.toggleWifi();
                                }
                            }
                        }

                        // Battery
                        Rectangle {
                            id: tcBatPill
                            readonly property bool crit: !tc.batCharging && tc.batPct >= 0 && tc.batPct <= 12
                            readonly property bool warn: !tc.batCharging && tc.batPct > 12 && tc.batPct <= 25
                            visible: tc.batPct >= 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 34
                            height: 34
                            radius: 7
                            color: crit ? "#e04840" : (tcBatMa.containsMouse ? tc.aTint(0.11) : "#0c0c0c")
                            border.width: crit ? 0 : 1
                            border.color: tcBatMa.containsMouse ? tc.aTint(0.267) : tc.fgTint(0.078)

                            Column {
                                anchors.centerIn: parent
                                spacing: 1

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.batIcon()
                                    color: tcBatPill.crit ? tc.fgOnAccent : (tc.batCharging ? "#8db876" : (tcBatPill.warn ? tc.accentHi : tc.fgMuted))
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: String(tc.batPct)
                                    color: tcBatPill.crit ? tc.fgOnAccent : (tc.batCharging ? "#8db876" : (tcBatPill.warn ? tc.accentHi : tc.fgPrimary))
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: tcBatMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = tcBatPill.mapToItem(null, 0, Math.round(tcBatPill.height / 2));
                                    tc.widgetHoverEnter("battery", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 110), true);
                                }
                                onExited: tc.widgetHoverExit()
                                onClicked: {
                                    var p = tcBatPill.mapToItem(null, 0, Math.round(tcBatPill.height / 2));
                                    tc.pinWidget("battery", tcWin.modelData, tcWin.margins.left + tcWin.implicitWidth, Math.max(12, Math.round(p.y) - 110), true);
                                }
                            }
                        }

                        // Caffeine
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: 26
                            radius: 7
                            color: tc.caffeineActive ? tc.aTint(0.141) : (tcCafMa.containsMouse ? tc.aTint(0.11) : "transparent")
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Text {
                                anchors.centerIn: parent
                                text: tc.caffeineActive ? "󰅶" : "󰛊"
                                color: tc.caffeineActive ? tc.accentColor : (tcCafMa.containsMouse ? tc.fgPrimary : tc.fgDim)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                            }

                            MouseArea {
                                id: tcCafMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tc.toggleCaffeine()
                            }
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 18
                            height: 1
                            color: tc.fgTint(0.118)
                        }

                        // Theme Switcher Mark 陶
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: 26
                            radius: 7
                            color: tcThemeMa.containsMouse ? tc.accentColor : "transparent"
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Text {
                                anchors.centerIn: parent
                                text: tc.themeMark
                                color: tcThemeMa.containsMouse ? tc.fgOnAccent : tc.accentColor
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: tcThemeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) tc.toggleTheme();
                                    else tc.openThemePicker();
                                }
                            }
                        }

                        // Notification Bell
                        Rectangle {
                            id: tcBell
                            readonly property bool hasUnread: !tc.dndActive && tc.unreadCount > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 32
                            height: hasUnread ? 36 : 30
                            radius: 8
                            color: hasUnread ? tc.accentColor : (tcBellMa.containsMouse ? tc.aTint(0.118) : "#0c0c0c")
                            border.width: hasUnread ? 0 : 1
                            border.color: tc.fgTint(0.102)
                            Behavior on color { ColorAnimation { duration: Motion.fast } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tc.dndActive ? "󰂛" : (tc.noPopupsActive ? "󰂟" : (tc.unreadCount > 0 ? "󱅫" : "󰂚"))
                                    color: tcBell.hasUnread ? tc.fgOnAccent : (tc.dndActive ? tc.fgDim : tc.fgPrimary)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: tcBell.hasUnread
                                    text: String(tc.unreadCount)
                                    color: tc.fgOnAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: tcBellMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) tc.toggleDnd();
                                    else tc.toggleNotifications();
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
