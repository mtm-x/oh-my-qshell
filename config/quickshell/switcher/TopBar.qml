import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

Item {
    id: tb

    // Wired directly to ShellRoot & NotifyCenter (0 extra IPC / 0 polling)
    property string themeId: "sumi-ink"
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


    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#07070a"
    property color fgPrimary: "#ece7df"
    property color fgMuted: "#9e9a93"
    property color fgDim: "#68655f"
    property string themeMark: "零"

    function aTint(alpha) { return Qt.rgba(tb.accentColor.r, tb.accentColor.g, tb.accentColor.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(tb.surfaceBg.r, tb.surfaceBg.g, tb.surfaceBg.b, alpha); }

    property bool barVisible: true

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property bool isMonolith: themeId === "monolith"
    property var iconCache: ({})

    // Track default PipeWire sink reactively (0 polling)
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

    // Reactive network state (Ethernet > Wi-Fi > Disconnected)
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

    function toggleBar() {
        tb.barVisible = !tb.barVisible;
    }

    function activePlayer() {
        var list = Mpris.players.values;
        if (!list || list.length === 0) return null;
        for (var i = 0; i < list.length; i++) {
            if (list[i] && list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    function resolveIcon(appClass) {
        if (!appClass) return "";
        if (tb.iconCache[appClass] !== undefined) return tb.iconCache[appClass];
        // Custom kitty classes (session-manager kitty-ws-N, scratchpads) -> kitty icon
        var norm = /^(kitty-ws-.+|kitty-session.*|floating-kitty|bluetui-window|nmtui-window|tty-clock-window)$/i.test(appClass) ? "kitty" : appClass;
        var mapped = (norm === "firefoxdeveloperedition") ? "firefox-developer-edition" : norm;
        var entry = DesktopEntries.heuristicLookup(mapped);
        var url = (entry && entry.icon)
            ? Quickshell.iconPath(entry.icon, true)
            : Quickshell.iconPath(mapped.toLowerCase(), true);
        tb.iconCache[appClass] = url || "";
        return tb.iconCache[appClass];
    }

    function volIcon() {
        if (tb.volMuted || tb.volPct === 0) return "󰝟";
        if (tb.volPct < 35) return "󰕿";
        if (tb.volPct < 70) return "󰖀";
        return "󰕾";
    }

    function batIcon() {
        if (tb.batPlugged) return "󰚥";
        if (tb.batCharging) return "󰂄";
        var icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        var idx = Math.max(0, Math.min(10, Math.floor(tb.batPct / 10)));
        return icons[idx];
    }

    function setVolumeFraction(frac) {
        if (!tb.sink || !tb.sink.audio) return;
        var v = Math.max(0.0, Math.min(1.0, frac));
        tb.sink.audio.muted = false;
        tb.sink.audio.volume = v;
    }

    function toggleMute() {
        if (!tb.sink || !tb.sink.audio) return;
        tb.sink.audio.muted = !tb.sink.audio.muted;
    }

    function normalizeAddr(addr) {
        if (!addr) return "";
        return addr.startsWith("0x") ? addr : ("0x" + addr);
    }

    function focusWindow(addr) {
        var a = normalizeAddr(addr);
        if (!a) return;
        runProc.running = false;
        runProc.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + a + "' }))"];
        runProc.running = true;
    }

    function closeWindow(addr) {
        var a = normalizeAddr(addr);
        if (!a) return;
        runProc.running = false;
        runProc.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.window.close('address:" + a + "'))"];
        runProc.running = true;
    }

    function fullscreenWindow(addr) {
        var a = normalizeAddr(addr);
        if (!a) return;
        runProc.running = false;
        runProc.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ window = 'address:" + a + "' })); hl.dispatch(hl.dsp.window.fullscreen(0))"];
        runProc.running = true;
    }

    function execSh(cmd) {
        runProc.running = false;
        runProc.command = ["sh", "-c", cmd];
        runProc.running = true;
    }

    SystemClock {
        id: sysClock
        enabled: tb.barVisible
        precision: SystemClock.Minutes
    }

    function formatTime() {
        var d = sysClock.date || new Date();
        var hh = (d.getHours() < 10 ? "0" : "") + d.getHours();
        var mm = (d.getMinutes() < 10 ? "0" : "") + d.getMinutes();
        return hh + ":" + mm;
    }

    function formatNumDate() {
        var d = sysClock.date || new Date();
        var mo = ((d.getMonth() + 1) < 10 ? "0" : "") + (d.getMonth() + 1);
        var dd = (d.getDate() < 10 ? "0" : "") + d.getDate();
        return mo + "." + dd;
    }

    function formatShortDate() {
        var d = sysClock.date || new Date();
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        var dd = (d.getDate() < 10 ? "0" : "") + d.getDate();
        return months[d.getMonth()] + " " + dd;
    }

    function mediaLabel(pl, maxLen) {
        if (!pl) return "";
        var title = pl.trackTitle || "";
        var artist = pl.trackArtist || "";
        var txt = (artist !== "" && title !== "") ? (title + " — " + artist) : title;
        if (txt.length > maxLen)
            return txt.slice(0, maxLen - 1) + "…";
        return txt;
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
    }

    // =====================================================================
    // UNIFIED THEME-DRIVEN TOP BAR (SUMI-INK · MONOLITH · KINTSUGI)
    // =====================================================================
    LazyLoader {
        active: tb.barVisible

        Variants {
            model: Quickshell.screens

            delegate: PanelWindow {
                id: barWin
                required property var modelData
                screen: modelData
                readonly property var hyprMon: Hyprland.monitorFor(modelData)
                readonly property bool screenFullscreen: !!(hyprMon && hyprMon.activeWorkspace && hyprMon.activeWorkspace.hasFullscreen)
                visible: !screenFullscreen

                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "quickshell-topbar"
                exclusionMode: ExclusionMode.Auto
                color: "transparent"

                anchors {
                    top: true
                    left: true
                    right: true
                }
                margins {
                    top: tb.isSumi ? 0 : 8
                    left: tb.isSumi ? 0 : 12
                    right: tb.isSumi ? 0 : 12
                }

                implicitHeight: tb.isSumi ? 34 : 36

                Item {
                    anchors.fill: parent

                    // =====================================================
                    // THEME 1: SUMI-INK — FLAT MATTE BLACK BAR
                    // =====================================================
                    Rectangle {
                        visible: tb.isSumi
                        anchors.fill: parent
                        color: tb.bgTint(0.96)

                        // 1px bottom hairline border
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: "#14FFFFFF"
                        }

                        // LEFT: Emblem + Taskbar + MPRIS
                        RowLayout {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            spacing: 0

                            // Crimson Launcher Crest
                            Rectangle {
                                Layout.fillHeight: true
                                Layout.preferredWidth: 42
                                color: sumiEmblemMa.containsMouse ? tb.aTint(0.161) : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "✦"
                                    color: sumiEmblemMa.containsMouse ? tb.fgPrimary : tb.accentColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: "#14FFFFFF"
                                }

                                MouseArea {
                                    id: sumiEmblemMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton)
                                            tb.togglePower();
                                        else if (ev.button === Qt.MiddleButton)
                                            tb.openThemePicker();
                                        else
                                            tb.toggleLauncher();
                                    }
                                }
                            }

                            // App Taskbar
                            RowLayout {
                                Layout.fillHeight: true
                                Layout.leftMargin: 8
                                Layout.rightMargin: 8
                                spacing: 4

                                Repeater {
                                    model: tb.isSumi ? Hyprland.toplevels.values : []

                                    delegate: Item {
                                        id: sumiWin
                                        required property var modelData
                                        readonly property var ipcObj: modelData ? (modelData.lastIpcObject || {}) : {}
                                        readonly property string cls: ipcObj.class || ipcObj.initialClass || ((modelData && modelData.wayland) ? (modelData.wayland.appId || "") : "")
                                        readonly property string ico: tb.resolveIcon(cls)
                                        readonly property bool focused: modelData ? modelData.activated : false
                                        readonly property int wsId: (modelData && modelData.workspace) ? modelData.workspace.id : 0
                                        readonly property bool valid: modelData && modelData.workspace && modelData.workspace.id > 0

                                        visible: valid
                                        Layout.preferredWidth: valid ? 34 : 0
                                        Layout.preferredHeight: 27

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 5
                                            color: sumiWin.focused ? "#1AFFFFFF" : (sumiWinMa.containsMouse ? "#14FFFFFF" : "transparent")
                                            Behavior on color { ColorAnimation { duration: 130 } }

                                            IconImage {
                                                anchors.centerIn: parent
                                                visible: sumiWin.ico !== ""
                                                source: sumiWin.ico
                                                implicitSize: 19
                                                opacity: sumiWin.focused ? 1.0 : (sumiWinMa.containsMouse ? 1.0 : 0.65)
                                                mipmap: true
                                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                            }

                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                height: 2
                                                color: sumiWin.focused ? tb.accentColor : "transparent"
                                                Behavior on color { ColorAnimation { duration: 140 } }
                                            }

                                            Rectangle {
                                                visible: sumiWin.wsId > 0
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                width: sumiWin.wsId >= 10 ? 15 : 12
                                                height: 12
                                                radius: 2
                                                color: "#EB040406"
                                                border.width: 1
                                                border.color: sumiWin.focused ? tb.accentColor : "#26FFFFFF"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(sumiWin.wsId)
                                                    color: sumiWin.focused ? tb.accentColor : "#F0FFFFFF"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: sumiWinMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: function(ev) {
                                                    if (!modelData) return;
                                                    if (ev.button === Qt.MiddleButton)
                                                        tb.closeWindow(modelData.address);
                                                    else if (ev.button === Qt.RightButton)
                                                        tb.fullscreenWindow(modelData.address);
                                                    else
                                                        tb.focusWindow(modelData.address);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // MPRIS Media (left of center in Sumi-Ink)
                            Item {
                                id: sumiMediaBox
                                readonly property var pl: tb.activePlayer()
                                readonly property bool active: pl !== null && (pl.trackTitle || "") !== ""
                                visible: active
                                Layout.fillHeight: true
                                Layout.preferredWidth: active ? (sumiMediaTxt.implicitWidth + 26) : 0

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: "#14FFFFFF"
                                }

                                Text {
                                    id: sumiMediaTxt
                                    anchors.centerIn: parent
                                    text: {
                                        if (!sumiMediaBox.active) return "";
                                        var prefix = sumiMediaBox.pl.isPlaying ? "♪  " : "‖  ";
                                        return prefix + tb.mediaLabel(sumiMediaBox.pl, 28);
                                    }
                                    color: sumiMediaMa.containsMouse ? tb.accentColor : ((sumiMediaBox.pl && sumiMediaBox.pl.isPlaying) ? tb.fgPrimary : "#7a7572")
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.italic: sumiMediaBox.pl ? !sumiMediaBox.pl.isPlaying : false
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: sumiMediaMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        if (!sumiMediaBox.active) return;
                                        var p = sumiMediaBox.mapToItem(null, Math.round(sumiMediaBox.width / 2), 0);
                                        tb.mediaHoverEnter(barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight);
                                    }
                                    onExited: tb.mediaHoverExit()
                                    onClicked: function(ev) {
                                        var pl = sumiMediaBox.pl;
                                        if (ev.button === Qt.RightButton) { if (pl) pl.next(); }
                                        else if (ev.button === Qt.MiddleButton) { if (pl) pl.togglePlaying(); }
                                        else tb.toggleMusic();
                                    }
                                }
                            }
                        }

                        // CENTER: Monospace Clock HH:MM | MM.DD
                        Item {
                            id: sumiClockPill
                            anchors.centerIn: parent
                            height: parent.height
                            width: sumiClockRow.implicitWidth + 32

                            Row {
                                id: sumiClockRow
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: tb.formatTime()
                                    color: tb.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                Text {
                                    text: "|"
                                    color: tb.accentColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    font.bold: true
                                }

                                Text {
                                    text: tb.formatNumDate()
                                    color: tb.fgPrimary
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    var p = sumiClockPill.mapToItem(null, Math.round(sumiClockPill.width / 2), 0);
                                    tb.widgetHoverEnter("clock", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                }
                                onExited: tb.widgetHoverExit()
                                onClicked: function(ev) {
                                    if (ev.button === Qt.RightButton) {
                                        tb.toggleClock();
                                    } else {
                                        var p = sumiClockPill.mapToItem(null, Math.round(sumiClockPill.width / 2), 0);
                                        tb.pinWidget("clock", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                }
                            }
                        }

                        // RIGHT: Volume · Network · Battery · Tray · Notifications
                        RowLayout {
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            spacing: 0

                            // Volume
                            Rectangle {
                                id: sumiVolPill
                                Layout.fillHeight: true
                                Layout.preferredWidth: sumiVolRow.implicitWidth + 20
                                color: sumiVolMa.containsMouse ? "#0FFFFFFF" : "transparent"

                                Row {
                                    id: sumiVolRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        text: tb.volIcon()
                                        color: tb.volMuted ? "#7a7572" : tb.fgPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    Text {
                                        text: tb.volMuted ? "MUTE" : (tb.volPct + "%")
                                        color: tb.volMuted ? "#7a7572" : tb.fgPrimary
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                    }
                                }

                                MouseArea {
                                    id: sumiVolMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = sumiVolPill.mapToItem(null, Math.round(sumiVolPill.width / 2), 0);
                                        tb.widgetHoverEnter("audio", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.MiddleButton || ev.button === Qt.RightButton) tb.toggleMute();
                                        else tb.toggleAudio();
                                    }
                                    onWheel: function(w) {
                                        var step = (w.angleDelta.y > 0) ? 0.05 : -0.05;
                                        tb.setVolumeFraction((tb.volPct / 100.0) + step);
                                    }
                                }
                            }

                            // Bluetooth
                            Rectangle {
                                id: sumiBtPill
                                Layout.fillHeight: true
                                Layout.preferredWidth: 30
                                color: sumiBtMa.containsMouse ? "#0FFFFFFF" : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.btIcon
                                    color: tb.btConnectedCount > 0 ? tb.accentColor : (tb.btPowered ? tb.fgPrimary : "#7a7572")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: sumiBtMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = sumiBtPill.mapToItem(null, Math.round(sumiBtPill.width / 2), 0);
                                        tb.widgetHoverEnter("bluetooth", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: tb.toggleBluetooth()
                                }
                            }

                            // Network
                            Rectangle {
                                id: sumiNetPill
                                Layout.fillHeight: true
                                Layout.preferredWidth: 34
                                color: sumiNetMa.containsMouse ? "#0FFFFFFF" : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.netInfo.icon
                                    color: tb.netInfo.connected ? tb.fgPrimary : "#7a7572"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                MouseArea {
                                    id: sumiNetMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = sumiNetPill.mapToItem(null, Math.round(sumiNetPill.width / 2), 0);
                                        tb.widgetHoverEnter("wifi", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.execSh("nm-connection-editor");
                                        else tb.toggleWifi();
                                    }
                                }
                            }

                            // Battery
                            Rectangle {
                                id: sumiBatPill
                                readonly property bool crit: !tb.batCharging && tb.batPct >= 0 && tb.batPct <= 12
                                readonly property bool warn: !tb.batCharging && tb.batPct > 12 && tb.batPct <= 25
                                visible: tb.batPct >= 0
                                Layout.fillHeight: true
                                Layout.preferredWidth: sumiBatRow.implicitWidth + 20
                                color: crit ? tb.accentColor : (sumiBatMa.containsMouse ? "#0FFFFFFF" : "transparent")

                                Row {
                                    id: sumiBatRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        text: tb.batIcon()
                                        color: sumiBatPill.crit ? "#ffffff" : (tb.batCharging ? "#4ade80" : (sumiBatPill.warn ? "#f59e0b" : tb.fgPrimary))
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    Text {
                                        text: tb.batPct + "%"
                                        color: sumiBatPill.crit ? "#ffffff" : (tb.batCharging ? "#4ade80" : (sumiBatPill.warn ? "#f59e0b" : tb.fgPrimary))
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                    }
                                }

                                MouseArea {
                                    id: sumiBatMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = sumiBatPill.mapToItem(null, Math.round(sumiBatPill.width / 2), 0);
                                        tb.widgetHoverEnter("battery", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: {
                                        var p = sumiBatPill.mapToItem(null, Math.round(sumiBatPill.width / 2), 0);
                                        tb.pinWidget("battery", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                }
                            }

                            // Live Pomodoro Countdown (auto-hides when idle)
                            Rectangle {
                                visible: tb.focusLabel !== ""
                                Layout.fillHeight: true
                                Layout.preferredWidth: visible ? (sumiFocRow.implicitWidth + 20) : 0
                                color: tb.focusRunning ? tb.aTint(0.133) : (sumiFocMa.containsMouse ? "#12FFFFFF" : "transparent")

                                Rectangle {
                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                    width: 1; color: "#14FFFFFF"
                                }

                                Row {
                                    id: sumiFocRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰔟"
                                        color: tb.focusRunning ? tb.accentColor : "#9e9a93"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.focusLabel
                                        color: tb.fgPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: tb.focusRunning
                                    }
                                }

                                MouseArea {
                                    id: sumiFocMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.toggleFocusRun();
                                        else tb.toggleFocus();
                                    }
                                }
                            }

                            // Caffeine Toggle (Stay Awake / Auto Sleep)
                            Rectangle {
                                Layout.fillHeight: true
                                Layout.preferredWidth: 34
                                color: tb.caffeineActive ? tb.aTint(0.141) : (sumiCafMa.containsMouse ? "#12FFFFFF" : "transparent")
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Rectangle {
                                    anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                    width: 1; color: "#14FFFFFF"
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.caffeineActive ? "󰅶" : "󰛊"
                                    color: tb.caffeineActive ? tb.accentColor : (sumiCafMa.containsMouse ? tb.fgPrimary : "#7a7572")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                MouseArea {
                                    id: sumiCafMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: tb.toggleCaffeine()
                                }
                            }

                            // System Tray (background apps: Discord, qBittorrent, Remmina, OBS, etc.)
                            TrayStrip {
                                fullHeightDivider: true
                                dividerColor: "#14FFFFFF"
                                hoverBg: "#18FFFFFF"
                                activeBg: tb.aTint(0.157)
                                accentColor: tb.accentColor
                                textColor: tb.fgPrimary
                                pillRadius: 2
                                itemWidth: 26
                                itemHeight: 26
                                horizontalPadding: 6
                                onOpenMenu: function(item, ax) { tb.openTrayMenu(item, ax); }
                            }

                            // Notification Bell
                            Rectangle {
                                readonly property bool hasUnread: !tb.dndActive && tb.unreadCount > 0
                                Layout.fillHeight: true
                                Layout.preferredWidth: sumiBellRow.implicitWidth + 28
                                color: sumiBellMa.containsMouse ? tb.aTint(0.161) : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 1
                                    color: "#14FFFFFF"
                                }

                                Row {
                                    id: sumiBellRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.dndActive ? "󰂛" : (tb.noPopupsActive ? "󰂟" : (tb.unreadCount > 0 ? "󱅫" : "󰂚"))
                                        color: sumiBellMa.containsMouse ? tb.fgPrimary : (parent.parent.hasUnread ? tb.accentColor : "#7a7572")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 14
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: parent.parent.hasUnread
                                        text: String(tb.unreadCount)
                                        color: sumiBellMa.containsMouse ? tb.fgPrimary : tb.accentColor
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    id: sumiBellMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.toggleDnd();
                                        else tb.toggleNotifications();
                                    }
                                }
                            }
                        }
                    }

                    // =====================================================
                    // THEME 2: MONOLITH — UNIFIED FLOATING SMOKED-GLASS BAR
                    // =====================================================
                    Rectangle {
                        visible: tb.isMonolith
                        anchors.fill: parent
                        radius: 14
                        color: tb.bgTint(0.86)
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        // Subtle inset top specular highlight
                        Rectangle {
                            anchors.top: parent.top
                            anchors.topMargin: 1
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            height: 1
                            color: "#12FFFFFF"
                        }

                        // LEFT: Launcher Orb + App Taskbar
                        RowLayout {
                            anchors.left: parent.left
                            anchors.leftMargin: 6
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            spacing: 6

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 26
                                radius: 9
                                color: monoEmblemMa.containsMouse ? tb.accentColor : "#12FFFFFF"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "✦"
                                    color: monoEmblemMa.containsMouse ? tb.fgOnAccent : tb.accentColor
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                MouseArea {
                                    id: monoEmblemMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton)
                                            tb.togglePower();
                                        else if (ev.button === Qt.MiddleButton)
                                            tb.openThemePicker();
                                        else
                                            tb.toggleLauncher();
                                    }
                                }
                            }

                            RowLayout {
                                spacing: 4

                                Repeater {
                                    model: tb.isMonolith ? Hyprland.toplevels.values : []

                                    delegate: Item {
                                        id: monoWin
                                        required property var modelData
                                        readonly property var ipcObj: modelData ? (modelData.lastIpcObject || {}) : {}
                                        readonly property string cls: ipcObj.class || ipcObj.initialClass || ((modelData && modelData.wayland) ? (modelData.wayland.appId || "") : "")
                                        readonly property string ico: tb.resolveIcon(cls)
                                        readonly property bool focused: modelData ? modelData.activated : false
                                        readonly property int wsId: (modelData && modelData.workspace) ? modelData.workspace.id : 0
                                        readonly property bool valid: modelData && modelData.workspace && modelData.workspace.id > 0

                                        visible: valid
                                        Layout.preferredWidth: valid ? 32 : 0
                                        Layout.preferredHeight: 26

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 9
                                            color: monoWin.focused ? tb.aTint(0.12) : (monoWinMa.containsMouse ? "#14FFFFFF" : "transparent")
                                            Behavior on color { ColorAnimation { duration: 140 } }

                                            IconImage {
                                                anchors.centerIn: parent
                                                visible: monoWin.ico !== ""
                                                source: monoWin.ico
                                                implicitSize: 18
                                                opacity: monoWin.focused ? 1.0 : (monoWinMa.containsMouse ? 1.0 : 0.62)
                                                mipmap: true
                                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                            }

                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: monoWin.focused ? 16 : 0
                                                height: 2
                                                radius: 1
                                                color: tb.accentColor
                                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                                            }

                                            Rectangle {
                                                visible: monoWin.wsId > 0
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                width: monoWin.wsId >= 10 ? 15 : 12
                                                height: 12
                                                radius: 3
                                                color: "#EB040406"
                                                border.width: 1
                                                border.color: monoWin.focused ? tb.accentColor : "#26FFFFFF"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(monoWin.wsId)
                                                    color: monoWin.focused ? tb.accentColor : "#F0FFFFFF"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: monoWinMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: function(ev) {
                                                    if (!modelData) return;
                                                    if (ev.button === Qt.MiddleButton)
                                                        tb.closeWindow(modelData.address);
                                                    else if (ev.button === Qt.RightButton)
                                                        tb.fullscreenWindow(modelData.address);
                                                    else
                                                        tb.focusWindow(modelData.address);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // CENTER: Clock + Auto-Expanding Media
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 10

                            Item {
                                id: monoClockPill
                                Layout.preferredWidth: monoClockRow.implicitWidth + 12
                                Layout.preferredHeight: 28

                                Row {
                                    id: monoClockRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.formatTime()
                                        color: tb.fgPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                        font.bold: true
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.formatNumDate()
                                        color: "#74706a"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = monoClockPill.mapToItem(null, Math.round(monoClockPill.width / 2), 0);
                                        tb.widgetHoverEnter("clock", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) {
                                            tb.toggleClock();
                                        } else {
                                            var p = monoClockPill.mapToItem(null, Math.round(monoClockPill.width / 2), 0);
                                            tb.pinWidget("clock", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                id: monoMediaBox
                                readonly property var pl: tb.activePlayer()
                                readonly property bool active: pl !== null && (pl.trackTitle || "") !== ""
                                visible: active
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: 14
                                    color: "#17FFFFFF"
                                }

                                Item {
                                    id: monoMediaBtn
                                    Layout.preferredWidth: Math.min(200, monoMediaTxt.implicitWidth + 4)
                                    Layout.preferredHeight: 28

                                    Text {
                                        id: monoMediaTxt
                                        anchors.centerIn: parent
                                        width: Math.min(implicitWidth, 196)
                                        elide: Text.ElideRight
                                        text: {
                                            if (!monoMediaBox.active) return "";
                                            var prefix = monoMediaBox.pl.isPlaying ? "♪ " : "‖ ";
                                            return prefix + tb.mediaLabel(monoMediaBox.pl, 24);
                                        }
                                        color: (monoMediaBox.pl && monoMediaBox.pl.isPlaying) ? tb.fgPrimary : "#b6b2aa"
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.italic: monoMediaBox.pl ? !monoMediaBox.pl.isPlaying : false
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            if (!monoMediaBox.active) return;
                                            var p = monoMediaBtn.mapToItem(null, Math.round(monoMediaBtn.width / 2), 0);
                                            tb.mediaHoverEnter(barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight);
                                        }
                                        onExited: tb.mediaHoverExit()
                                        onClicked: function(ev) {
                                            var pl = monoMediaBox.pl;
                                            if (ev.button === Qt.RightButton) { if (pl) pl.next(); }
                                            else if (ev.button === Qt.MiddleButton) { if (pl) pl.togglePlaying(); }
                                            else tb.toggleMusic();
                                        }
                                    }
                                }
                            }
                        }

                        // RIGHT: Volume · Network · Battery · Theme Mark · Notify Bell
                        RowLayout {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            spacing: 3

                            // Volume
                            Rectangle {
                                id: monoVolPill
                                Layout.preferredWidth: monoVolRow.implicitWidth + 16
                                Layout.preferredHeight: 26
                                radius: 9
                                color: monoVolMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Row {
                                    id: monoVolRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.volIcon()
                                        color: tb.volMuted ? "#dc2626" : (monoVolMa.containsMouse ? tb.accentColor : "#b6b2aa")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: !tb.volMuted
                                        text: tb.volPct + "%"
                                        color: monoVolMa.containsMouse ? tb.accentColor : "#b6b2aa"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }
                                }

                                MouseArea {
                                    id: monoVolMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = monoVolPill.mapToItem(null, Math.round(monoVolPill.width / 2), 0);
                                        tb.widgetHoverEnter("audio", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.MiddleButton || ev.button === Qt.RightButton) tb.toggleMute();
                                        else tb.toggleAudio();
                                    }
                                    onWheel: function(w) {
                                        var step = (w.angleDelta.y > 0) ? 0.05 : -0.05;
                                        tb.setVolumeFraction((tb.volPct / 100.0) + step);
                                    }
                                }
                            }

                            // Bluetooth
                            Rectangle {
                                id: monoBtPill
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 26
                                radius: 9
                                color: monoBtMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.btIcon
                                    color: tb.btConnectedCount > 0 ? tb.accentColor : (tb.btPowered ? (monoBtMa.containsMouse ? tb.accentColor : "#b6b2aa") : "#68655f")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: monoBtMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = monoBtPill.mapToItem(null, Math.round(monoBtPill.width / 2), 0);
                                        tb.widgetHoverEnter("bluetooth", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: tb.toggleBluetooth()
                                }
                            }

                            // Network
                            Rectangle {
                                id: monoNetPill
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 26
                                radius: 9
                                color: monoNetMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.netInfo.icon
                                    color: tb.netInfo.connected ? (monoNetMa.containsMouse ? tb.accentColor : "#b6b2aa") : "#68655f"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: monoNetMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = monoNetPill.mapToItem(null, Math.round(monoNetPill.width / 2), 0);
                                        tb.widgetHoverEnter("wifi", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.execSh("nm-connection-editor");
                                        else tb.toggleWifi();
                                    }
                                }
                            }

                            // Battery
                            Rectangle {
                                id: monoBatPill
                                readonly property bool crit: !tb.batCharging && tb.batPct >= 0 && tb.batPct <= 12
                                readonly property bool warn: !tb.batCharging && tb.batPct > 12 && tb.batPct <= 25
                                visible: tb.batPct >= 0
                                Layout.preferredWidth: monoBatRow.implicitWidth + 16
                                Layout.preferredHeight: 26
                                radius: 9
                                color: crit ? "#dc2626" : (monoBatMa.containsMouse ? "#14FFFFFF" : "transparent")
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Row {
                                    id: monoBatRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.batIcon()
                                        color: monoBatPill.crit ? "#ffffff" : (tb.batCharging ? "#4ade80" : (monoBatPill.warn ? "#f59e0b" : (monoBatMa.containsMouse ? tb.fgPrimary : "#b6b2aa")))
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.batPct + "%"
                                        color: monoBatPill.crit ? "#ffffff" : (tb.batCharging ? "#4ade80" : (monoBatPill.warn ? "#f59e0b" : (monoBatMa.containsMouse ? tb.fgPrimary : "#b6b2aa")))
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }
                                }

                                MouseArea {
                                    id: monoBatMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        var p = monoBatPill.mapToItem(null, Math.round(monoBatPill.width / 2), 0);
                                        tb.widgetHoverEnter("battery", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                    onExited: tb.widgetHoverExit()
                                    onClicked: {
                                        var p = monoBatPill.mapToItem(null, Math.round(monoBatPill.width / 2), 0);
                                        tb.pinWidget("battery", barWin.modelData, barWin.margins.left + Math.round(p.x), barWin.margins.top + barWin.implicitHeight, false);
                                    }
                                }
                            }

                            // Live Pomodoro Countdown (auto-hides when idle)
                            Rectangle {
                                visible: tb.focusLabel !== ""
                                Layout.preferredWidth: visible ? (monoFocRow.implicitWidth + 16) : 0
                                Layout.preferredHeight: 26
                                radius: 9
                                color: tb.focusRunning ? tb.accentColor : (monoFocMa.containsMouse ? "#1EFFFFFF" : "#10FFFFFF")

                                Row {
                                    id: monoFocRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "󰔟"
                                        color: tb.focusRunning ? tb.fgOnAccent : "#b6b2aa"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.focusLabel
                                        color: tb.focusRunning ? tb.fgOnAccent : tb.fgPrimary
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    id: monoFocMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.toggleFocusRun();
                                        else tb.toggleFocus();
                                    }
                                }
                            }

                            // Caffeine Toggle (Stay Awake / Auto Sleep)
                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 26
                                radius: 9
                                color: tb.caffeineActive ? tb.accentColor : (monoCafMa.containsMouse ? "#14FFFFFF" : "transparent")
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.caffeineActive ? "󰅶" : "󰛊"
                                    color: tb.caffeineActive ? tb.fgOnAccent : (monoCafMa.containsMouse ? tb.accentColor : "#7a766e")
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: monoCafMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: tb.toggleCaffeine()
                                }
                            }

                            // System Tray (background apps)
                            TrayStrip {
                                dividerColor: "#14FFFFFF"
                                hoverBg: "#18FFFFFF"
                                activeBg: "#26FFFFFF"
                                accentColor: tb.accentColor
                                textColor: "#b6b2aa"
                                pillRadius: 8
                                itemWidth: 24
                                itemHeight: 26
                                onOpenMenu: function(item, ax) { tb.openTrayMenu(item, ax + 10); }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 14
                                Layout.leftMargin: 3
                                Layout.rightMargin: 2
                                color: "#14FFFFFF"
                            }

                            // Theme Mark 零
                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 26
                                radius: 9
                                color: monoThemeMa.containsMouse ? tb.accentColor : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: tb.themeMark
                                    color: monoThemeMa.containsMouse ? tb.fgOnAccent : "#68655f"
                                    font.family: "Noto Sans CJK JP"
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: monoThemeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.toggleTheme();
                                        else tb.openThemePicker();
                                    }
                                }
                            }

                            // Notification Bell Pill
                            Rectangle {
                                id: monoBellPill
                                readonly property bool hasUnread: !tb.dndActive && tb.unreadCount > 0
                                Layout.preferredWidth: monoBellRow.implicitWidth + 18
                                Layout.preferredHeight: 26
                                radius: 9
                                color: hasUnread ? tb.accentColor : (monoBellMa.containsMouse ? "#24FFFFFF" : "#0FFFFFFF")
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    id: monoBellRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tb.dndActive ? "󰂛" : (tb.noPopupsActive ? "󰂟" : (tb.unreadCount > 0 ? "󱅫" : "󰂚"))
                                        color: monoBellPill.hasUnread ? tb.fgOnAccent : (tb.dndActive ? "#68655f" : (monoBellMa.containsMouse ? tb.accentColor : "#b6b2aa"))
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 13
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: monoBellPill.hasUnread
                                        text: String(tb.unreadCount)
                                        color: tb.fgOnAccent
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    id: monoBellMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) tb.toggleDnd();
                                        else tb.toggleNotifications();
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
