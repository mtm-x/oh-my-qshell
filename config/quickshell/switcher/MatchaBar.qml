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
        return out;
    }

    function resolveIcon(cls) {
        var raw = (cls || "").trim();
        if (!raw) return "";
        raw = /^(kitty-ws-.+|kitty-session.*|floating-kitty|cliamp-scratchpad|bluetui-window|nmtui-window|tty-clock-window)$/i.test(raw) ? "kitty" : raw;
        var low = raw.toLowerCase();
        var map = {
            "kitty": "kitty",
            "floating-kitty": "kitty",
            "cliamp-scratchpad": "multimedia-player",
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
        var clamped = Math.max(0.0, Math.min(1.5, frac));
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

    property date now: new Date()
    Timer {
        interval: 1000
        running: mb.barVisible
        repeat: true
        onTriggered: mb.now = new Date()
    }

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
                exclusionMode: ExclusionMode.Auto
                visible: mb.barVisible && !screenFullscreen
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
                    color: "#EC090C0A"
                    border.width: 1
                    border.color: "#1AF1EFE6"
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
                            color: mLaunchMa.containsMouse ? "#a3c962" : "#18A3C962"
                            border.width: 1
                            border.color: mLaunchMa.containsMouse ? "#cde0a0" : "#34A3C962"
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: "茶"
                                color: mLaunchMa.containsMouse ? "#090c0a" : "#a3c962"
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: mLaunchMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) mb.execSh("~/.config/wlogout/logout-simple.sh");
                                    else if (ev.button === Qt.MiddleButton) mb.openThemePicker();
                                    else mb.execSh("qs -c switcher ipc call launcher toggle");
                                }
                            }
                        }

                        Rectangle {
                            visible: mLeftPod.winList.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 14
                            color: "#1AF1EFE6"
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
                                    readonly property string fallbackChar: cls.length > 0 ? cls.charAt(0).toUpperCase() : "•"

                                    width: 30
                                    height: 26

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 7
                                        color: mWin.focused ? "#1CA3C962" : (mWinMa.containsMouse ? "#12F1EFE6" : "transparent")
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
                                            color: mWin.focused ? "#a3c962" : "#b9c0b4"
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
                                            color: "#a3c962"
                                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutExpo } }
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
                    color: "#EC090C0A"
                    border.width: 1
                    border.color: mCenterPod.mediaActive ? "#2CA3C962" : "#1AF1EFE6"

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
                            color: mClockMa.containsMouse ? "#18A3C962" : "transparent"

                            Row {
                                id: mClockRow
                                anchors.centerIn: parent
                                spacing: 7

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.formatTime()
                                    color: "#f1efe6"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.formatShortDate()
                                    color: "#899486"
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: mClockMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mClockPill.mapToItem(null, Math.round(mClockPill.width / 2), 0);
                                    mb.widgetHoverEnter("clock", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: mb.toggleClock()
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
                                color: "#1AF1EFE6"
                            }

                            Rectangle {
                                id: mMediaPill
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(188, mMediaContent.implicitWidth + 16)
                                height: 24
                                radius: 7
                                color: mMediaMa.containsMouse ? "#22A3C962" : "#121814"
                                border.width: 1
                                border.color: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? "#30A3C962" : "#16F1EFE6"
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Row {
                                    id: mMediaContent
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 5
                                        height: 5
                                        radius: 3
                                        color: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? "#a3c962" : "#6e786b"
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, 158)
                                        text: mCenterPod.mediaActive ? (mCenterPod.pl.trackTitle || "") : ""
                                        color: (mCenterPod.pl && mCenterPod.pl.isPlaying) ? "#f1efe6" : "#939d90"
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
                    color: "#EC090C0A"
                    border.width: 1
                    border.color: "#1AF1EFE6"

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
                            color: mVolMa.containsMouse ? "#18A3C962" : "transparent"

                            Row {
                                id: mVolRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.volIcon()
                                    color: mb.volMuted ? "#e06c65" : (mVolMa.containsMouse ? "#a3c962" : "#b9c0b4")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !mb.volMuted
                                    text: mb.volPct + "%"
                                    color: "#f1efe6"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }

                            MouseArea {
                                id: mVolMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = mVolPill.mapToItem(null, Math.round(mVolPill.width / 2), 0);
                                    mb.widgetHoverEnter("audio", matchaWin.modelData, matchaWin.margins.left + Math.round(p.x), matchaWin.margins.top + matchaWin.implicitHeight, false);
                                }
                                onExited: mb.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) mb.toggleAudio();
                                    else mb.toggleMute();
                                }
                                onWheel: function(w) {
                                    mb.setVolumeFraction((mb.volPct / 100.0) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                }
                            }
                        }

                        // Network
                        Rectangle {
                            id: mNetPill
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mNetMa.containsMouse ? "#18A3C962" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: mb.netInfo.icon
                                color: mb.netInfo.connected ? (mNetMa.containsMouse ? "#a3c962" : "#b9c0b4") : "#5c665a"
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
                            color: crit ? "#e06c65" : (mBatMa.containsMouse ? "#18A3C962" : "transparent")

                            Row {
                                id: mBatRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.batIcon()
                                    color: mBatPill.crit ? "#090c0a" : (mb.batCharging ? "#a3c962" : (mBatPill.warn ? "#e5b567" : "#b9c0b4"))
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.batPct + "%"
                                    color: mBatPill.crit ? "#090c0a" : (mb.batCharging ? "#cde0a0" : (mBatPill.warn ? "#e5b567" : "#f1efe6"))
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
                            }
                        }

                        // Live Pomodoro Countdown (auto-hides when idle)
                        Rectangle {
                            visible: mb.focusLabel !== ""
                            Layout.preferredWidth: visible ? (mFocRow.implicitWidth + 14) : 0
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mb.focusRunning ? "#a3c962" : "#1AA3C962"

                            Row {
                                id: mFocRow
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰔟"
                                    color: mb.focusRunning ? "#090c0a" : "#cde0a0"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.focusLabel
                                    color: mb.focusRunning ? "#090c0a" : "#f1efe6"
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
                            color: mb.caffeineActive ? "#22A3C962" : (mCafMa.containsMouse ? "#18A3C962" : "transparent")
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: mb.caffeineActive ? "󰅶" : "󰛊"
                                color: mb.caffeineActive ? "#a3c962" : (mCafMa.containsMouse ? "#f1efe6" : "#6e786b")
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
                            dividerColor: "#1AF1EFE6"
                            hoverBg: "#1AA3C962"
                            activeBg: "#2CA3C962"
                            accentColor: "#a3c962"
                            textColor: "#f1efe6"
                            pillRadius: 7
                            itemWidth: 24
                            itemHeight: 24
                            onOpenMenu: function(item, ax) { mb.openTrayMenu(item, ax + matchaWin.margins.left); }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 14
                            color: "#1AF1EFE6"
                        }

                        // Theme Mark 茶
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 24
                            radius: 7
                            color: mThemeMa.containsMouse ? "#a3c962" : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Text {
                                anchors.centerIn: parent
                                text: "茶"
                                color: mThemeMa.containsMouse ? "#090c0a" : "#a3c962"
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
                            color: hasUnread ? "#a3c962" : (mBellMa.containsMouse ? "#1CA3C962" : "#121814")
                            Behavior on color { ColorAnimation { duration: 130 } }

                            Row {
                                id: mBellRow
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: mb.dndActive ? "󰂛" : (mb.noPopupsActive ? "󰂟" : (mb.unreadCount > 0 ? "󱅫" : "󰂚"))
                                    color: mBell.hasUnread ? "#090c0a" : (mb.dndActive ? "#5c665a" : "#f1efe6")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: mBell.hasUnread
                                    text: String(mb.unreadCount)
                                    color: "#090c0a"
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
