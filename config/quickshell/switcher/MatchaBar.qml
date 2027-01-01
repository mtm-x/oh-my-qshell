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
    id: mb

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
    signal openTrayMenu(var trayItem, int anchorX)
    signal mediaHoverEnter(var targetScreen, int anchorX, int barBottomY)
    signal mediaHoverExit()
    signal widgetHoverEnter(string kind, var targetScreen, int anchorX, int anchorY, bool isSide)
    signal widgetHoverExit()
    signal pinWidget(string kind, var targetScreen, int anchorX, int anchorY, bool isSide)


    property color accentColor: "#a3c962"
    property color accentHi: "#cde0a0"
    property color fgOnAccent: "#090c0a"
    property color surfaceBg: "#090c0a"
    property color tonalBg: "#121814"
    property color fgPrimary: "#f1efe6"
    property color fgMuted: "#b9c0b4"
    property color fgDim: "#6e786b"
    property string themeMark: "茶"

    function aTint(alpha) { return Qt.rgba(mb.accentColor.r, mb.accentColor.g, mb.accentColor.b, alpha); }
    function hiTint(alpha) { return Qt.rgba(mb.accentHi.r, mb.accentHi.g, mb.accentHi.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(mb.fgPrimary.r, mb.fgPrimary.g, mb.fgPrimary.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(mb.surfaceBg.r, mb.surfaceBg.g, mb.surfaceBg.b, alpha); }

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
        mb.barVisible = !mb.barVisible;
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
        if (mb.volMuted || mb.volPct === 0) return "󰝟";
        if (mb.volPct < 35) return "󰕿";
        if (mb.volPct < 70) return "󰖀";
        return "󰕾";
    }

    function batIcon() {
        if (mb.batPlugged) return "󰚥";
        if (mb.batCharging) return "󰂄";
        var icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.max(0, Math.min(10, Math.floor(mb.batPct / 10)))];
    }

    function setVolumeFraction(frac) {
        if (!mb.sink || !mb.sink.audio) return;
        var clamped = Math.max(0.0, Math.min(1.0, frac));
        mb.sink.audio.volume = clamped;
        if (mb.sink.audio.muted && clamped > 0) mb.sink.audio.muted = false;
    }

    function toggleMute() {
        if (!mb.sink || !mb.sink.audio) return;
        mb.sink.audio.muted = !mb.sink.audio.muted;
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
        id: mbClock
        enabled: mb.barVisible
        precision: SystemClock.Minutes
    }
    readonly property date now: mbClock.date || new Date()

    function pad2(n) { return n < 10 ? "0" + n : String(n); }
    function formatTime() { return pad2(now.getHours()) + ":" + pad2(now.getMinutes()); }
    function formatShortDate() {
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return months[now.getMonth()] + " " + pad2(now.getDate());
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
        active: mb.barVisible

        Variants {
            model: Quickshell.screens

            delegate: Component {
                PanelWindow {
                    id: matchaWin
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
                    top: 8
                    left: 12
                    right: 12
                    bottom: 0
                }
                implicitHeight: 36

                // ── LEFT POD: Ceremonial 茶 Seal · Live Open App Icons (Sumi/Monolith style) ──
                Rectangle {
                    id: mLeftPod
                    readonly property var winList: mb.validWindows()
                    readonly property real maxLeftW: Math.max(48, mCenterPod.x - 14)
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: 36
                    width: Math.min(maxLeftW, mLeftRow.implicitWidth + 14)
                    radius: 10
                    color: mb.bgTint(0.925)
                    border.width: 1
                    border.color: mb.fgTint(0.102)
                    clip: true

                    Row {
                        id: mLeftRow
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // Ceremonial Matcha Seal
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26
                            height: 24
                            radius: 7
                            color: mLaunchMa.containsMouse ? mb.accentColor : mb.aTint(0.094)
                            border.width: 1
                            border.color: mLaunchMa.containsMouse ? mb.accentHi : mb.aTint(0.204)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: "✦"
                                color: mLaunchMa.containsMouse ? mb.fgOnAccent : mb.accentColor
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: mLaunchMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) mb.togglePower();
                                    else if (ev.button === Qt.MiddleButton) mb.openThemePicker();
                                    else mb.toggleLauncher();
                                }
                            }
                        }

                        Rectangle {
                            visible: mLeftPod.winList.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 14
                            color: mb.fgTint(0.102)
                        }

                        // Live App Taskbar (Left: focus · Mid: close · Right: fullscreen)
                        Row {
                            visible: mLeftPod.winList.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Repeater {
                                model: mLeftPod.winList

                                delegate: Item {
                                    id: mWin
                                    required property var modelData
                                    readonly property var ipcObj: modelData ? (modelData.lastIpcObject || {}) : {}
                                    readonly property string cls: ipcObj.class || ipcObj.initialClass || ((modelData && modelData.wayland) ? (modelData.wayland.appId || "") : "")
                                    readonly property string ico: mb.resolveIcon(cls)
                                    readonly property bool focused: modelData ? modelData.activated : false
                                    readonly property int wsId: (modelData && modelData.workspace) ? modelData.workspace.id : 0
                                    readonly property string fallbackChar: cls.length > 0 ? cls.charAt(0).toUpperCase() : "•"

                                    width: 30
                                    height: 26

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 7
                                        color: mWin.focused ? mb.aTint(0.11) : (mWinMa.containsMouse ? mb.fgTint(0.071) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        IconImage {
                                            id: mWinImg
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: mWin.focused ? -1 : 0
                                            visible: mWin.ico !== "" && status === Image.Ready
                                            source: mWin.ico
                                            implicitSize: 18
                                            opacity: mWin.focused ? 1.0 : (mWinMa.containsMouse ? 0.96 : 0.62)
                                            mipmap: true
                                            Behavior on opacity { NumberAnimation { duration: 120 } }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: mWin.focused ? -1 : 0
                                            visible: !mWinImg.visible
                                            text: mWin.fallbackChar
                                            color: mWin.focused ? mb.accentColor : mb.fgMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottomMargin: 1
                                            width: mWin.focused ? 14 : 0
                                            height: 2
                                            radius: 1
                                            color: mb.accentColor
                                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutExpo } }
                                        }

                                        Rectangle {
                                            visible: mWin.wsId > 0
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            width: mWin.wsId >= 10 ? 15 : 12
                                            height: 12
                                            radius: 3
                                            color: "#EB040406"
                                            border.width: 1
                                            border.color: mWin.focused ? mb.accentColor : "#26FFFFFF"

                                            Text {
                                                anchors.centerIn: parent
                                                text: String(mWin.wsId)
                                                color: mWin.focused ? mb.accentColor : mb.fgPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 9
                                                font.bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: mWinMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: function(ev) {
                                                if (!mWin.modelData) return;
                                                if (ev.button === Qt.MiddleButton) mb.closeWindow(mWin.modelData.address);
                                                else if (ev.button === Qt.RightButton) mb.fullscreenWindow(mWin.modelData.address);
                                                else mb.focusWindow(mWin.modelData.address);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── CENTER POD: Sculpted Clock · Date · Live Media Pill ──
                Rectangle {
                    id: mCenterPod
                    readonly property var pl: mb.activePlayer()
                    readonly property bool mediaActive: pl !== null && (pl.trackTitle || "") !== ""
                    anchors.centerIn: parent
                    height: 36
                    width: mCenterRow.implicitWidth + 24
                    radius: 10
                    color: mb.bgTint(0.925)
                    border.width: 1
                    border.color: mCenterPod.mediaActive ? mb.aTint(0.173) : mb.fgTint(0.102)

                    Row {
                        id: mCenterRow
                        anchors.centerIn: parent
                        spacing: 8

                        // Clock + Date
                        Rectangle {
                            id: mClockPill
                            anchors.verticalCenter: parent.verticalCenter
                            width: mClockRow.implicitWidth + 10
                            height: 24
                            radius: 7
                            color: mClockMa.containsMouse ? mb.aTint(0.094) : "transparent"

                            Row {
                                id: mClockRow
                                anchors.centerIn: parent
                                spacing: 7

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.formatTime()
                                    color: mb.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.formatShortDate()
                                    color: mb.fgDim
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: mClockMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mClockPill.mapToItem(null, Math.round(mClockPill.width / 2), 0);
                                    mb.widgetHoverEnter("clock", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) {
                                        mb.toggleClock();
                                    } else {
                                        var p = mClockPill.mapToItem(null, Math.round(mClockPill.width / 2), 0);
                                        mb.pinWidget("clock", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                    }
                                }
                            }
                        }

                        // Inline Media Pill when playing/paused
                        Row {
                            id: mMedia
                            visible: mCenterPod.mediaActive
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: 14
                                color: mb.fgTint(0.102)
                            }

                            Rectangle {
                                id: mMediaPill
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(188, mMediaContent.implicitWidth + 16)
                                height: 24
                                radius: 7
                                color: mMediaMa.containsMouse ? mb.aTint(0.133) : mb.tonalBg
                                border.width: 1
                                border.color: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? mb.aTint(0.188) : mb.fgTint(0.086)
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Row {
                                    id: mMediaContent
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? "♪" : "󰏤"
                                        color: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? mb.accentColor : mb.fgDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, 154)
                                        text: mCenterPod.mediaActive ? (mCenterPod.pl.trackTitle || "") : ""
                                        color: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? mb.fgPrimary : mb.fgMuted
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: mMediaMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        if (!mCenterPod.mediaActive) return;
                                        var p = mMediaPill.mapToItem(null, Math.round(mMediaPill.width / 2), 0);
                                        mb.mediaHoverEnter(matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight);
                                    }
                                    onExited: mb.mediaHoverExit()
                                    onClicked: function(ev) {
                                        var pl = mCenterPod.pl;
                                        if (ev.button === Qt.RightButton) { if (pl) pl.next(); }
                                        else if (ev.button === Qt.MiddleButton) { if (pl) pl.togglePlaying(); }
                                        else mb.toggleMusic();
                                    }
                                }
                            }
                        }
                    }
                }

                // ── RIGHT POD: Quiet Washi Telemetry · Theme Seal · Bell ──
                Rectangle {
                    id: mRightPod
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 36
                    width: mRightRow.implicitWidth + 14
                    radius: 10
                    color: mb.bgTint(0.925)
                    border.width: 1
                    border.color: mb.fgTint(0.102)

                    RowLayout {
                        id: mRightRow
                        anchors.centerIn: parent
                        spacing: 4

                        // Volume
                        Rectangle {
                            id: mVolPill
                            Layout.preferredWidth: mVolRow.implicitWidth + 12
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mVolMa.containsMouse ? mb.aTint(0.094) : "transparent"

                            Row {
                                id: mVolRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.volIcon()
                                    color: mb.volMuted ? "#e06c65" : (mVolMa.containsMouse ? mb.accentColor : mb.fgMuted)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !mb.volMuted
                                    text: mb.volPct + "%"
                                    color: mb.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: mVolMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mVolPill.mapToItem(null, Math.round(mVolPill.width / 2), 0);
                                    mb.widgetHoverEnter("audio", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.MiddleButton || ev.button === Qt.RightButton) mb.toggleMute();
                                    else mb.toggleAudio();
                                }
                                onWheel: function(w) {
                                    mb.setVolumeFraction((mb.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                }
                            }
                        }

                        // Bluetooth
                        Rectangle {
                            id: mBtPill
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mBtMa.containsMouse ? mb.aTint(0.094) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: mb.btIcon
                                color: mb.btConnectedCount > 0 ? mb.accentColor : (mb.btPowered ? (mBtMa.containsMouse ? mb.accentColor : mb.fgMuted) : mb.fgDim)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: mBtMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mBtPill.mapToItem(null, Math.round(mBtPill.width / 2), 0);
                                    mb.widgetHoverEnter("bluetooth", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: mb.toggleBluetooth()
                            }
                        }

                        // Network
                        Rectangle {
                            id: mNetPill
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mNetMa.containsMouse ? mb.aTint(0.094) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: mb.netInfo.icon
                                color: mb.netInfo.connected ? (mNetMa.containsMouse ? mb.accentColor : mb.fgMuted) : mb.fgDim
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: mNetMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mNetPill.mapToItem(null, Math.round(mNetPill.width / 2), 0);
                                    mb.widgetHoverEnter("wifi", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) mb.execSh("nm-connection-editor");
                                    else mb.toggleWifi();
                                }
                            }
                        }

                        // Battery
                        Rectangle {
                            id: mBatPill
                            readonly property bool crit: !mb.batCharging && mb.batPct >= 0 && mb.batPct <= 12
                            readonly property bool warn: !mb.batCharging && mb.batPct > 12 && mb.batPct <= 25
                            visible: mb.batPct >= 0
                            Layout.preferredWidth: mBatRow.implicitWidth + 12
                            Layout.preferredHeight: 24
                            radius: 7
                            color: crit ? "#e06c65" : (mBatMa.containsMouse ? mb.aTint(0.094) : "transparent")

                            Row {
                                id: mBatRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.batIcon()
                                    color: mBatPill.crit ? mb.fgOnAccent : (mb.batCharging ? mb.accentColor : (mBatPill.warn ? "#e5b567" : mb.fgMuted))
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.batPct + "%"
                                    color: mBatPill.crit ? mb.fgOnAccent : (mb.batCharging ? mb.accentHi : (mBatPill.warn ? "#e5b567" : mb.fgPrimary))
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: mBatMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mBatPill.mapToItem(null, Math.round(mBatPill.width / 2), 0);
                                    mb.widgetHoverEnter("battery", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: {
                                    var p = mBatPill.mapToItem(null, Math.round(mBatPill.width / 2), 0);
                                    mb.pinWidget("battery", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                            }
                        }

                        // Live Pomodoro Countdown (auto-hides when idle)
                        Rectangle {
                            visible: mb.focusLabel !== ""
                            Layout.preferredWidth: visible ? (mFocRow.implicitWidth + 14) : 0
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mb.focusRunning ? mb.accentColor : mb.aTint(0.102)

                            Row {
                                id: mFocRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰔟"
                                    color: mb.focusRunning ? mb.fgOnAccent : mb.accentHi
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.focusLabel
                                    color: mb.focusRunning ? mb.fgOnAccent : mb.fgPrimary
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
                                    if (ev.button === Qt.RightButton) mb.toggleFocusRun();
                                    else mb.toggleFocus();
                                }
                            }
                        }

                        // Caffeine Toggle
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mb.caffeineActive ? mb.aTint(0.133) : (mCafMa.containsMouse ? mb.aTint(0.094) : "transparent")
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: mb.caffeineActive ? "󰅶" : "󰛊"
                                color: mb.caffeineActive ? mb.accentColor : (mCafMa.containsMouse ? mb.fgPrimary : mb.fgDim)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: mCafMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mb.toggleCaffeine()
                            }
                        }

                        // System Tray (background apps)
                        TrayStrip {
                            dividerColor: mb.fgTint(0.102)
                            hoverBg: mb.aTint(0.102)
                            activeBg: mb.aTint(0.173)
                            accentColor: mb.accentColor
                            textColor: mb.fgPrimary
                            pillRadius: 7
                            itemWidth: 24
                            itemHeight: 24
                            onOpenMenu: function(item, ax) { mb.openTrayMenu(item, ax + matchaWin.margins.left); }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 14
                            color: mb.fgTint(0.102)
                        }

                        // Theme Mark 茶
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mThemeMa.containsMouse ? mb.accentColor : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: mb.themeMark
                                color: mThemeMa.containsMouse ? mb.fgOnAccent : mb.accentColor
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: mThemeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) mb.toggleTheme();
                                    else mb.openThemePicker();
                                }
                            }
                        }

                        // Notification Bell
                        Rectangle {
                            id: mBell
                            readonly property bool hasUnread: !mb.dndActive && mb.unreadCount > 0
                            Layout.preferredWidth: mBellRow.implicitWidth + 14
                            Layout.preferredHeight: 24
                            radius: 7
                            color: hasUnread ? mb.accentColor : (mBellMa.containsMouse ? mb.aTint(0.11) : mb.tonalBg)
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Row {
                                id: mBellRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.dndActive ? "󰂛" : (mb.noPopupsActive ? "󰂟" : (mb.unreadCount > 0 ? "󱅫" : "󰂚"))
                                    color: mBell.hasUnread ? mb.fgOnAccent : (mb.dndActive ? mb.fgDim : mb.fgPrimary)
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: mBell.hasUnread
                                    text: String(mb.unreadCount)
                                    color: mb.fgOnAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                id: mBellMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) mb.toggleDnd();
                                    else mb.toggleNotifications();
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
