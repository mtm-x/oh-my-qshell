import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Item {
    id: ap

    property string themeId: "sumi-ink"
    property bool isSideRail: false
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property color panelBg: "#EB09090C"
    property color cardBg: "#FF111116"
    property color cardIdleBg: "#CC0B0B0F"
    property color borderColor: "#1BFFFFFF"
    property int panelRadius: 12
    property int topMargin: 44

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10
    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)
    readonly property color tonalHover: Qt.lighter(tonalBg, 1.18)
    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color dangerColor: "#e56b64"
    readonly property color dangerSoft: "#24E56B64"

    property bool open: false
    property string activeTab: "output" // "output" | "apps" | "input"

    function toggle() {
        ap.open = !ap.open;
    }

    function close() {
        ap.open = false;
    }

    function cleanLabel(node) {
        if (!node) return "No Device";
        var props = node.properties || {};
        var s = node.description || props["node.description"] || node.nickname || props["node.nick"] || node.name || "Audio Device";
        var prefixes = [
            "Radeon High Definition Audio Controller ",
            "Ryzen HD Audio Controller ",
            "Built-in Audio ",
            "HD-Audio Generic "
        ];
        for (var i = 0; i < prefixes.length; i++) {
            if (s.indexOf(prefixes[i]) === 0)
                s = s.slice(prefixes[i].length);
        }
        s = s.replace(/ \(Stereo\)$/, "");
        s = s.replace(/ Output$/, "");
        s = s.replace(/ Analog Stereo$/, "");
        s = s.replace(/ Mono$/, "");
        // Compact noisy HDMI / DisplayPort labels
        var hdmiMatch = s.match(/^HDMI \/ DisplayPort (\d+)(?: Output)?(?:\s*\[(.+)\])?$/);
        if (hdmiMatch) {
            s = "HDMI " + hdmiMatch[1] + (hdmiMatch[2] ? (" · " + hdmiMatch[2]) : "");
        }
        if (s === "Speaker") s = "Laptop Speaker";
        if (s === "Digital Microphone") s = "Digital Mic";
        if (s === "Stereo Microphone") s = "Stereo Mic";
        return s.trim() !== "" ? s.trim() : (node.name || "Audio Device");
    }

    function deviceKind(node) {
        if (!node) return "";
        var props = node.properties || {};
        var bus = String(props["device.bus"] || "").toLowerCase();
        var name = String(node.name || "").toLowerCase();
        var desc = String(node.description || "").toLowerCase();
        if (bus === "bluetooth" || name.indexOf("bluez") !== -1) return "Bluetooth";
        if (bus === "usb" || name.indexOf("usb") !== -1) return "USB";
        if (name.indexOf("hdmi") !== -1 || desc.indexOf("hdmi") !== -1 || desc.indexOf("displayport") !== -1) return "Display";
        if (bus === "pci" || name.indexOf("pci-") !== -1) return "Built-in";
        return "Audio";
    }

    function sinkIcon(node, muted, pct) {
        if (muted || pct === 0) return "󰝟";
        if (!node) return "󰕾";
        var kind = deviceKind(node);
        var desc = String(node.description || "").toLowerCase();
        var icon = String((node.properties && node.properties["device.icon-name"]) || "").toLowerCase();
        if (kind === "Bluetooth") return "󰂯";
        if (desc.indexOf("headphone") !== -1 || desc.indexOf("headset") !== -1 || icon.indexOf("headphone") !== -1 || icon.indexOf("headset") !== -1)
            return "󰋋";
        if (kind === "Display") return "󰍹";
        if (pct < 35) return "󰕿";
        if (pct < 70) return "󰖀";
        return "󰕾";
    }

    function appTitle(node) {
        if (!node) return "Application";
        var props = node.properties || {};
        return props["application.name"] || node.description || node.nickname || node.name || "Application";
    }

    function appSubtitle(node) {
        if (!node) return "";
        var props = node.properties || {};
        var media = props["media.name"] || "";
        var title = appTitle(node);
        if (media === "" || media === title) return "";
        return media;
    }

    function resolveAppIcon(node) {
        if (!node) return "";
        var props = node.properties || {};
        var candidates = [
            props["application.icon-name"],
            props["application.process.binary"],
            props["application.name"],
            node.name
        ];
        for (var i = 0; i < candidates.length; i++) {
            var c = candidates[i];
            if (!c || c === "") continue;
            var direct = Quickshell.iconPath(c, true);
            if (direct && direct !== "") return direct;
            var entry = DesktopEntries.heuristicLookup(c);
            if (entry && entry.icon) {
                var looked = Quickshell.iconPath(entry.icon, true);
                if (looked && looked !== "") return looked;
            }
        }
        return "";
    }

    function safeVol(node) {
        if (!node || !node.audio) return 0;
        var v = node.audio.volume;
        if (isNaN(v) || v < 0) return 0;
        return Math.min(1.0, v);
    }

    function safePct(node) {
        return Math.round(safeVol(node) * 100);
    }

    function padPct(pct) {
        return pct < 10 ? ("0" + pct) : String(pct);
    }

    function setNodeVol(node, frac) {
        if (!node || !node.audio) return;
        var v = Math.max(0.0, Math.min(1.0, frac));
        if (v > 0 && node.audio.muted)
            node.audio.muted = false;
        node.audio.volume = v;
    }

    function toggleNodeMute(node) {
        if (!node || !node.audio) return;
        node.audio.muted = !node.audio.muted;
    }

    function selectSink(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSink = node;
    }

    function selectSource(node) {
        if (!node) return;
        Pipewire.preferredDefaultAudioSource = node;
    }

    function resetSinkAuto() {
        Pipewire.preferredDefaultAudioSink = null;
    }

    function resetSourceAuto() {
        Pipewire.preferredDefaultAudioSource = null;
    }

    // Zero RAM & zero PipeWire tracking when closed
    LazyLoader {
        active: ap.open

        PanelWindow {
            id: audioWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-audio"
            WlrLayershell.keyboardFocus: audioWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: audioWin._focusReleased = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            readonly property var allNodes: Pipewire.nodes.values

            readonly property var sinks: {
                var list = [];
                for (var i = 0; i < allNodes.length; i++) {
                    var n = allNodes[i];
                    if (!n || !n.audio) continue;
                    if (n.type === PwNodeType.AudioSink)
                        list.push(n);
                }
                var activeId = Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.id : -1;
                function rank(n) {
                    if (n.id === activeId) return 0;
                    var k = ap.deviceKind(n);
                    if (k === "USB" || k === "Bluetooth") return 1;
                    if (k === "Built-in") return 2;
                    if (k === "Display") return 3;
                    return 4;
                }
                list.sort(function(a, b) {
                    var ra = rank(a), rb = rank(b);
                    if (ra !== rb) return ra - rb;
                    return ap.cleanLabel(a).localeCompare(ap.cleanLabel(b));
                });
                return list;
            }

            readonly property var sources: {
                var list = [];
                for (var i = 0; i < allNodes.length; i++) {
                    var n = allNodes[i];
                    if (!n || !n.audio) continue;
                    if (n.type === PwNodeType.AudioSource) {
                        if (n.name && n.name.endsWith(".monitor")) continue;
                        list.push(n);
                    }
                }
                var activeId = Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.id : -1;
                function rank(n) {
                    if (n.id === activeId) return 0;
                    var k = ap.deviceKind(n);
                    if (k === "USB" || k === "Bluetooth") return 1;
                    if (k === "Built-in") return 2;
                    return 3;
                }
                list.sort(function(a, b) {
                    var ra = rank(a), rb = rank(b);
                    if (ra !== rb) return ra - rb;
                    return ap.cleanLabel(a).localeCompare(ap.cleanLabel(b));
                });
                return list;
            }

            readonly property var appStreams: {
                var list = [];
                for (var i = 0; i < allNodes.length; i++) {
                    var n = allNodes[i];
                    if (!n || !n.audio) continue;
                    if (n.type === PwNodeType.AudioOutStream)
                        list.push(n);
                }
                return list;
            }

            // Metadata/volume/mute only — NEVER creates peak-detect capture streams
            PwObjectTracker {
                objects: {
                    var list = [];
                    if (Pipewire.defaultAudioSink) list.push(Pipewire.defaultAudioSink);
                    if (Pipewire.defaultAudioSource) list.push(Pipewire.defaultAudioSource);
                    for (var i = 0; i < audioWin.sinks.length; i++) list.push(audioWin.sinks[i]);
                    for (var j = 0; j < audioWin.sources.length; j++) list.push(audioWin.sources[j]);
                    for (var k = 0; k < audioWin.appStreams.length; k++) list.push(audioWin.appStreams[k]);
                    return list;
                }
            }

            readonly property var activeSink: Pipewire.defaultAudioSink
            readonly property var activeSource: Pipewire.defaultAudioSource
            readonly property bool sinkMuted: activeSink && activeSink.audio ? activeSink.audio.muted : false
            readonly property bool srcMuted: activeSource && activeSource.audio ? activeSource.audio.muted : false

            Item {
                id: audioRoot
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: ap.close()
                Keys.onDigit1Pressed: ap.activeTab = "output"
                Keys.onDigit2Pressed: ap.activeTab = "apps"
                Keys.onDigit3Pressed: ap.activeTab = "input"

                MouseArea {
                    anchors.fill: parent
                    onClicked: ap.close()
                }

                // Theme-pigmented OLED audio panel (matches BarHoverCard & WifiPanel)
                ClippingRectangle {
                    id: panel
                    property bool entered: false

                    anchors.top: ap.isSideRail ? undefined : parent.top
                    anchors.right: ap.isSideRail ? undefined : parent.right
                    anchors.bottom: ap.isSideRail ? parent.bottom : undefined
                    anchors.left: ap.isSideRail ? parent.left : undefined
                    anchors.topMargin: ap.isSideRail ? 0 : ap.topMargin
                    anchors.rightMargin: ap.isSideRail ? 0 : 16
                    anchors.leftMargin: ap.isSideRail ? 66 : 0
                    anchors.bottomMargin: ap.isSideRail ? 28 : 0

                    width: 340
                    height: Math.min(parent.height - ap.topMargin - 24, Math.ceil(contentCol.implicitHeight) + 32)
                    radius: ap.cardRadius
                    color: ap.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    opacity: entered ? 1.0 : 0.0
                    scale: entered ? 1.0 : 0.96
                    transformOrigin: ap.isSideRail ? Item.BottomLeft : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: 165; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 210; easing.type: Easing.OutExpo } }

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: ap.cardRadius
                        anchors.rightMargin: ap.cardRadius
                        height: 1
                        color: "#18FFFFFF"
                        z: 20
                    }

                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        id: contentCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 16
                        spacing: 14

                        // ── 1. HEADER + TACTILE CAPSULE MASTER SLIDER ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                // Concentric mute icon squircle
                                Rectangle {
                                    Layout.preferredWidth: 38
                                    Layout.preferredHeight: 38
                                    radius: ap.isSumi ? 4 : 13
                                    color: audioWin.sinkMuted
                                        ? (muteBtnMa.containsMouse ? "#38E56B64" : ap.dangerSoft)
                                        : (muteBtnMa.containsMouse ? Qt.rgba(ap.accentColor.r, ap.accentColor.g, ap.accentColor.b, 0.24) : ap.accentSoft)
                                    scale: muteBtnMa.pressed ? 0.93 : 1.0
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: ap.sinkIcon(audioWin.activeSink, audioWin.sinkMuted, ap.safePct(audioWin.activeSink))
                                        color: audioWin.sinkMuted ? ap.dangerColor : ap.accentColor
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 16
                                    }

                                    MouseArea {
                                        id: muteBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ap.toggleNodeMute(audioWin.activeSink)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: ap.cleanLabel(audioWin.activeSink)
                                        color: ap.fgPrimary
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: ap.deviceKind(audioWin.activeSink) + " · " + (Pipewire.preferredDefaultAudioSink ? "Pinned" : "Auto")
                                        color: audioWin.sinkMuted ? ap.dangerColor : ap.fgMuted
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    text: audioWin.sinkMuted ? "Muted" : (ap.safePct(audioWin.activeSink) + "%")
                                    color: audioWin.sinkMuted ? ap.dangerColor : ap.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                    font.features: ({ "tnum": 1 })
                                }
                            }

                            // Thick Tactile Capsule Master Slider (0–100%, matches BarHoverCard)
                            ClippingRectangle {
                                id: masterTrack
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: ap.isSumi ? 4 : 18
                                color: ap.tonalBg

                                readonly property real frac: Math.max(0.0, Math.min(1.0, ap.safeVol(audioWin.activeSink)))

                                Rectangle {
                                    id: masterFill
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: masterTrack.frac <= 0.005 ? 0 : Math.max(parent.height, Math.round(masterTrack.width * masterTrack.frac))
                                    radius: masterTrack.radius
                                    color: audioWin.sinkMuted ? "#4AFFFFFF" : ap.accentColor
                                    opacity: audioWin.sinkMuted ? 0.35 : 1.0

                                    Behavior on width { NumberAnimation { duration: masterDrag.pressed ? 35 : 170; easing.type: Easing.OutExpo } }
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }

                                    Rectangle {
                                        visible: masterFill.width >= 34
                                        anchors.right: parent.right
                                        anchors.rightMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 3
                                        height: masterDrag.pressed ? 16 : 12
                                        radius: 2
                                        color: ap.fgOnAccent
                                        opacity: audioWin.sinkMuted ? 0.5 : 0.72
                                        Behavior on height { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    }
                                }

                                MouseArea {
                                    id: masterDrag
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    function applyX(mx) {
                                        if (masterTrack.width <= 0) return;
                                        ap.setNodeVol(audioWin.activeSink, Math.max(0.0, Math.min(1.0, mx / masterTrack.width)));
                                    }
                                    onPressed: function(ev) { applyX(ev.x); }
                                    onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                    onWheel: function(w) {
                                        ap.setNodeVol(audioWin.activeSink, ap.safeVol(audioWin.activeSink) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                    }
                                }
                            }
                        }

                        // ── 2. MINIMAL UNDERLINE TAB RAIL ──
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 28

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: "#12FFFFFF"
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 18

                                Repeater {
                                    model: [
                                        { id: "output", label: "Output", count: 0 },
                                        { id: "apps", label: "Apps", count: audioWin.appStreams.length },
                                        { id: "input", label: "Input", count: 0 }
                                    ]
                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool selected: ap.activeTab === modelData.id
                                        implicitWidth: tabLabelRow.implicitWidth
                                        Layout.fillHeight: true

                                        Row {
                                            id: tabLabelRow
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.verticalCenterOffset: -2
                                            spacing: 5

                                            Text {
                                                text: modelData.label
                                                color: selected ? ap.fgPrimary : (tabMa.containsMouse ? Qt.rgba(ap.fgPrimary.r, ap.fgPrimary.g, ap.fgPrimary.b, 0.78) : ap.fgMuted)
                                                font.family: "Inter"
                                                font.pixelSize: 12
                                                font.weight: selected ? Font.DemiBold : Font.Normal
                                            }

                                            Text {
                                                visible: modelData.count > 0
                                                text: String(modelData.count)
                                                color: selected ? ap.accentColor : ap.fgMuted
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: 2
                                            radius: 1
                                            color: ap.accentColor
                                            visible: selected
                                        }

                                        MouseArea {
                                            id: tabMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ap.activeTab = modelData.id
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    visible: (ap.activeTab === "output" && Pipewire.preferredDefaultAudioSink !== null)
                                          || (ap.activeTab === "input" && Pipewire.preferredDefaultAudioSource !== null)
                                    text: "Auto"
                                    color: autoResetMa.containsMouse ? ap.fgPrimary : ap.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11

                                    MouseArea {
                                        id: autoResetMa
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (ap.activeTab === "output")
                                                ap.resetSinkAuto();
                                            else
                                                ap.resetSourceAuto();
                                        }
                                    }
                                }
                            }
                        }

                        // ── 3A. OUTPUT LIST (PIGMENTED TONAL TRAY) ──
                        Rectangle {
                            visible: ap.activeTab === "output" && audioWin.sinks.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(240, sinkCol.implicitHeight + 8)
                            radius: ap.trayRadius
                            color: ap.tonalBg

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 4
                                contentHeight: sinkCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: sinkCol
                                    width: parent.width
                                    spacing: 2

                                    Repeater {
                                        model: audioWin.sinks
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool isActive: audioWin.activeSink && audioWin.activeSink.id === modelData.id
                                            readonly property bool rowMuted: modelData.audio ? modelData.audio.muted : false

                                            Layout.fillWidth: true
                                            implicitHeight: 38
                                            radius: ap.innerRadius
                                            color: isActive ? ap.accentSoft : (sinkRowMa.containsMouse ? ap.tonalHover : "transparent")
                                            Behavior on color { ColorAnimation { duration: 110 } }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                spacing: 10

                                                Text {
                                                    Layout.preferredWidth: 18
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: ap.sinkIcon(modelData, rowMuted, ap.safePct(modelData))
                                                    color: isActive ? ap.accentColor : ap.fgMuted
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 14
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: ap.cleanLabel(modelData)
                                                    color: isActive ? ap.fgPrimary : (sinkRowMa.containsMouse ? ap.fgPrimary : Qt.rgba(ap.fgPrimary.r, ap.fgPrimary.g, ap.fgPrimary.b, 0.72))
                                                    font.family: "Inter"
                                                    font.pixelSize: 12
                                                    font.weight: isActive ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    text: rowMuted ? "Muted" : (ap.safePct(modelData) + "%")
                                                    color: rowMuted ? ap.dangerColor : (isActive ? ap.accentColor : ap.fgMuted)
                                                    font.family: "Inter"
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    font.features: ({ "tnum": 1 })
                                                }
                                            }

                                            MouseArea {
                                                id: sinkRowMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ap.selectSink(modelData)
                                                onWheel: function(w) {
                                                    var step = (w.angleDelta.y > 0) ? 0.05 : -0.05;
                                                    ap.setNodeVol(modelData, ap.safeVol(modelData) + step);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── 3B. APPS LIST (TACTILE CAPSULE STREAM SLIDERS) ──
                        Item {
                            visible: ap.activeTab === "apps"
                            Layout.fillWidth: true
                            Layout.preferredHeight: audioWin.appStreams.length === 0 ? 72 : Math.min(256, appsCol.implicitHeight)

                            Text {
                                anchors.centerIn: parent
                                visible: audioWin.appStreams.length === 0
                                text: "󰎈"
                                color: "#26FFFFFF"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 26
                            }

                            Flickable {
                                anchors.fill: parent
                                visible: audioWin.appStreams.length > 0
                                contentHeight: appsCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                ColumnLayout {
                                    id: appsCol
                                    width: parent.width
                                    spacing: 10

                                    Repeater {
                                        model: audioWin.appStreams
                                        delegate: Rectangle {
                                            id: appCard
                                            required property var modelData
                                            required property int index
                                            readonly property bool isMuted: modelData.audio ? modelData.audio.muted : false
                                            readonly property string iconUrl: ap.resolveAppIcon(modelData)
                                            readonly property string sub: ap.appSubtitle(modelData)

                                            Layout.fillWidth: true
                                            implicitHeight: appInner.implicitHeight + 18
                                            radius: ap.trayRadius
                                            color: ap.tonalBg

                                            ColumnLayout {
                                                id: appInner
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 10
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 9

                                                    IconImage {
                                                        visible: appCard.iconUrl !== ""
                                                        source: appCard.iconUrl
                                                        implicitSize: 18
                                                        mipmap: true
                                                    }

                                                    Text {
                                                        visible: appCard.iconUrl === ""
                                                        text: "󰎈"
                                                        color: ap.fgMuted
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 14
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 1

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: ap.appTitle(appCard.modelData)
                                                            color: appCard.isMuted ? ap.fgMuted : ap.fgPrimary
                                                            font.family: "Inter"
                                                            font.pixelSize: 12
                                                            font.weight: Font.DemiBold
                                                            elide: Text.ElideRight
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            visible: appCard.sub !== ""
                                                            text: appCard.sub
                                                            color: ap.fgMuted
                                                            font.family: "Inter"
                                                            font.pixelSize: 10
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    Text {
                                                        text: appCard.isMuted ? "󰝟" : (ap.safePct(appCard.modelData) + "%")
                                                        color: appCard.isMuted ? ap.dangerColor : (appMuteMa.containsMouse ? ap.fgPrimary : ap.fgMuted)
                                                        font.family: appCard.isMuted ? "JetBrainsMono Nerd Font" : "Inter"
                                                        font.pixelSize: appCard.isMuted ? 13 : 11
                                                        font.weight: Font.Medium
                                                        font.features: ({ "tnum": 1 })

                                                        MouseArea {
                                                            id: appMuteMa
                                                            anchors.fill: parent
                                                            anchors.margins: -6
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: ap.toggleNodeMute(appCard.modelData)
                                                        }
                                                    }
                                                }

                                                ClippingRectangle {
                                                    id: appTrack
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 16
                                                    radius: ap.isSumi ? 3 : 8
                                                    color: ap.surfaceBase

                                                    readonly property real frac: Math.max(0.0, Math.min(1.0, ap.safeVol(appCard.modelData)))

                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.top: parent.top
                                                        anchors.bottom: parent.bottom
                                                        width: appTrack.frac <= 0.005 ? 0 : Math.max(parent.height, Math.round(appTrack.width * appTrack.frac))
                                                        radius: appTrack.radius
                                                        color: appCard.isMuted ? "#4AFFFFFF" : ap.accentColor
                                                        opacity: appCard.isMuted ? 0.35 : 0.92
                                                        Behavior on width { NumberAnimation { duration: appDrag.pressed ? 35 : 150; easing.type: Easing.OutExpo } }
                                                    }

                                                    MouseArea {
                                                        id: appDrag
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        function applyX(mx) {
                                                            if (appTrack.width <= 0) return;
                                                            ap.setNodeVol(appCard.modelData, Math.max(0.0, Math.min(1.0, mx / appTrack.width)));
                                                        }
                                                        onPressed: function(ev) { applyX(ev.x); }
                                                        onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                                        onWheel: function(w) {
                                                            ap.setNodeVol(appCard.modelData, ap.safeVol(appCard.modelData) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── 3C. INPUT (MIC CAPSULE GAIN + TONAL DEVICE TRAY) ──
                        ColumnLayout {
                            visible: ap.activeTab === "input"
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                visible: audioWin.activeSource !== null
                                Layout.fillWidth: true
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 30
                                        Layout.preferredHeight: 30
                                        radius: ap.innerRadius
                                        color: audioWin.srcMuted ? ap.dangerSoft : ap.accentSoft

                                        Text {
                                            anchors.centerIn: parent
                                            text: audioWin.srcMuted ? "󰍭" : "󰍬"
                                            color: audioWin.srcMuted ? ap.dangerColor : ap.accentColor
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                        }

                                        MouseArea {
                                            id: micMuteMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: ap.toggleNodeMute(audioWin.activeSource)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: ap.cleanLabel(audioWin.activeSource)
                                        color: ap.fgPrimary
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: audioWin.srcMuted ? "Off" : (ap.safePct(audioWin.activeSource) + "%")
                                        color: audioWin.srcMuted ? ap.dangerColor : ap.fgMuted
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        font.features: ({ "tnum": 1 })
                                    }
                                }

                                ClippingRectangle {
                                    id: micTrack
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: ap.isSumi ? 4 : 14
                                    color: ap.tonalBg

                                    readonly property real frac: Math.max(0.0, Math.min(1.0, ap.safeVol(audioWin.activeSource)))

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: micTrack.frac <= 0.005 ? 0 : Math.max(parent.height, Math.round(micTrack.width * micTrack.frac))
                                        radius: micTrack.radius
                                        color: audioWin.srcMuted ? "#4AFFFFFF" : ap.accentColor
                                        opacity: audioWin.srcMuted ? 0.35 : 1.0
                                        Behavior on width { NumberAnimation { duration: micDrag.pressed ? 35 : 160; easing.type: Easing.OutExpo } }
                                    }

                                    MouseArea {
                                        id: micDrag
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        function applyX(mx) {
                                            if (micTrack.width <= 0) return;
                                            ap.setNodeVol(audioWin.activeSource, Math.max(0.0, Math.min(1.0, mx / micTrack.width)));
                                        }
                                        onPressed: function(ev) { applyX(ev.x); }
                                        onPositionChanged: function(ev) { if (pressed) applyX(ev.x); }
                                        onWheel: function(w) {
                                            ap.setNodeVol(audioWin.activeSource, ap.safeVol(audioWin.activeSource) + (w.angleDelta.y > 0 ? 0.05 : -0.05));
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: audioWin.sources.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(180, srcCol.implicitHeight + 8)
                                radius: ap.trayRadius
                                color: ap.tonalBg

                                Flickable {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    contentHeight: srcCol.implicitHeight
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    ColumnLayout {
                                        id: srcCol
                                        width: parent.width
                                        spacing: 2

                                        Repeater {
                                            model: audioWin.sources
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool isActive: audioWin.activeSource && audioWin.activeSource.id === modelData.id
                                                readonly property bool rowMuted: modelData.audio ? modelData.audio.muted : false

                                                Layout.fillWidth: true
                                                implicitHeight: 36
                                                radius: ap.innerRadius
                                                color: isActive ? ap.accentSoft : (srcRowMa.containsMouse ? ap.tonalHover : "transparent")
                                                Behavior on color { ColorAnimation { duration: 110 } }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 10
                                                    spacing: 10

                                                    Text {
                                                        Layout.preferredWidth: 18
                                                        horizontalAlignment: Text.AlignHCenter
                                                        text: rowMuted ? "󰍭" : "󰍬"
                                                        color: isActive ? ap.accentColor : ap.fgMuted
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 13
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: ap.cleanLabel(modelData)
                                                        color: isActive ? ap.fgPrimary : (srcRowMa.containsMouse ? ap.fgPrimary : Qt.rgba(ap.fgPrimary.r, ap.fgPrimary.g, ap.fgPrimary.b, 0.72))
                                                        font.family: "Inter"
                                                        font.pixelSize: 12
                                                        font.weight: isActive ? Font.DemiBold : Font.Normal
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        text: rowMuted ? "Off" : (ap.safePct(modelData) + "%")
                                                        color: rowMuted ? ap.dangerColor : (isActive ? ap.accentColor : ap.fgMuted)
                                                        font.family: "Inter"
                                                        font.pixelSize: 11
                                                        font.weight: Font.Medium
                                                        font.features: ({ "tnum": 1 })
                                                    }
                                                }

                                                MouseArea {
                                                    id: srcRowMa
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: ap.selectSource(modelData)
                                                    onWheel: function(w) {
                                                        var step = (w.angleDelta.y > 0) ? 0.05 : -0.05;
                                                        ap.setNodeVol(modelData, ap.safeVol(modelData) + step);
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
    }
}
