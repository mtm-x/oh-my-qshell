import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Item {
    id: sb

    property int unreadCount: 0
    property bool dndActive: false
    property bool noPopupsActive: false
    property bool caffeineActive: false
    property string focusLabel: ""
    property bool focusRunning: false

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
    signal openTrayMenu(var trayItem, int anchorX)
    signal mediaHoverEnter(var targetScreen, int anchorX, int barBottomY)
    signal mediaHoverExit()
    signal widgetHoverEnter(string kind, var targetScreen, int anchorX, int anchorY, bool isSide)
    signal widgetHoverExit()


    property color accentColor: "#f4c430"
    property color accentHi: "#fde68a"
    property color fgOnAccent: "#0b0a07"
    property color surfaceBg: "#0b0a07"
    property color tonalBg: "#17150f"
    property color fgPrimary: "#f7f3e6"
    property color fgMuted: "#c9c1ad"
    property color fgDim: "#7d7664"
    property string themeMark: "黄"

    function aTint(alpha) { return Qt.rgba(sb.accentColor.r, sb.accentColor.g, sb.accentColor.b, alpha); }
    function hiTint(alpha) { return Qt.rgba(sb.accentHi.r, sb.accentHi.g, sb.accentHi.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(sb.fgPrimary.r, sb.fgPrimary.g, sb.fgPrimary.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(sb.surfaceBg.r, sb.surfaceBg.g, sb.surfaceBg.b, alpha); }

    property bool barVisible: true

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int volPct: (sink && sink.audio) ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool volMuted: (sink && sink.audio) ? sink.audio.muted : false

    readonly property var bat: UPower.displayDevice
    readonly property int batPct: (bat && bat.ready) ? Math.round(bat.percentage * 100) : -1
    readonly property bool batCharging: (bat && bat.ready) ? !UPower.onBattery : false
    readonly property bool batPlugged: batCharging && batPct >= 98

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
            var ico = "󰤨";
            if (pct < 20) ico = "󰤯";
            else if (pct < 40) ico = "󰤟";
            else if (pct < 65) ico = "󰤢";
            else if (pct < 85) ico = "󰤥";
            return { icon: ico, connected: true };
        }
        return { icon: "󰤭", connected: false };
    }

    function toggleBar() {
        sb.barVisible = !sb.barVisible;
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

    function resolveIcon(cls) {
        var raw = (cls || "").trim();
        if (!raw) return "";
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
        for (var i = 0; i < candidates.length; i++) {
            var p = Quickshell.iconPath(candidates[i], true);
            if (p && p !== "") return p;
        }
        return "";
    }

    function volIcon() {
        if (sb.volMuted || sb.volPct === 0) return "󰝟";
        if (sb.volPct < 35) return "󰕿";
        if (sb.volPct < 70) return "󰖀";
        return "󰕾";
    }

    function batIcon() {
        if (sb.batPlugged) return "󰚥";
        if (sb.batCharging) return "󰂄";
        var icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.max(0, Math.min(10, Math.floor(sb.batPct / 10)))];
    }

    function setVolumeFraction(frac) {
        if (!sb.sink || !sb.sink.audio) return;
        var clamped = Math.max(0.0, Math.min(1.0, frac));
        sb.sink.audio.volume = clamped;
        if (sb.sink.audio.muted && clamped > 0) sb.sink.audio.muted = false;
    }

    function toggleMute() {
        if (!sb.sink || !sb.sink.audio) return;
        sb.sink.audio.muted = !sb.sink.audio.muted;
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

    SystemClock {
        id: sbClock
        enabled: sb.barVisible
        precision: SystemClock.Minutes
    }
    readonly property date now: sbClock.date || new Date()

    function pad2(n) { return n < 10 ? "0" + n : String(n); }
    function formatHour() { return pad2(now.getHours()); }
    function formatMin() { return pad2(now.getMinutes()); }
    function formatShortDate() {
        var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return days[now.getDay()] + " · " + months[now.getMonth()] + " " + pad2(now.getDate());
    }

    Process {
        id: runProc
        running: false
    }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { Hyprland.refreshToplevels(); }
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }

    LazyLoader {
        active: sb.barVisible

        Variants {
            model: Quickshell.screens

            delegate: Component {
                PanelWindow {
                    id: saffronWin
                    required property var modelData
                    screen: modelData
                    readonly property var hyprMon: Hyprland.monitorFor(modelData)
                    readonly property bool screenFullscreen: !!(hyprMon && hyprMon.activeWorkspace && hyprMon.activeWorkspace.hasFullscreen)

                    WlrLayershell.layer: WlrLayer.Top
                    WlrLayershell.namespace: "quickshell-topbar"
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                    visible: !screenFullscreen
                    exclusionMode: ExclusionMode.Auto
                    color: "transparent"

                anchors {
                    top: true
                    left: true
                    right: true
                }
                margins {
                    top: 0
                    left: 12
                    right: 12
                    bottom: 0
                }
                implicitHeight: 38

                // ── LEFT RECESSED WING: Saffron 黄 Seal · Live Open App Taskbar ──
                Rectangle {
                    id: sLeftWing
                    readonly property var winList: sb.validWindows()
                    readonly property real maxLeftW: Math.max(52, sCenterCrown.x - 14)
                    anchors.top: parent.top
                    anchors.left: parent.left
                    height: 35
                    width: Math.min(maxLeftW, sLeftRow.implicitWidth + 16)
                    topLeftRadius: 0
                    topRightRadius: 0
                    bottomLeftRadius: 14
                    bottomRightRadius: 14
                    color: sb.bgTint(0.953)
                    border.width: 1
                    border.color: sb.fgTint(0.102)
                    clip: true

                    // Mask top border seam so tab sits flush with screen top edge
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: sb.bgTint(0.953)
                    }

                    Row {
                        id: sLeftRow
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // Saffron Crest Seal (黄)
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26
                            height: 23
                            radius: 7
                            color: sLaunchMa.containsMouse ? sb.accentColor : sb.aTint(0.11)
                            border.width: 1
                            border.color: sLaunchMa.containsMouse ? sb.accentHi : sb.aTint(0.235)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: sb.themeMark
                                color: sLaunchMa.containsMouse ? sb.fgOnAccent : sb.accentColor
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: sLaunchMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) sb.execSh("~/.config/wlogout/logout-simple.sh");
                                    else if (ev.button === Qt.MiddleButton) sb.openThemePicker();
                                    else sb.execSh("qs -c switcher ipc call launcher toggle");
                                }
                            }
                        }

                        Rectangle {
                            visible: sLeftWing.winList.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 13
                            color: sb.fgTint(0.102)
                        }

                        // Live Open App-Icon Taskbar (Left: focus · Mid: close · Right: fullscreen)
                        Row {
                            visible: sLeftWing.winList.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Repeater {
                                model: sLeftWing.winList

                                delegate: Item {
                                    id: sWin
                                    required property var modelData
                                    readonly property var ipcObj: modelData ? (modelData.lastIpcObject || {}) : {}
                                    readonly property string cls: ipcObj.class || ipcObj.initialClass || ((modelData && modelData.wayland) ? (modelData.wayland.appId || "") : "")
                                    readonly property string ico: sb.resolveIcon(cls)
                                    readonly property bool focused: modelData ? modelData.activated : false
                                    readonly property int wsId: (modelData && modelData.workspace) ? modelData.workspace.id : 0
                                    readonly property string fallbackChar: cls.length > 0 ? cls.charAt(0).toUpperCase() : "•"

                                    width: 30
                                    height: 25

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 7
                                        color: sWin.focused ? sb.aTint(0.125) : (sWinMa.containsMouse ? sb.fgTint(0.078) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        // Top-edge active saffron bar mirroring the docked crown
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.topMargin: 1
                                            width: sWin.focused ? 14 : 0
                                            height: 2
                                            radius: 1
                                            color: sb.accentColor
                                            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                                        }

                                        IconImage {
                                            id: sWinImg
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: sWin.focused ? 1 : 0
                                            visible: sWin.ico !== "" && status === Image.Ready
                                            source: sWin.ico
                                            implicitSize: 18
                                            opacity: sWin.focused ? 1.0 : (sWinMa.containsMouse ? 0.96 : 0.62)
                                            mipmap: true
                                            Behavior on opacity { NumberAnimation { duration: 120 } }
                                        }

                                        Rectangle {
                                            visible: sWin.wsId > 0
                                            anchors.bottom: parent.bottom
                                            anchors.right: parent.right
                                            width: sWin.wsId >= 10 ? 15 : 12
                                            height: 12
                                            radius: 3
                                            color: "#EB040406"
                                            border.width: 1
                                            border.color: sWin.focused ? sb.accentColor : "#26FFFFFF"

                                            Text {
                                                anchors.centerIn: parent
                                                text: String(sWin.wsId)
                                                color: sWin.focused ? sb.accentColor : sb.fgPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: sWin.focused ? 1 : 0
                                            visible: !sWinImg.visible
                                            text: sWin.fallbackChar
                                            color: sWin.focused ? sb.accentColor : sb.fgMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        MouseArea {
                                            id: sWinMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: function(ev) {
                                                if (!sWin.modelData) return;
                                                if (ev.button === Qt.MiddleButton) sb.closeWindow(sWin.modelData.address);
                                                else if (ev.button === Qt.RightButton) sb.fullscreenWindow(sWin.modelData.address);
                                                else sb.focusWindow(sWin.modelData.address);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── CENTER ARCHITECTURAL CROWN: Top-Docked Saffron Notch · Clock · Media ──
                Rectangle {
                    id: sCenterCrown
                    readonly property var pl: sb.activePlayer()
                    readonly property bool mediaActive: pl !== null && (pl.trackTitle || "") !== ""
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 38
                    width: sCenterRow.implicitWidth + 28
                    topLeftRadius: 0
                    topRightRadius: 0
                    bottomLeftRadius: 16
                    bottomRightRadius: 16
                    color: sb.bgTint(0.961)
                    border.width: 1
                    border.color: sCenterCrown.mediaActive ? sb.aTint(0.22) : sb.fgTint(0.122)

                    // Signature top-edge saffron gradient crown bar
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        height: 2
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: sb.aTint(0.0) }
                            GradientStop { position: 0.25; color: sb.aTint(0.8) }
                            GradientStop { position: 0.50; color: sb.accentHi }
                            GradientStop { position: 0.75; color: sb.aTint(0.8) }
                            GradientStop { position: 1.0; color: sb.aTint(0.0) }
                        }
                    }

                    Row {
                        id: sCenterRow
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 1
                        spacing: 9

                        // Clock + Date
                        Rectangle {
                            id: sClockPill
                            anchors.verticalCenter: parent.verticalCenter
                            width: sClockRow.implicitWidth + 12
                            height: 24
                            radius: 8
                            color: sClockMa.containsMouse ? sb.aTint(0.11) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Row {
                                id: sClockRow
                                anchors.centerIn: parent
                                spacing: 7

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: sb.formatHour()
                                        color: sb.fgPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: ":"
                                        color: sb.accentColor
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: sb.formatMin()
                                        color: sb.fgPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sb.formatShortDate()
                                    color: sb.fgDim
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: sClockMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = sClockPill.mapToItem(null, Math.round(sClockPill.width / 2), 0);
                                    sb.widgetHoverEnter("clock", saffronWin.modelData, saffronWin.margins.left + Math.round(p.x), saffronWin.implicitHeight, false);
                                }
                                onExited: sb.widgetHoverExit()
                                onClicked: sb.toggleClock()
                            }
                        }

                        // Inline Media Pill (when playing/paused)
                        Row {
                            id: sMedia
                            visible: sCenterCrown.mediaActive
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: 14
                                color: sb.aTint(0.133)
                            }

                            Rectangle {
                                id: sMediaPill
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(188, sMediaContent.implicitWidth + 16)
                                height: 24
                                radius: 8
                                color: sMediaMa.containsMouse ? sb.aTint(0.141) : sb.tonalBg
                                border.width: 1
                                border.color: (sCenterCrown.pl && sCenterCrown.pl.isPlaying) ? sb.aTint(0.235) : sb.fgTint(0.094)
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Row {
                                    id: sMediaContent
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (sCenterCrown.pl && sCenterCrown.pl.isPlaying) ? "♪" : "󰏤"
                                        color: (sCenterCrown.pl && sCenterCrown.pl.isPlaying) ? sb.accentColor : sb.fgDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, 154)
                                        text: sCenterCrown.mediaActive ? (sCenterCrown.pl.trackTitle || "") : ""
                                        color: (sCenterCrown.pl && sCenterCrown.pl.isPlaying) ? sb.fgPrimary : sb.fgMuted
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: sMediaMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        if (!sCenterCrown.mediaActive) return;
                                        var p = sMediaPill.mapToItem(null, Math.round(sMediaPill.width / 2), 0);
                                        sb.mediaHoverEnter(saffronWin.modelData, saffronWin.margins.left + Math.round(p.x), saffronWin.implicitHeight);
                                    }
                                    onExited: sb.mediaHoverExit()
                                    onClicked: function(ev) {
                                        var pl = sCenterCrown.pl;
                                        if (ev.button === Qt.RightButton) { if (pl) pl.next(); }
                                        else if (ev.button === Qt.MiddleButton) { if (pl) pl.togglePlaying(); }
                                        else sb.toggleMusic();
                                    }
                                }
                            }
                        }
                    }
                }

                // ── RIGHT RECESSED WING: Tonal Telemetry Capsule · Tray · Mark · Bell ──
                Rectangle {
                    id: sRightWing
                    anchors.top: parent.top
                    anchors.right: parent.right
                    height: 35
                    width: sRightRow.implicitWidth + 16
                    topLeftRadius: 0
                    topRightRadius: 0
                    bottomLeftRadius: 14
                    bottomRightRadius: 14
                    color: sb.bgTint(0.953)
                    border.width: 1
                    border.color: sb.fgTint(0.102)

                    // Mask top border seam so tab sits flush with screen top edge
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: sb.bgTint(0.953)
                    }

                    RowLayout {
                        id: sRightRow
                        anchors.centerIn: parent
                        spacing: 5

                        // Pigmented Tonal Pill Tray: Audio · Network · Battery
                        Rectangle {
                            Layout.preferredWidth: sClusterRow.implicitWidth + 6
                            Layout.preferredHeight: 24
                            radius: 8
                            color: sb.tonalBg
                            border.width: 1
                            border.color: sb.fgTint(0.078)

                            RowLayout {
                                id: sClusterRow
                                anchors.centerIn: parent
                                spacing: 2

                                // Volume
                                Rectangle {
                                    id: sVolPill
                                    Layout.preferredWidth: sVolRow.implicitWidth + 10
                                    Layout.preferredHeight: 20
                                    radius: 6
                                    color: sVolMa.containsMouse ? sb.aTint(0.141) : "transparent"

                                    Row {
                                        id: sVolRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: sb.volIcon()
                                            color: sb.volMuted ? "#e06c5a" : (sVolMa.containsMouse ? sb.accentColor : sb.fgMuted)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 13
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: !sb.volMuted
                                            text: sb.volPct + "%"
                                            color: sb.fgPrimary
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }
                                    }

                                    MouseArea {
                                        id: sVolMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            var p = sVolPill.mapToItem(null, Math.round(sVolPill.width / 2), 0);
                                            sb.widgetHoverEnter("audio", saffronWin.modelData, saffronWin.margins.left + Math.round(p.x), saffronWin.implicitHeight, false);
                                        }
                                        onExited: sb.widgetHoverExit()
                                        onClicked: function(ev) {
                                            if (ev.button === Qt.RightButton) sb.toggleAudio();
                                            else sb.toggleMute();
                                        }
                                        onWheel: function(w) {
                                            sb.setVolumeFraction((sb.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                        }
                                    }
                                }

                                // Network
                                Rectangle {
                                    id: sNetPill
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 20
                                    radius: 6
                                    color: sNetMa.containsMouse ? sb.aTint(0.141) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: sb.netInfo.icon
                                        color: sb.netInfo.connected ? (sNetMa.containsMouse ? sb.accentColor : sb.fgMuted) : sb.fgDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: sNetMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            var p = sNetPill.mapToItem(null, Math.round(sNetPill.width / 2), 0);
                                            sb.widgetHoverEnter("wifi", saffronWin.modelData, saffronWin.margins.left + Math.round(p.x), saffronWin.implicitHeight, false);
                                        }
                                        onExited: sb.widgetHoverExit()
                                        onClicked: function(ev) {
                                            if (ev.button === Qt.RightButton) sb.execSh("nm-connection-editor");
                                            else sb.toggleWifi();
                                        }
                                    }
                                }

                                // Battery
                                Rectangle {
                                    id: sBatPill
                                    readonly property bool crit: !sb.batCharging && sb.batPct >= 0 && sb.batPct <= 12
                                    readonly property bool warn: !sb.batCharging && sb.batPct > 12 && sb.batPct <= 25
                                    visible: sb.batPct >= 0
                                    Layout.preferredWidth: sBatRow.implicitWidth + 10
                                    Layout.preferredHeight: 20
                                    radius: 6
                                    color: crit ? "#e06c5a" : (sBatMa.containsMouse ? sb.aTint(0.141) : "transparent")

                                    Row {
                                        id: sBatRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: sb.batIcon()
                                            color: sBatPill.crit ? sb.fgOnAccent : (sb.batCharging ? sb.accentColor : (sBatPill.warn ? sb.accentHi : sb.fgMuted))
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 13
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: sb.batPct + "%"
                                            color: sBatPill.crit ? sb.fgOnAccent : (sb.batCharging ? sb.accentHi : (sBatPill.warn ? sb.accentHi : sb.fgPrimary))
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }
                                    }

                                    MouseArea {
                                        id: sBatMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            var p = sBatPill.mapToItem(null, Math.round(sBatPill.width / 2), 0);
                                            sb.widgetHoverEnter("battery", saffronWin.modelData, saffronWin.margins.left + Math.round(p.x), saffronWin.implicitHeight, false);
                                        }
                                        onExited: sb.widgetHoverExit()
                                    }
                                }
                            }
                        }

                        // Live Pomodoro Countdown (auto-hides when idle)
                        Rectangle {
                            visible: sb.focusLabel !== ""
                            Layout.preferredWidth: visible ? (sFocRow.implicitWidth + 14) : 0
                            Layout.preferredHeight: 24
                            radius: 7
                            color: sb.focusRunning ? sb.accentColor : sb.aTint(0.11)

                            Row {
                                id: sFocRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰔟"
                                    color: sb.focusRunning ? sb.fgOnAccent : sb.accentHi
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sb.focusLabel
                                    color: sb.focusRunning ? sb.fgOnAccent : sb.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) sb.toggleFocusRun();
                                    else sb.toggleFocus();
                                }
                            }
                        }

                        // Caffeine Toggle
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: sb.caffeineActive ? sb.aTint(0.141) : (sCafMa.containsMouse ? sb.aTint(0.102) : "transparent")
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: sb.caffeineActive ? "󰅶" : "󰛊"
                                color: sb.caffeineActive ? sb.accentColor : (sCafMa.containsMouse ? sb.fgPrimary : sb.fgDim)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: sCafMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sb.toggleCaffeine()
                            }
                        }

                        // System Tray (background apps)
                        TrayStrip {
                            dividerColor: sb.fgTint(0.102)
                            hoverBg: sb.aTint(0.11)
                            activeBg: sb.aTint(0.18)
                            accentColor: sb.accentColor
                            textColor: sb.fgPrimary
                            pillRadius: 7
                            itemWidth: 24
                            itemHeight: 24
                            onOpenMenu: function(item, ax) { sb.openTrayMenu(item, ax + saffronWin.margins.left); }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 13
                            color: sb.fgTint(0.102)
                        }

                        // Theme Mark 黄
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: sThemeMa.containsMouse ? sb.accentColor : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: sb.themeMark
                                color: sThemeMa.containsMouse ? sb.fgOnAccent : sb.accentColor
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: sThemeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) sb.toggleTheme();
                                    else sb.openThemePicker();
                                }
                            }
                        }

                        // Notification Bell
                        Rectangle {
                            id: sBell
                            readonly property bool hasUnread: !sb.dndActive && sb.unreadCount > 0
                            Layout.preferredWidth: sBellRow.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 7
                            color: hasUnread ? sb.accentColor : (sBellMa.containsMouse ? sb.aTint(0.125) : sb.tonalBg)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Row {
                                id: sBellRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sb.dndActive ? "󰂛" : (sb.noPopupsActive ? "󰂟" : (sb.unreadCount > 0 ? "󱅫" : "󰂚"))
                                    color: sBell.hasUnread ? sb.fgOnAccent : (sb.dndActive ? sb.fgDim : sb.fgPrimary)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: sBell.hasUnread
                                    text: String(sb.unreadCount)
                                    color: sb.fgOnAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: sBellMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) sb.toggleDnd();
                                    else sb.toggleNotifications();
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
