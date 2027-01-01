import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts

Item {
    id: mp

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color bgColor: "#F208080B"
    property color borderColor: "#16FFFFFF"
    property int panelRadius: 12

    signal toggleMusic()

    property bool mounted: false
    property bool closing: false
    property bool barHovered: false
    property bool popupHovered: false
    property bool seeking: false

    property var targetScreen: null
    property int anchorX: 960
    property int barBottomY: 44
    property int playerIndex: 0
    property var lengthCache: ({})
    property int lengthCacheRev: 0

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardWidth: 364
    readonly property int bridgeSize: 12
    readonly property int pad: 8
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int artRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property int btnRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    property bool sideMode: false

    readonly property color oledSurface: tokens ? tokens.surfaceGlass : "#F0050507"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color textPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color textSub: tokens ? tokens.fgSecondary : "#b4aea4"
    readonly property color textMuted: tokens ? tokens.fgMuted : "#7c766d"

    readonly property var validPlayers: {
        var list = Mpris.players ? Mpris.players.values : [];
        var res = [];
        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            if (p && (p.trackTitle || "") !== "") res.push(p);
        }
        return res;
    }

    readonly property var activePlayer: {
        var list = mp.validPlayers;
        if (list.length === 0) return null;
        if (mp.playerIndex >= 0 && mp.playerIndex < list.length) return list[mp.playerIndex];
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    readonly property int clampedLeft: {
        if (mp.sideMode) return Math.max(4, mp.anchorX);
        var sw = (mp.targetScreen && mp.targetScreen.width > 0) ? mp.targetScreen.width : 1920;
        var totalW = mp.cardWidth + mp.pad * 2;
        var desired = mp.anchorX - Math.round(totalW / 2);
        return Math.max(4, Math.min(sw - totalW - 4, desired));
    }

    readonly property int clampedTop: {
        if (!mp.sideMode) return mp.barBottomY;
        var sh = (mp.targetScreen && mp.targetScreen.height > 0) ? mp.targetScreen.height : 1080;
        return Math.max(12, Math.min(sh - 250, mp.barBottomY - 96));
    }

    function selectDefaultPlayer() {
        var list = mp.validPlayers;
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying) { mp.playerIndex = i; return; }
        }
        mp.playerIndex = 0;
    }

    function enterBar(scr, ax, bottomY, isSide) {
        if (mp.validPlayers.length === 0) return;
        mp.barHovered = true;
        if (scr) mp.targetScreen = scr;
        if (ax > 0) mp.anchorX = ax;
        if (bottomY > 0) mp.barBottomY = bottomY;
        mp.sideMode = (isSide !== undefined) ? !!isSide : (mp.anchorX > 0 && mp.anchorX < 90 && mp.barBottomY > 60);
        closeTimer.stop();
        unloadTimer.stop();
        if (mp.mounted) { mp.closing = false; return; }
        mp.selectDefaultPlayer();
        openTimer.restart();
    }

    function leaveBar() {
        mp.barHovered = false;
        openTimer.stop();
        if (mp.mounted && !mp.popupHovered && !mp.seeking) closeTimer.restart();
    }

    function closeNow() {
        openTimer.stop();
        closeTimer.stop();
        mp.barHovered = false;
        mp.popupHovered = false;
        mp.seeking = false;
        if (mp.mounted) {
            mp.closing = true;
            unloadTimer.restart();
        }
    }

    function formatDuration(sec) {
        if (isNaN(sec) || sec < 0) return "0:00";
        var s = Math.floor(sec);
        var hrs = Math.floor(s / 3600);
        var mins = Math.floor((s % 3600) / 60);
        var rem = s % 60;
        var remStr = rem < 10 ? ("0" + rem) : String(rem);
        if (hrs > 0) {
            var minStr = mins < 10 ? ("0" + mins) : String(mins);
            return hrs + ":" + minStr + ":" + remStr;
        }
        return mins + ":" + remStr;
    }

    function cycleLoop(p) {
        if (!p || !p.loopSupported) return;
        if (p.loopState === MprisLoopState.None) p.loopState = MprisLoopState.Playlist;
        else if (p.loopState === MprisLoopState.Playlist) p.loopState = MprisLoopState.Track;
        else p.loopState = MprisLoopState.None;
    }

    function openPlayerApp(p) {
        mp.closeNow();
        if (p && p.canRaise) p.raise();
        else mp.toggleMusic();
    }

    function trackCacheKey(p) {
        if (!p) return "";
        var title = (p.trackTitle || "").trim();
        if (title === "") return "";
        return (p.dbusName || p.identity || "") + "|" + title + "|" + (p.trackArtist || "").trim();
    }

    function rawPlayerLength(p) {
        if (!p) return 0;
        if (p.lengthSupported && !isNaN(p.length) && p.length > 0) return p.length;
        if (p.metadata && p.metadata["mpris:length"] !== undefined) {
            var us = Number(p.metadata["mpris:length"]);
            if (!isNaN(us) && us >= 1000000) return us / 1000000.0;
        }
        return 0;
    }

    function rememberLength(p) {
        var key = mp.trackCacheKey(p);
        if (key === "") return;
        var len = mp.rawPlayerLength(p);
        if (len > 0 && mp.lengthCache[key] !== len) {
            var next = Object.assign({}, mp.lengthCache);
            var keys = Object.keys(next);
            if (keys.length > 24) delete next[keys[0]];
            next[key] = len;
            mp.lengthCache = next;
            mp.lengthCacheRev++;
        }
    }

    onThemeIdChanged: closeNow()
    onActivePlayerChanged: rememberLength(activePlayer)

    Connections {
        target: mp.activePlayer
        function onLengthChanged() { mp.rememberLength(mp.activePlayer); }
        function onLengthSupportedChanged() { mp.rememberLength(mp.activePlayer); }
        function onMetadataChanged() { mp.rememberLength(mp.activePlayer); }
        function onTrackTitleChanged() { mp.rememberLength(mp.activePlayer); }
        function onTrackChanged() { mp.rememberLength(mp.activePlayer); }
    }

    onValidPlayersChanged: {
        if (mp.validPlayers.length === 0 && mp.mounted) mp.closeNow();
        else if (mp.playerIndex >= mp.validPlayers.length) mp.selectDefaultPlayer();
    }

    Timer {
        id: openTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (mp.barHovered && mp.validPlayers.length > 0) {
                mp.closing = false;
                mp.mounted = true;
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!mp.barHovered && !mp.popupHovered && !mp.seeking) {
                mp.closing = true;
                unloadTimer.restart();
            }
        }
    }

    Timer {
        id: unloadTimer
        interval: 160
        repeat: false
        onTriggered: {
            if (mp.closing) {
                mp.mounted = false;
                mp.closing = false;
            }
        }
    }

    LazyLoader {
        active: mp.mounted

        PanelWindow {
            id: popWin
            screen: mp.targetScreen

            WlrLayershell.namespace: "quickshell-media"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors { top: true; left: true }
            margins { top: mp.clampedTop; left: mp.clampedLeft }

            readonly property var pl: mp.activePlayer
            readonly property bool playing: pl !== null && pl.isPlaying
            readonly property real effectiveLength: {
                var _rev = mp.lengthCacheRev;
                if (!pl) return 0;
                var raw = mp.rawPlayerLength(pl);
                if (raw > 0) return raw;
                var key = mp.trackCacheKey(pl);
                return (key !== "" && mp.lengthCache[key] > 0) ? mp.lengthCache[key] : 0;
            }
            readonly property bool hasLength: effectiveLength > 0
            readonly property bool canSeek: hasLength && pl !== null && pl.canSeek
            readonly property bool hasVolume: pl !== null && pl.volumeSupported
            readonly property real safeVol: (pl && hasVolume && !isNaN(pl.volume)) ? Math.max(0, Math.min(1, pl.volume)) : 1.0
            readonly property string artUrl: {
                if (!pl) return "";
                if (pl.trackArtUrl && String(pl.trackArtUrl) !== "") return String(pl.trackArtUrl);
                if (pl.metadata && pl.metadata["mpris:artUrl"] && String(pl.metadata["mpris:artUrl"]) !== "")
                    return String(pl.metadata["mpris:artUrl"]);
                var pageUrl = (pl.metadata && pl.metadata["xesam:url"]) ? String(pl.metadata["xesam:url"]) : "";
                var yt = pageUrl.match(/(?:youtube\.com\/watch\?[^#]*v=|youtu\.be\/|youtube\.com\/shorts\/)([A-Za-z0-9_-]{11})/);
                if (yt && yt[1]) return "https://i.ytimg.com/vi/" + yt[1] + "/mqdefault.jpg";
                return "";
            }
            readonly property string cleanTitle: {
                var t = (pl && pl.trackTitle) ? pl.trackTitle.trim() : "";
                if (t === "") return "Nothing playing";
                return t.replace(/\s*\|\s*(YouTube Music|YouTube|Spotify|SoundCloud)$/i, "").trim();
            }
            readonly property string subtitleText: {
                if (!pl) return "";
                var a = pl.trackArtist || "";
                var alb = pl.trackAlbum || "";
                if (a !== "" && alb !== "" && alb !== pl.trackTitle) return a + " · " + alb;
                if (a !== "") return a;
                if (alb !== "") return alb;
                var m = (pl.trackTitle || "").match(/\s*\|\s*(YouTube Music|YouTube|Spotify|SoundCloud)$/i);
                return m ? m[1] : "";
            }

            property real livePos: (pl && pl.positionSupported) ? Math.max(0, pl.position) : 0

            function syncPos(resetIfUnsupported) {
                if (mp.seeking) return;
                if (popWin.pl && popWin.pl.positionSupported) {
                    var p = popWin.pl.position;
                    popWin.livePos = (isNaN(p) || p < 0) ? 0 : p;
                } else if (resetIfUnsupported || !popWin.pl) {
                    popWin.livePos = 0;
                }
            }

            onPlChanged: { mp.rememberLength(pl); syncPos(true); }

            Timer {
                interval: 500
                running: mp.mounted && !mp.closing && popWin.playing && popWin.hasLength
                repeat: true
                onTriggered: {
                    if (popWin.pl && popWin.pl.positionSupported) popWin.syncPos(false);
                    else if (!mp.seeking) popWin.livePos = Math.min(popWin.effectiveLength, popWin.livePos + 0.5);
                }
            }

            readonly property int cardH: Math.ceil(cardCol.implicitHeight) + 32
            implicitWidth: mp.cardWidth + (mp.sideMode ? (mp.bridgeSize + mp.pad) : (mp.pad * 2))
            implicitHeight: cardH + (mp.sideMode ? (mp.pad * 2) : (mp.bridgeSize + mp.pad))

            mask: Region { item: hoverRoot }

            Item {
                id: hoverRoot
                anchors.fill: parent

                HoverHandler {
                    onHoveredChanged: {
                        mp.popupHovered = hovered;
                        if (hovered) {
                            closeTimer.stop();
                            unloadTimer.stop();
                            mp.closing = false;
                        } else if (!mp.barHovered && !mp.seeking) {
                            closeTimer.restart();
                        }
                    }
                }

                ClippingRectangle {
                    id: card
                    x: mp.sideMode ? mp.bridgeSize : mp.pad
                    y: mp.sideMode ? mp.pad : mp.bridgeSize
                    width: mp.cardWidth
                    height: popWin.cardH
                    radius: mp.cardRadius
                    color: mp.oledSurface
                    border.width: 1
                    border.color: mp.hairline

                    opacity: mp.closing ? 0 : 1
                    scale: mp.closing ? 0.97 : 1.0
                    Behavior on opacity { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }

                    // Subtle cached ambient art wash (zero MultiEffect, reuses same texture cache)
                    Image {
                        anchors.fill: parent
                        source: popWin.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        sourceSize: Qt.size(144, 144)
                        opacity: status === Image.Ready ? 0.14 : 0.0
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#7008080B" }
                            GradientStop { position: 0.55; color: "#E408080B" }
                            GradientStop { position: 1.0; color: "#F608080B" }
                        }
                    }

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 14

                        // Multi-player switcher (only when 2+ players exist)
                        Row {
                            visible: mp.validPlayers.length > 1
                            spacing: 4

                            Repeater {
                                model: mp.validPlayers

                                delegate: Rectangle {
                                    id: pTab
                                    required property var modelData
                                    required property int index
                                    readonly property bool active: index === mp.playerIndex
                                    width: pTabTxt.implicitWidth + 16
                                    height: 22
                                    radius: mp.btnRadius
                                    color: active ? "#18FFFFFF" : (pTabMa.containsMouse ? "#0CFFFFFF" : "transparent")

                                    Text {
                                        id: pTabTxt
                                        anchors.centerIn: parent
                                        text: (pTab.modelData && pTab.modelData.identity) ? pTab.modelData.identity : ("Player " + (pTab.index + 1))
                                        color: pTab.active ? mp.textPrimary : mp.textMuted
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: pTab.active ? Font.DemiBold : Font.Normal
                                    }

                                    MouseArea {
                                        id: pTabMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mp.playerIndex = pTab.index
                                    }
                                }
                            }
                        }

                        // Hero row: generous 72px album art + typography + quiet studio button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            ClippingRectangle {
                                visible: popWin.artUrl !== "" && artImg.status !== Image.Error
                                Layout.preferredWidth: 72
                                Layout.preferredHeight: 72
                                radius: mp.artRadius
                                color: "#14FFFFFF"

                                Image {
                                    id: artImg
                                    anchors.fill: parent
                                    source: popWin.artUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    sourceSize: Qt.size(144, 144)
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: artImg.status !== Image.Ready
                                    text: "♪"
                                    color: mp.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 24
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mp.openPlayerApp(popWin.pl)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 4

                                Text {
                                    Layout.fillWidth: true
                                    text: popWin.cleanTitle
                                    color: titleMa.containsMouse ? mp.accentColor : mp.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight

                                    MouseArea {
                                        id: titleMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mp.openPlayerApp(popWin.pl)
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: popWin.subtitleText !== ""
                                    text: popWin.subtitleText
                                    color: mp.textSub
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                            }

                            // Quiet borderless Studio trigger
                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                Layout.alignment: Qt.AlignTop
                                radius: mp.btnRadius
                                color: studioMa.containsMouse ? "#16FFFFFF" : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰎈"
                                    color: studioMa.containsMouse ? mp.textPrimary : mp.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                MouseArea {
                                    id: studioMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mp.toggleMusic()
                                }
                            }
                        }

                        // Seek scrubber (shown only when duration is exposed)
                        ColumnLayout {
                            visible: popWin.hasLength
                            Layout.fillWidth: true
                            spacing: 2

                            PrecisionFader {
                                Layout.fillWidth: true
                                value: popWin.effectiveLength > 0 ? Math.max(0, Math.min(1, popWin.livePos / popWin.effectiveLength)) : 0
                                accentColor: mp.accentColor
                                railHeight: 3
                                notchHeight: 10
                                enabled: popWin.canSeek
                                onDraggingChanged: {
                                    mp.seeking = dragging;
                                    if (!dragging && !mp.barHovered && !mp.popupHovered) closeTimer.restart();
                                }
                                onMoved: function(v) {
                                    if (!popWin.pl || !popWin.canSeek) return;
                                    var targetSec = v * popWin.effectiveLength;
                                    popWin.livePos = targetSec;
                                    if (popWin.pl.positionSupported) popWin.pl.position = targetSec;
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: mp.formatDuration(popWin.livePos)
                                    color: mp.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: mp.formatDuration(popWin.effectiveLength)
                                    color: mp.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // Tactile Transport Row (borderless secondary, crisp solid primary Play)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                visible: popWin.pl !== null && popWin.pl.shuffleSupported
                                Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: mp.btnRadius
                                color: shufMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "󰒟"; color: (popWin.pl && popWin.pl.shuffle) ? mp.accentColor : mp.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
                                MouseArea { id: shufMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (popWin.pl && popWin.pl.shuffleSupported) popWin.pl.shuffle = !popWin.pl.shuffle }
                            }

                            Rectangle {
                                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: mp.btnRadius
                                color: prevMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "󰒮"; color: prevMa.containsMouse ? mp.textPrimary : mp.textSub; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
                                MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (popWin.pl && popWin.pl.canGoPrevious) popWin.pl.previous() }
                            }

                            Rectangle {
                                Layout.preferredWidth: 36; Layout.preferredHeight: 36
                                radius: mp.isSumi ? 4 : 18
                                color: mp.accentColor
                                opacity: playMa.pressed ? 0.85 : 1.0
                                scale: playMa.pressed ? 0.94 : 1.0
                                Behavior on scale { NumberAnimation { duration: Motion.fast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: popWin.playing ? "󰏤" : "󰐊"
                                    color: mp.fgOnAccent
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }
                                MouseArea {
                                    id: playMa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: if (popWin.pl && popWin.pl.canTogglePlaying) popWin.pl.togglePlaying()
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: mp.btnRadius
                                color: nextMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "󰒭"; color: nextMa.containsMouse ? mp.textPrimary : mp.textSub; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
                                MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (popWin.pl && popWin.pl.canGoNext) popWin.pl.next() }
                            }

                            Rectangle {
                                visible: popWin.pl !== null && popWin.pl.loopSupported
                                Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: mp.btnRadius
                                color: loopMa.containsMouse ? "#14FFFFFF" : "transparent"
                                Text { anchors.centerIn: parent; text: (popWin.pl && popWin.pl.loopState === MprisLoopState.Track) ? "󰑘" : "󰑖"; color: (popWin.pl && popWin.pl.loopState !== MprisLoopState.None) ? mp.accentColor : mp.textMuted; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14 }
                                MouseArea { id: loopMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mp.cycleLoop(popWin.pl) }
                            }

                            Item { Layout.fillWidth: true }

                            RowLayout {
                                visible: popWin.hasVolume
                                Layout.preferredWidth: 108
                                spacing: 6

                                Text {
                                    text: popWin.safeVol <= 0.01 ? "󰝟" : "󰕾"
                                    color: mp.textMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }

                                PrecisionFader {
                                    Layout.fillWidth: true
                                    value: popWin.safeVol
                                    muted: popWin.safeVol <= 0.01
                                    accentColor: mp.accentColor
                                    railHeight: 3
                                    notchHeight: 10
                                    onDraggingChanged: {
                                        mp.seeking = dragging;
                                        if (!dragging && !mp.barHovered && !mp.popupHovered) closeTimer.restart();
                                    }
                                    onMoved: function(v) {
                                        if (popWin.pl && popWin.pl.volumeSupported) popWin.pl.volume = v;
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
