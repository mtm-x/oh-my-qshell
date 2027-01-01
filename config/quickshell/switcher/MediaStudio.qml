import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Item {
    id: ms

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color bgColor: "#F4040406"
    property color borderColor: "#1AFFFFFF"
    property int panelRadius: 10

    // Overlay visibility (0 KB RAM until first open, then instant <5ms reopen)
    property bool open: false
    property bool closing: false
    property bool _everOpened: false
    property bool _cavaWarm: false
    property int playerIndex: 0

    // Local tmpfs cache for YouTube/YTM cover art (prefetched on track change = 0ms image load on SUPER+M)
    property string cachedYtId: ""
    property string cachedYtArtUrl: ""
    readonly property string activeYtId: {
        var p = ms.activePlayer;
        if (!p || !p.metadata || !p.metadata["xesam:url"]) return "";
        var u = String(p.metadata["xesam:url"]);
        var m = u.match(/(?:youtube\.com\/watch\?[^#]*v=|youtu\.be\/|youtube\.com\/shorts\/)([A-Za-z0-9_-]{11})/);
        return (m && m[1]) ? m[1] : "";
    }

    onActiveYtIdChanged: {
        var id = ms.activeYtId;
        if (id === "") {
            ms.cachedYtId = "";
            ms.cachedYtArtUrl = "";
            return;
        }
        if (id === ms.cachedYtId && ms.cachedYtArtUrl !== "") return;
        ytArtProc.running = false;
        ytArtProc.targetId = id;
        ytArtProc.command = [
            "sh", "-c",
            "d=/tmp/qs-yt-art; mkdir -p \"$d\"; f=\"$d/$1.jpg\"; " +
            "[ -s \"$f\" ] || curl -fsSL --max-time 4 \"https://i.ytimg.com/vi/$1/mqdefault.jpg\" -o \"$f.tmp\" && [ -s \"$f.tmp\" ] && mv -f \"$f.tmp\" \"$f\" || true; " +
            "[ -s \"$f\" ] && printf '%s\\n' \"$f\"",
            "sh", id
        ];
        ytArtProc.running = true;
    }

    Process {
        id: ytArtProc
        property string targetId: ""
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                var p = line.trim();
                if (p !== "" && ytArtProc.targetId === ms.activeYtId) {
                    ms.cachedYtId = ytArtProc.targetId;
                    ms.cachedYtArtUrl = "file://" + p;
                }
            }
        }
    }

    // Caches kept across open/close cycles
    property var lengthCache: ({})
    property int lengthCacheRev: 0

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)

    readonly property color oledSurface: tokens ? tokens.surfaceModal : "#E0050507"
    readonly property color innerSurface: "#10FFFFFF"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color textPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color textSub: tokens ? tokens.fgSecondary : "#b4aea4"
    readonly property color textMuted: tokens ? tokens.fgMuted : "#7c766d"

    readonly property var validPlayers: {
        var list = Mpris.players ? Mpris.players.values : [];
        var res = [];
        for (var i = 0; i < list.length; i++) {
            var p = list[i];
            if (p && ((p.trackTitle || "") !== "" || p.isPlaying))
                res.push(p);
        }
        return res;
    }

    readonly property var activePlayer: {
        var list = ms.validPlayers;
        if (list.length === 0) return null;
        if (ms.playerIndex >= 0 && ms.playerIndex < list.length)
            return list[ms.playerIndex];
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    function selectDefaultPlayer() {
        var list = ms.validPlayers;
        for (var i = 0; i < list.length; i++) {
            if (list[i].isPlaying) {
                ms.playerIndex = i;
                return;
            }
        }
        ms.playerIndex = 0;
    }

    function toggle() {
        if (ms.open && !ms.closing) close();
        else openStudio();
    }

    function openStudio() {
        closeUnloadTimer.stop();
        cavaCooldownTimer.stop();
        ms.selectDefaultPlayer();
        ms._everOpened = true;
        ms._cavaWarm = true;
        ms.closing = false;
        ms.open = true;
    }

    function close() {
        if (!ms.open || ms.closing) return;
        ms.closing = true;
        closeUnloadTimer.restart();
        cavaCooldownTimer.restart();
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
        if (p.loopState === MprisLoopState.None)
            p.loopState = MprisLoopState.Playlist;
        else if (p.loopState === MprisLoopState.Playlist)
            p.loopState = MprisLoopState.Track;
        else
            p.loopState = MprisLoopState.None;
    }

    function openPlayerApp(p) {
        if (p && p.canRaise) {
            ms.close();
            p.raise();
        }
    }

    function trackCacheKey(p) {
        if (!p) return "";
        var md = p.metadata || {};
        var url = md["xesam:url"] ? String(md["xesam:url"]) : "";
        if (url !== "") return (p.dbusName || p.identity || "") + "|" + url;
        var title = (p.trackTitle || "").trim();
        if (title === "") return "";
        return (p.dbusName || p.identity || "") + "|" + title + "|" + (p.trackArtist || "").trim();
    }

    function rawPlayerLength(p) {
        if (!p) return 0;
        if (p.lengthSupported && !isNaN(p.length) && p.length > 0)
            return p.length;
        if (p.metadata && p.metadata["mpris:length"] !== undefined) {
            var us = Number(p.metadata["mpris:length"]);
            if (!isNaN(us) && us >= 1000000) return us / 1000000.0;
        }
        return 0;
    }

    function cacheLength(key, len) {
        if (key === "" || len <= 0 || ms.lengthCache[key] === len) return;
        var next = Object.assign({}, ms.lengthCache);
        var keys = Object.keys(next);
        if (keys.length > 24) delete next[keys[0]];
        next[key] = len;
        ms.lengthCache = next;
        ms.lengthCacheRev++;
    }

    function rememberLength(p) {
        var key = ms.trackCacheKey(p);
        var len = ms.rawPlayerLength(p);
        if (key !== "" && len > 0) ms.cacheLength(key, len);
    }

    // ── MPRIS position tracker (handles Firefox/Zen reporting Position=0 after seeks) ──
    property var posAnchor: null

    function anchorPos(a) {
        return a.pos + (a.playing ? (Date.now() - a.at) / 1000 : 0);
    }

    function setPositionAnchor(p, pos) {
        var key = ms.trackCacheKey(p);
        if (!p || key === "") { ms.posAnchor = null; return; }
        ms.posAnchor = { key: key, pos: Math.max(0, pos), at: Date.now(), playing: p.isPlaying };
    }

    function trackedPosition(p) {
        if (!p) return -1;
        var a = ms.posAnchor;
        if (a && a.key === ms.trackCacheKey(p)) return ms.anchorPos(a);
        if (p.positionSupported) {
            var v = p.position;
            return (isNaN(v) || v < 0) ? 0 : v;
        }
        return -1;
    }

    Connections {
        target: ms.activePlayer
        function onIsPlayingChanged() {
            var p = ms.activePlayer;
            var a = ms.posAnchor;
            if (p && a && a.key === ms.trackCacheKey(p))
                ms.posAnchor = { key: a.key, pos: ms.anchorPos(a), at: Date.now(), playing: p.isPlaying };
        }
    }

    Process {
        id: seekedMon
        readonly property string busName: {
            var n = ms.activePlayer ? String(ms.activePlayer.dbusName || "") : "";
            if (n === "") return "";
            return n.indexOf("org.mpris.MediaPlayer2.") === 0 ? n : "org.mpris.MediaPlayer2." + n;
        }
        command: ["dbus-monitor", "--session",
            "type='signal',sender='" + busName + "',path='/org/mpris/MediaPlayer2',interface='org.mpris.MediaPlayer2.Player',member='Seeked'"]
        running: ms.open && busName !== ""
        onBusNameChanged: {
            seekedMon.running = false;
            seekedMon.running = Qt.binding(function() { return ms.open && seekedMon.busName !== ""; });
        }
        stdout: SplitParser {
            onRead: function(line) {
                var m = /^\s*int64\s+(-?\d+)/.exec(line);
                if (m) ms.setPositionAnchor(ms.activePlayer, Number(m[1]) / 1000000);
            }
        }
    }

    function setAbsolutePosition(p, sec) {
        if (!p || !p.canSeek || seekedMon.busName === "") return false;
        var raw = p.metadata ? p.metadata["mpris:trackid"] : undefined;
        if (raw === undefined || raw === null) return false;
        var str = String(raw);
        var tid = str.charAt(0) === "/" ? str : ((/"(\/[^"]*)"/.exec(str) || [])[1] || "");
        if (tid === "") return false;
        Quickshell.execDetached(["gdbus", "call", "--session",
            "-d", seekedMon.busName, "-o", "/org/mpris/MediaPlayer2",
            "-m", "org.mpris.MediaPlayer2.Player.SetPosition",
            tid, String(Math.round(Math.max(0, sec) * 1000000))]);
        return true;
    }

    // Read-only D-Bus probe for missing length/position (never calls Seek(0))
    property string primedKey: ""
    Process {
        id: probeProc
        property string targetKey: ""
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var p = ms.activePlayer;
                if (!p || probeProc.targetKey === "" || ms.trackCacheKey(p) !== probeProc.targetKey) return;
                var txt = this.text || "";
                var lm = /'mpris:length'\s*:\s*<(?:int64|uint64)?\s*(\d+)>/.exec(txt);
                if (lm) {
                    var us = Number(lm[1]);
                    if (!isNaN(us) && us >= 1000000) ms.cacheLength(probeProc.targetKey, us / 1000000.0);
                }
                var pm = /'Position'\s*:\s*<(?:int64|uint64)?\s*(\d+)>/.exec(txt);
                if (pm) {
                    var pus = Number(pm[1]);
                    if (!isNaN(pus) && pus > 0) ms.setPositionAnchor(p, pus / 1000000.0);
                }
            }
        }
    }

    function primePlayer(p, lengthKnown) {
        if (!p || seekedMon.busName === "") return;
        var key = ms.trackCacheKey(p);
        if (key === "" || key === ms.primedKey) return;
        var a = ms.posAnchor;
        var haveAnchor = a && a.key === key;
        var posSuspicious = !p.positionSupported || isNaN(p.position) || p.position < 1;
        if (lengthKnown && (haveAnchor || !posSuspicious)) return;
        ms.primedKey = key;
        probeProc.running = false;
        probeProc.targetKey = key;
        probeProc.command = ["gdbus", "call", "--session",
            "-d", seekedMon.busName, "-o", "/org/mpris/MediaPlayer2",
            "-m", "org.freedesktop.DBus.Properties.GetAll",
            "org.mpris.MediaPlayer2.Player"];
        probeProc.running = true;
    }

    function safeNodeVol(node) {
        if (!node || !node.audio) return 0;
        var v = node.audio.volume;
        return (isNaN(v) || v < 0) ? 0 : Math.min(1.0, v);
    }

    function setNodeVol(node, frac) {
        if (!node || !node.audio) return;
        var v = Math.max(0.0, Math.min(1.0, frac));
        if (v > 0 && node.audio.muted) node.audio.muted = false;
        node.audio.volume = v;
    }

    // 48-bar PipeWire cava backend kept warm while media is playing (eliminates ~900ms FFTW cold-start)
    readonly property int barCount: 48
    property var rawBins: []

    function resetRawBins() {
        var r = [];
        for (var i = 0; i < ms.barCount; i++) r.push(0);
        ms.rawBins = r;
    }

    function ingestCavaLine(line) {
        var trimmed = line.trim();
        if (trimmed === "") return;
        var parts = trimmed.split(";");
        var n = ms.barCount;
        if (ms.rawBins.length !== n) ms.resetRawBins();
        var out = ms.rawBins;
        var idx = 0;
        for (var i = 0; i < parts.length && idx < n; i++) {
            if (parts[i] === "") continue;
            var v = parseInt(parts[i], 10);
            if (isNaN(v)) continue;
            out[idx++] = Math.max(0, Math.min(1.0, v / 1000.0));
        }
        while (idx < n) out[idx++] = 0;
    }

    Timer {
        id: cavaCooldownTimer
        interval: 30000
        repeat: false
        onTriggered: if (!ms.open) ms._cavaWarm = false
    }

    Process {
        id: cavaProc
        running: ms.open || ms._cavaWarm
        command: [
            "sh", "-c",
            "command -v cava >/dev/null 2>&1 || exit 0\n" +
            "cfg=\"/tmp/qs-mediastudio-cava.conf\"\n" +
            "cat > \"$cfg\" <<'EOF'\n" +
            "[general]\n" +
            "framerate = 60\n" +
            "bars = 48\n" +
            "autosens = 1\n" +
            "sensitivity = 100\n" +
            "sleep_timer = 3\n" +
            "lower_cutoff_freq = 45\n" +
            "higher_cutoff_freq = 14000\n" +
            "[input]\n" +
            "method = pipewire\n" +
            "source = auto\n" +
            "[output]\n" +
            "method = raw\n" +
            "raw_target = /dev/stdout\n" +
            "data_format = ascii\n" +
            "ascii_max_range = 1000\n" +
            "channels = mono\n" +
            "[smoothing]\n" +
            "monstercat = 1\n" +
            "waves = 0\n" +
            "noise_reduction = 45\n" +
            "EOF\n" +
            "exec cava -p \"$cfg\"\n"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                if (ms.open && !ms.closing) ms.ingestCavaLine(line);
            }
        }
    }

    Timer {
        id: closeUnloadTimer
        interval: 150
        repeat: false
        onTriggered: {
            if (ms.closing) {
                ms.open = false;
                ms.closing = false;
                ms.resetRawBins();
            }
        }
    }

    onValidPlayersChanged: {
        if (ms.playerIndex >= ms.validPlayers.length)
            ms.selectDefaultPlayer();
    }

    LazyLoader {
        active: ms._everOpened || ms.open

        PanelWindow {
            id: studioWin
            visible: ms.open

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-mediastudio"
            WlrLayershell.keyboardFocus: ms.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            readonly property var pl: ms.activePlayer
            readonly property bool playing: pl !== null && pl.isPlaying
            readonly property real effectiveLength: {
                var _rev = ms.lengthCacheRev;
                if (!pl) return 0;
                var raw = ms.rawPlayerLength(pl);
                if (raw > 0) return raw;
                var key = ms.trackCacheKey(pl);
                return (key !== "" && ms.lengthCache[key] > 0) ? ms.lengthCache[key] : 0;
            }
            readonly property bool hasLength: effectiveLength > 0
            readonly property bool canSeek: hasLength && pl !== null && pl.canSeek
            readonly property string artUrl: {
                if (!pl) return "";
                if (pl.trackArtUrl && String(pl.trackArtUrl) !== "") return String(pl.trackArtUrl);
                if (pl.metadata && pl.metadata["mpris:artUrl"] && String(pl.metadata["mpris:artUrl"]) !== "")
                    return String(pl.metadata["mpris:artUrl"]);
                if (ms.activeYtId !== "" && ms.cachedYtId === ms.activeYtId && ms.cachedYtArtUrl !== "")
                    return ms.cachedYtArtUrl;
                if (ms.activeYtId !== "")
                    return "https://i.ytimg.com/vi/" + ms.activeYtId + "/mqdefault.jpg";
                return "";
            }
            readonly property string rawTitle: pl ? (pl.trackTitle || "").trim() : ""
            readonly property string trackArtist: pl ? (pl.trackArtist || "").trim() : ""
            readonly property string trackAlbum: pl ? (pl.trackAlbum || "").trim() : ""
            readonly property string sourceLabel: {
                if (!pl) return "No Player";
                var id = (pl.identity || "").trim();
                return id !== "" ? id : "Media";
            }
            readonly property string displayTitle: {
                if (rawTitle === "") return "No Active Track";
                return rawTitle.replace(/\s*\|\s*(YouTube Music|YouTube|Spotify|SoundCloud)$/i, "").trim();
            }
            readonly property string subtitleText: {
                if (!pl) return "";
                if (trackArtist !== "" && trackAlbum !== "" && trackAlbum !== rawTitle)
                    return trackArtist + "  ·  " + trackAlbum;
                if (trackArtist !== "") return trackArtist;
                if (trackAlbum !== "") return trackAlbum;
                var m = rawTitle.match(/\s*\|\s*(YouTube Music|YouTube|Spotify|SoundCloud)$/i);
                return m ? m[1] : "";
            }

            readonly property var activeSink: Pipewire.defaultAudioSink
            readonly property bool sinkMuted: activeSink && activeSink.audio ? activeSink.audio.muted : false
            readonly property real sinkVol: ms.safeNodeVol(activeSink)
            readonly property bool hasPlayerVol: pl !== null && pl.volumeSupported
            readonly property real safePlayerVol: (pl && hasPlayerVol && !isNaN(pl.volume)) ? Math.max(0, Math.min(1, pl.volume)) : 1.0
            readonly property real displayVol: activeSink ? sinkVol : safePlayerVol

            PwObjectTracker {
                objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
            }

            property real livePos: Math.max(0, ms.trackedPosition(pl))
            property bool seeking: false
            property real dragFrac: 0
            property real hoverSeekFrac: 0
            property string statusFlash: ""

            // 48-bar PipeWire cava spectrum state
            property var smoothBins: []
            property var peakCaps: []

            function initBins() {
                if (ms.rawBins.length !== ms.barCount) ms.resetRawBins();
                var s = [], p = [];
                for (var i = 0; i < ms.barCount; i++) {
                    s.push(0); p.push(0);
                }
                studioWin.smoothBins = s;
                studioWin.peakCaps = p;
            }

            function flash(msg) {
                studioWin.statusFlash = msg;
                flashTimer.restart();
            }

            function syncPos(resetIfUnsupported) {
                if (studioWin.seeking) return;
                var t = ms.trackedPosition(studioWin.pl);
                if (t >= 0) {
                    studioWin.livePos = studioWin.hasLength ? Math.min(studioWin.effectiveLength, t) : t;
                } else if (resetIfUnsupported || !studioWin.pl) {
                    studioWin.livePos = 0;
                }
            }

            function seekBy(deltaSec) {
                var p = studioWin.pl;
                if (!p) return;
                var target = Math.max(0, Math.min(studioWin.effectiveLength, studioWin.livePos + deltaSec));
                if (studioWin.hasLength && p.positionSupported && p.lengthSupported && p.length > 0) {
                    p.position = target;
                    studioWin.livePos = target;
                    ms.setPositionAnchor(p, target);
                } else if (studioWin.hasLength && ms.setAbsolutePosition(p, target)) {
                    studioWin.livePos = target;
                    ms.setPositionAnchor(p, target);
                } else if (p.canSeek) {
                    p.seek(deltaSec);
                    if (studioWin.hasLength) {
                        studioWin.livePos = target;
                        ms.setPositionAnchor(p, target);
                    }
                }
                flash((deltaSec > 0 ? "+" : "") + deltaSec + "S");
            }

            function seekTo(targetSec) {
                var p = studioWin.pl;
                if (!p || !studioWin.hasLength) return;
                var clamped = Math.max(0, Math.min(studioWin.effectiveLength, targetSec));
                if (p.positionSupported && p.lengthSupported && p.length > 0) p.position = clamped;
                else if (!ms.setAbsolutePosition(p, clamped) && p.canSeek) p.seek(clamped - studioWin.livePos);
                studioWin.livePos = clamped;
                ms.setPositionAnchor(p, clamped);
            }

            function adjustVolume(delta) {
                if (studioWin.activeSink && studioWin.activeSink.audio) {
                    var next = Math.max(0, Math.min(1, studioWin.sinkVol + delta));
                    ms.setNodeVol(studioWin.activeSink, next);
                    flash("VOL " + Math.round(next * 100) + "%");
                } else if (studioWin.pl && studioWin.hasPlayerVol) {
                    var pv = Math.max(0, Math.min(1, studioWin.safePlayerVol + delta));
                    studioWin.pl.volume = pv;
                    flash("VOL " + Math.round(pv * 100) + "%");
                }
            }

            function toggleMute() {
                if (studioWin.activeSink && studioWin.activeSink.audio) {
                    studioWin.activeSink.audio.muted = !studioWin.activeSink.audio.muted;
                    flash(studioWin.activeSink.audio.muted ? "MUTED" : "UNMUTED");
                }
            }

            function stepVisualizer() {
                var n = ms.barCount;
                if (studioWin.smoothBins.length !== n) studioWin.initBins();
                var raw = ms.rawBins;
                var sm = studioWin.smoothBins;
                var caps = studioWin.peakCaps;
                var active = false;

                for (var i = 0; i < n; i++) {
                    var target = raw[i] || 0;
                    var cur = sm[i] || 0;
                    var next = target > cur ? (cur + (target - cur) * 0.65) : (cur + (target - cur) * 0.18);
                    if (next < 0.002) next = 0;
                    sm[i] = next;
                    if (next > caps[i]) caps[i] = next;
                    else caps[i] = Math.max(next, caps[i] - 0.01);
                    if (next > 0 || caps[i] > 0.005) active = true;
                }
                if (vizCanvas && (active || studioWin._hadVizFrame)) {
                    studioWin._hadVizFrame = active;
                    vizCanvas.requestPaint();
                }
            }
            property bool _hadVizFrame: true

            Timer {
                interval: 16
                running: ms.open && !ms.closing
                repeat: true
                onTriggered: studioWin.stepVisualizer()
            }

            Timer {
                interval: 300
                running: ms.open && !ms.closing && studioWin.playing && studioWin.hasLength
                repeat: true
                onTriggered: {
                    if (ms.trackedPosition(studioWin.pl) >= 0) {
                        studioWin.syncPos(false);
                    } else if (!studioWin.seeking) {
                        studioWin.livePos = Math.min(studioWin.effectiveLength, studioWin.livePos + 0.3);
                    }
                }
            }

            Timer {
                id: primeTimer
                interval: 500
                onTriggered: ms.primePlayer(studioWin.pl, studioWin.hasLength)
            }

            Timer {
                id: flashTimer
                interval: 900
                repeat: false
                onTriggered: studioWin.statusFlash = ""
            }

            Connections {
                target: studioWin.pl
                function onPositionChanged() { studioWin.syncPos(false); }
                function onLengthChanged() { ms.rememberLength(studioWin.pl); }
                function onMetadataChanged() { ms.rememberLength(studioWin.pl); }
                function onTrackChanged() {
                    ms.rememberLength(studioWin.pl);
                    primeTimer.restart();
                    studioWin.syncPos(true);
                }
            }

            Connections {
                target: ms
                function onPosAnchorChanged() { studioWin.syncPos(false); }
                function onAccentColorChanged() { if (vizCanvas) vizCanvas.requestPaint(); }
                function onOpenChanged() {
                    if (ms.open) {
                        studioWin.syncPos(false);
                        ms.primePlayer(studioWin.pl, studioWin.hasLength);
                        studioStage.forceActiveFocus();
                    }
                }
            }

            onPlChanged: {
                ms.rememberLength(pl);
                ms.primePlayer(pl, hasLength);
                syncPos(true);
            }

            Component.onCompleted: {
                initBins();
                ms.rememberLength(pl);
                ms.primePlayer(pl, hasLength);
                syncPos(true);
            }

            Item {
                id: studioStage
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: ms.close()

                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Q) {
                        ms.close();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Space) {
                        if (studioWin.pl) {
                            studioWin.pl.togglePlaying();
                            studioWin.flash(studioWin.playing ? "PAUSED" : "PLAYING");
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_L) {
                        studioWin.seekBy((ev.modifiers & Qt.ShiftModifier) ? 15 : 5);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_H) {
                        studioWin.seekBy((ev.modifiers & Qt.ShiftModifier) ? -15 : -5);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_K) {
                        studioWin.adjustVolume(0.05);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Down || ev.key === Qt.Key_J) {
                        studioWin.adjustVolume(-0.05);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_M) {
                        studioWin.toggleMute();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_N) {
                        if (studioWin.pl && studioWin.pl.canGoNext) {
                            studioWin.pl.next();
                            studioWin.flash("NEXT");
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_P) {
                        if (studioWin.pl && studioWin.pl.canGoPrevious) {
                            studioWin.pl.previous();
                            studioWin.flash("PREVIOUS");
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Tab) {
                        if (ms.validPlayers.length > 1) {
                            ms.playerIndex = (ms.playerIndex + 1) % ms.validPlayers.length;
                            studioWin.flash(studioWin.sourceLabel);
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_O) {
                        ms.openPlayerApp(studioWin.pl);
                        ev.accepted = true;
                    }
                }

                // Backdrop click-to-dismiss
                Rectangle {
                    anchors.fill: parent
                    color: "#A0040406"
                    opacity: (ms.open && !ms.closing) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: ms.closing ? Motion.fast : Motion.mid; easing.type: Easing.OutCubic } }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: ms.close()
                    }
                }

                Item {
                    id: deckShell
                    anchors.centerIn: parent
                    width: Math.min(studioWin.width - 72, 700)
                    height: cardContent.implicitHeight + 36

                    opacity: (ms.open && !ms.closing) ? 1 : 0
                    scale: (ms.open && !ms.closing) ? 1.0 : 0.96

                    Behavior on opacity { NumberAnimation { duration: ms.closing ? Motion.fast : Motion.mid; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: ms.closing ? Motion.fast : Motion.mid; easing.type: Easing.OutExpo } }

                    WheelHandler {
                        target: null
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(ev) {
                            studioWin.adjustVolume(ev.angleDelta.y > 0 ? 0.05 : -0.05);
                        }
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: ms.cardRadius
                        color: ms.oledSurface
                        border.width: 1
                        border.color: ms.hairline

                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            id: cardContent
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            anchors.topMargin: 20
                            spacing: 16

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 20

                                ClippingRectangle {
                                    visible: studioWin.artUrl !== "" && coverArt.status !== Image.Error
                                    Layout.preferredWidth: 192
                                    Layout.preferredHeight: 192
                                    radius: ms.innerRadius
                                    color: ms.innerSurface

                                    Image {
                                        id: coverArt
                                        anchors.fill: parent
                                        source: studioWin.artUrl
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(384, 384)
                                        mipmap: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: coverArt.status !== Image.Ready
                                        text: "󰎈"
                                        color: ms.textMuted
                                        font.family: ms.monoFont
                                        font.pixelSize: 24
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: ms.innerRadius
                                        color: "transparent"
                                        border.width: 1
                                        border.color: ms.hairline
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ms.openPlayerApp(studioWin.pl)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 10

                                    // 1. Header: state glyph + player source / flash + close
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            text: studioWin.playing ? "♪" : "󰏤"
                                            color: studioWin.playing ? ms.accentColor : ms.textMuted
                                            font.family: ms.monoFont
                                            font.pixelSize: 12
                                        }

                                        Text {
                                            text: studioWin.statusFlash !== "" ? studioWin.statusFlash : studioWin.sourceLabel
                                            color: studioWin.statusFlash !== "" ? ms.accentColor : (srcMa.containsMouse ? ms.textPrimary : ms.textMuted)
                                            font.family: ms.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.Medium

                                            MouseArea {
                                                id: srcMa
                                                anchors.fill: parent
                                                anchors.margins: -4
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (ms.validPlayers.length > 1) {
                                                        ms.playerIndex = (ms.playerIndex + 1) % ms.validPlayers.length;
                                                        studioWin.flash(studioWin.sourceLabel);
                                                    } else {
                                                        ms.openPlayerApp(studioWin.pl);
                                                    }
                                                }
                                            }
                                        }

                                        Text {
                                            visible: ms.validPlayers.length > 1 && studioWin.statusFlash === ""
                                            text: (ms.playerIndex + 1) + "/" + ms.validPlayers.length
                                            color: ms.textMuted
                                            font.family: ms.monoFont
                                            font.pixelSize: 12
                                        }

                                        Item { Layout.fillWidth: true }

                                        Text {
                                            text: "󰅖"
                                            color: closeMa.containsMouse ? ms.textPrimary : ms.textMuted
                                            font.family: ms.monoFont
                                            font.pixelSize: 12

                                            MouseArea {
                                                id: closeMa
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ms.close()
                                            }
                                        }
                                    }

                                ColumnLayout {
                                            Layout.fillWidth: true
                                                                                spacing: 4

                                            Text {
                                                Layout.fillWidth: true
                                                text: studioWin.displayTitle
                                                color: titleMa.containsMouse ? ms.accentColor : ms.textPrimary
                                                font.family: ms.uiFont
                                                font.pixelSize: 17
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight

                                                MouseArea {
                                                    id: titleMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: ms.openPlayerApp(studioWin.pl)
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                visible: studioWin.subtitleText !== ""
                                                text: studioWin.subtitleText
                                                color: ms.textSub
                                                font.family: ms.uiFont
                                                font.pixelSize: 14
                                                elide: Text.ElideRight
                                            }
                                        }

                                    Item { Layout.fillHeight: true }

                                    // 4. Seek Timeline (shown only when track duration is known)
                                    ColumnLayout {
                                        visible: studioWin.hasLength
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Item {
                                            id: seekWrap
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 16

                                            readonly property real frac: {
                                                if (!studioWin.hasLength) return 0;
                                                if (studioWin.seeking) return studioWin.dragFrac;
                                                return Math.max(0, Math.min(1, studioWin.livePos / studioWin.effectiveLength));
                                            }

                                            Rectangle {
                                                id: seekTip
                                                readonly property bool active: studioWin.canSeek && (seekMa.containsMouse || studioWin.seeking)
                                                readonly property real tFrac: studioWin.seeking ? studioWin.dragFrac : studioWin.hoverSeekFrac
                                                visible: active
                                                y: -20
                                                x: Math.max(0, Math.min(parent.width - width, parent.width * tFrac - width / 2))
                                                width: seekTipTxt.implicitWidth + 10
                                                height: 17
                                                radius: ms.innerRadius
                                                color: ms.innerSurface
                                                border.width: 1
                                                border.color: ms.hairline
                                                z: 10

                                                Text {
                                                    id: seekTipTxt
                                                    anchors.centerIn: parent
                                                    text: studioWin.hasLength ? ms.formatDuration(seekTip.tFrac * studioWin.effectiveLength) : "0:00"
                                                    color: ms.textPrimary
                                                    font.family: ms.monoFont
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                            }

                                            Rectangle {
                                                id: seekRail
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: 3
                                                radius: 1
                                                color: "#1BFFFFFF"

                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    width: Math.max(0, Math.min(parent.width, parent.width * seekWrap.frac))
                                                    radius: 1
                                                    color: ms.accentColor
                                                }
                                            }

                                            Rectangle {
                                                visible: studioWin.canSeek
                                                width: studioWin.seeking ? 3 : 2
                                                height: (seekMa.containsMouse || studioWin.seeking) ? 12 : 8
                                                radius: 1
                                                anchors.verticalCenter: seekRail.verticalCenter
                                                x: Math.max(0, Math.min(parent.width - width, parent.width * seekWrap.frac - width / 2))
                                                color: ms.textPrimary
                                                opacity: (seekMa.containsMouse || studioWin.seeking) ? 1.0 : 0.78
                                            }

                                            MouseArea {
                                                id: seekMa
                                                anchors.fill: parent
                                                enabled: studioWin.canSeek
                                                hoverEnabled: true
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                                                function fracAt(mx) { return Math.max(0, Math.min(1, mx / Math.max(1, width))); }
                                                onPressed: function(ev) { studioWin.seeking = true; studioWin.dragFrac = fracAt(ev.x); }
                                                onPositionChanged: function(ev) {
                                                    var f = fracAt(ev.x);
                                                    studioWin.hoverSeekFrac = f;
                                                    if (pressed) studioWin.dragFrac = f;
                                                }
                                                onReleased: function(ev) {
                                                    studioWin.dragFrac = fracAt(ev.x);
                                                    studioWin.seekTo(studioWin.dragFrac * studioWin.effectiveLength);
                                                    studioWin.seeking = false;
                                                }
                                                onCanceled: studioWin.seeking = false
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: ms.formatDuration(studioWin.seeking ? (studioWin.dragFrac * studioWin.effectiveLength) : studioWin.livePos)
                                                color: studioWin.seeking ? ms.accentColor : ms.textMuted
                                                font.family: ms.monoFont
                                                font.pixelSize: 12
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: ms.formatDuration(studioWin.effectiveLength)
                                                color: ms.textMuted
                                                font.family: ms.monoFont
                                                font.pixelSize: 12
                                            }
                                        }
                                    }

                                    // 5. Transport & Master Volume Row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        // Left: Shuffle / Loop (only when supported by player)
                                        RowLayout {
                                            Layout.preferredWidth: 124
                                            spacing: 4

                                            Rectangle {
                                                readonly property bool supported: studioWin.pl !== null && studioWin.pl.shuffleSupported
                                                readonly property bool active: supported && studioWin.pl.shuffle
                                                visible: supported
                                                Layout.preferredWidth: 30; Layout.preferredHeight: 30
                                                radius: ms.innerRadius
                                                color: shufMa.containsMouse ? "#0DFFFFFF" : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰒟"
                                                    color: parent.active ? ms.accentColor : (shufMa.containsMouse ? ms.textPrimary : ms.textMuted)
                                                    font.family: ms.monoFont
                                                    font.pixelSize: 14
                                                }

                                                MouseArea {
                                                    id: shufMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (!studioWin.pl) return;
                                                        studioWin.pl.shuffle = !studioWin.pl.shuffle;
                                                        studioWin.flash(studioWin.pl.shuffle ? "SHUFFLE ON" : "SHUFFLE OFF");
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                readonly property bool supported: studioWin.pl !== null && studioWin.pl.loopSupported
                                                readonly property bool active: supported && studioWin.pl.loopState !== MprisLoopState.None
                                                visible: supported
                                                Layout.preferredWidth: 30; Layout.preferredHeight: 30
                                                radius: ms.innerRadius
                                                color: loopMa.containsMouse ? "#0DFFFFFF" : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: (studioWin.pl && studioWin.pl.loopState === MprisLoopState.Track) ? "󰑘" : "󰑖"
                                                    color: parent.active ? ms.accentColor : (loopMa.containsMouse ? ms.textPrimary : ms.textMuted)
                                                    font.family: ms.monoFont
                                                    font.pixelSize: 14
                                                }

                                                MouseArea {
                                                    id: loopMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (!studioWin.pl) return;
                                                        ms.cycleLoop(studioWin.pl);
                                                        var st = studioWin.pl.loopState;
                                                        studioWin.flash(st === MprisLoopState.Track ? "LOOP ONE" : (st === MprisLoopState.Playlist ? "LOOP ALL" : "LOOP OFF"));
                                                    }
                                                }
                                            }

                                            Item { Layout.fillWidth: true }
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Center: Prev / Play-Pause / Next
                                        RowLayout {
                                            spacing: 8

                                            Rectangle {
                                                readonly property bool canPrev: studioWin.pl !== null && studioWin.pl.canGoPrevious
                                                Layout.preferredWidth: 34; Layout.preferredHeight: 34
                                                radius: ms.innerRadius
                                                color: (canPrev && prevMa.containsMouse) ? "#0DFFFFFF" : "transparent"
                                                opacity: canPrev ? 1.0 : 0.28

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰒮"
                                                    color: prevMa.containsMouse ? ms.textPrimary : ms.textSub
                                                    font.family: ms.monoFont
                                                    font.pixelSize: 17
                                                }

                                                MouseArea {
                                                    id: prevMa
                                                    anchors.fill: parent
                                                    enabled: parent.canPrev
                                                    hoverEnabled: true
                                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                    onClicked: if (studioWin.pl) studioWin.pl.previous()
                                                }
                                            }

                                            Rectangle {
                                                readonly property bool canToggle: studioWin.pl !== null && (studioWin.pl.canTogglePlaying || studioWin.pl.canPlay || studioWin.pl.canPause)
                                                Layout.preferredWidth: 46; Layout.preferredHeight: 34
                                                radius: ms.innerRadius
                                                color: ms.accentColor
                                                opacity: canToggle ? (playMa.pressed ? 0.85 : 1.0) : 0.35

                                                Text {
                                                    anchors.centerIn: parent
                                                    anchors.horizontalCenterOffset: studioWin.playing ? 0 : 1
                                                    text: studioWin.playing ? "󰏤" : "󰐊"
                                                    color: ms.fgOnAccent
                                                    font.family: ms.monoFont
                                                    font.pixelSize: 17
                                                }

                                                MouseArea {
                                                    id: playMa
                                                    anchors.fill: parent
                                                    enabled: parent.canToggle
                                                    hoverEnabled: true
                                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                    onClicked: if (studioWin.pl) studioWin.pl.togglePlaying()
                                                }
                                            }

                                            Rectangle {
                                                readonly property bool canNext: studioWin.pl !== null && studioWin.pl.canGoNext
                                                Layout.preferredWidth: 34; Layout.preferredHeight: 34
                                                radius: ms.innerRadius
                                                color: (canNext && nextMa.containsMouse) ? "#0DFFFFFF" : "transparent"
                                                opacity: canNext ? 1.0 : 0.28

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰒭"
                                                    color: nextMa.containsMouse ? ms.textPrimary : ms.textSub
                                                    font.family: ms.monoFont
                                                    font.pixelSize: 17
                                                }

                                                MouseArea {
                                                    id: nextMa
                                                    anchors.fill: parent
                                                    enabled: parent.canNext
                                                    hoverEnabled: true
                                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                    onClicked: if (studioWin.pl) studioWin.pl.next()
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Right: Volume PrecisionFader
                                        RowLayout {
                                            Layout.preferredWidth: 124
                                            spacing: 8

                                            Text {
                                                text: studioWin.sinkMuted || studioWin.displayVol <= 0.005 ? "󰝟" : (studioWin.displayVol < 0.45 ? "󰖀" : "󰕾")
                                                color: studioWin.sinkMuted ? ms.accentColor : (volIconMa.containsMouse ? ms.textPrimary : ms.textMuted)
                                                font.family: ms.monoFont
                                                font.pixelSize: 14

                                                MouseArea {
                                                    id: volIconMa
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: studioWin.toggleMute()
                                                }
                                            }

                                            PrecisionFader {
                                                Layout.fillWidth: true
                                                value: studioWin.displayVol
                                                muted: studioWin.sinkMuted
                                                accentColor: ms.accentColor
                                                railHeight: 3
                                                notchHeight: 11
                                                onMoved: function(v) {
                                                    if (studioWin.activeSink) ms.setNodeVol(studioWin.activeSink, v);
                                                    else if (studioWin.pl && studioWin.hasPlayerVol) studioWin.pl.volume = v;
                                                }
                                            }

                                            Text {
                                                Layout.preferredWidth: 30
                                                horizontalAlignment: Text.AlignRight
                                                text: studioWin.sinkMuted ? "0%" : (Math.round(studioWin.displayVol * 100) + "%")
                                                color: studioWin.sinkMuted ? ms.accentColor : ms.textMuted
                                                font.family: ms.monoFont
                                                font.pixelSize: 12
                                            }
                                        }
                                    }
                                }
                            }

                            // 3. Single-Mode PipeWire Spectrum Bars (zero fake waves, zero glow blobs)
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 56

                                Canvas {
                                    id: vizCanvas
                                    anchors.fill: parent
                                    antialiasing: true

                                    onPaint: {
                                        var ctx = getContext("2d");
                                        var w = width;
                                        var h = height;
                                        ctx.clearRect(0, 0, w, h);

                                        var bins = studioWin.smoothBins;
                                        var caps = studioWin.peakCaps;
                                        var n = bins.length;
                                        if (n === 0 || w <= 0 || h <= 0) return;

                                        var baseY = h - 2;
                                        var maxH = h - 8;
                                        var gap = 3;
                                        var barW = Math.max(2, (w - (n - 1) * gap) / n);

                                        // Baseline hairline
                                        ctx.fillStyle = "rgba(255,255,255,0.10)";
                                        ctx.fillRect(0, baseY, w, 1);

                                        var c1 = ms.accentColor;
                                        var c2 = ms.accentAlt;
                                        var r1 = Math.round(c1.r * 255), g1 = Math.round(c1.g * 255), b1 = Math.round(c1.b * 255);
                                        var r2 = Math.round(c2.r * 255), g2 = Math.round(c2.g * 255), b2 = Math.round(c2.b * 255);

                                        var grad = ctx.createLinearGradient(0, baseY - maxH, 0, baseY);
                                        grad.addColorStop(0.0, "rgba(255,255,255,0.92)");
                                        grad.addColorStop(0.24, "rgba(" + r1 + "," + g1 + "," + b1 + ",0.96)");
                                        grad.addColorStop(1.0, "rgba(" + r2 + "," + g2 + "," + b2 + ",0.32)");

                                        for (var i = 0; i < n; i++) {
                                            var val = Math.max(0, Math.min(1.0, bins[i] || 0));
                                            var bx = i * (barW + gap);
                                            var bh = val * maxH;
                                            if (bh >= 1.5) {
                                                ctx.fillStyle = grad;
                                                ctx.fillRect(bx, baseY - bh, barW, bh);
                                            }
                                            var capH = Math.max(val, caps[i] || 0) * maxH;
                                            if (capH > 5) {
                                                ctx.fillStyle = "rgba(255,255,255,0.72)";
                                                ctx.fillRect(bx, baseY - capH - 3, barW, 1.5);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Outer 1px hairline border
                        Rectangle {
                            anchors.fill: parent
                            radius: ms.cardRadius
                            color: "transparent"
                            border.width: 1
                            border.color: ms.hairline
                            z: 10
                        }
                    }
                }
            }
        }
    }
}
