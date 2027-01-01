import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Item {
    id: ap

    property string themeId: "sumi-ink"
    property var tokens: null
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
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int trayRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color surfaceBase: tokens ? tokens.surfaceGlass : "#F0050507"
    readonly property color rowBg: tokens ? tokens.rowHover : "#0AFFFFFF"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

    property bool open: false
    property string activeTab: "output" // "output" | "apps" | "input"
    property var appIconCache: ({})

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
        var cacheKey = String(props["application.icon-name"] || props["application.process.binary"] || props["application.name"] || node.name || "");
        if (cacheKey !== "" && ap.appIconCache[cacheKey] !== undefined)
            return ap.appIconCache[cacheKey];
        var candidates = [
            props["application.icon-name"],
            props["application.process.binary"],
            props["application.name"],
            node.name
        ];
        var resolved = "";
        for (var i = 0; i < candidates.length; i++) {
            var c = candidates[i];
            if (!c || c === "") continue;
            var direct = Quickshell.iconPath(c, true);
            if (direct && direct !== "") { resolved = direct; break; }
            var entry = DesktopEntries.heuristicLookup(c);
            if (entry && entry.icon) {
                var looked = Quickshell.iconPath(entry.icon, true);
                if (looked && looked !== "") { resolved = looked; break; }
            }
        }
        if (cacheKey !== "") ap.appIconCache[cacheKey] = resolved;
        return resolved;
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

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-audio"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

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
                Keys.onLeftPressed: ap.setNodeVol(audioWin.activeSink, ap.safeVol(audioWin.activeSink) - 0.05)
                Keys.onRightPressed: ap.setNodeVol(audioWin.activeSink, ap.safeVol(audioWin.activeSink) + 0.05)
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_M) { ap.toggleNodeMute(audioWin.activeSink); ev.accepted = true; }
                    else if (ev.key === Qt.Key_Q) { ap.close(); ev.accepted = true; }
                }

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

                    width: 326
                    height: Math.min(parent.height - ap.topMargin - 24, Math.ceil(contentCol.implicitHeight) + 32)
                    radius: ap.cardRadius
                    color: ap.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    opacity: entered ? 1.0 : 0.0
                    scale: entered ? 1.0 : 0.96
                    transformOrigin: ap.isSideRail ? Item.BottomLeft : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }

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

                        // ── 1. HEADER + PRECISION MASTER FADER ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                // Bare mute glyph trigger (no squircle)
                                Item {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26

                                    Text {
                                        anchors.centerIn: parent
                                        text: ap.sinkIcon(audioWin.activeSink, audioWin.sinkMuted, ap.safePct(audioWin.activeSink))
                                        color: audioWin.sinkMuted ? ap.dangerColor : (muteBtnMa.containsMouse ? ap.fgPrimary : ap.accentColor)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 17
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                    }

                                    MouseArea {
                                        id: muteBtnMa
                                        anchors.fill: parent
                                        anchors.margins: -4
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
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: audioWin.sinkMuted ? 12 : 14
                                    font.bold: true
                                }
                            }

                            PrecisionFader {
                                Layout.fillWidth: true
                                value: ap.safeVol(audioWin.activeSink)
                                muted: audioWin.sinkMuted
                                accentColor: ap.accentColor
                                railHeight: 4
                                notchHeight: 14
                                onMoved: function(v) { ap.setNodeVol(audioWin.activeSink, v); }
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

                        // ── 3A. OUTPUT LIST (FLAT BORDERLESS ROWS) ──
                        Flickable {
                            id: sinkFlick
                            visible: ap.activeTab === "output" && audioWin.sinks.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(240, sinkCol.implicitHeight)
                            contentHeight: sinkCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            SlimScrollBar { target: sinkFlick }

                            ColumnLayout {
                                id: sinkCol
                                width: sinkFlick.width - (sinkFlick.contentHeight > sinkFlick.height + 1 ? 10 : 0)
                                spacing: 2

                                Repeater {
                                    model: audioWin.sinks
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isActive: audioWin.activeSink && audioWin.activeSink.id === modelData.id
                                        readonly property bool rowMuted: modelData.audio ? modelData.audio.muted : false

                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        radius: ap.innerRadius
                                        color: isActive ? "#10FFFFFF" : (sinkRowMa.containsMouse ? "#08FFFFFF" : "transparent")
                                        Behavior on color { ColorAnimation { duration: 100 } }

                                        Rectangle {
                                            visible: isActive
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.topMargin: 7
                                            anchors.bottomMargin: 7
                                            width: 2
                                            radius: 1
                                            color: ap.accentColor
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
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
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 11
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

                        // ── 3B. APPS LIST (PRECISION STREAM FADERS) ──
                        Item {
                            visible: ap.activeTab === "apps"
                            Layout.fillWidth: true
                            Layout.preferredHeight: audioWin.appStreams.length === 0 ? 72 : Math.min(256, appsCol.implicitHeight)

                            Column {
                                anchors.centerIn: parent
                                visible: audioWin.appStreams.length === 0
                                spacing: 6

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "󰎈"
                                    color: "#26FFFFFF"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 22
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "No active audio streams"
                                    color: ap.fgMuted
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                }
                            }

                            Flickable {
                                id: appsFlick
                                anchors.fill: parent
                                visible: audioWin.appStreams.length > 0
                                contentHeight: appsCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                SlimScrollBar { target: appsFlick }

                                ColumnLayout {
                                    id: appsCol
                                    width: appsFlick.width - (appsFlick.contentHeight > appsFlick.height + 1 ? 10 : 0)
                                    spacing: 8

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
                                            implicitHeight: appInner.implicitHeight + 16
                                            radius: ap.innerRadius
                                            color: ap.rowBg

                                            ColumnLayout {
                                                id: appInner
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 10
                                                spacing: 6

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
                                                        text: appCard.isMuted ? "Muted" : (ap.safePct(appCard.modelData) + "%")
                                                        color: appCard.isMuted ? ap.dangerColor : (appMuteMa.containsMouse ? ap.fgPrimary : ap.fgMuted)
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 11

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

                                                PrecisionFader {
                                                    Layout.fillWidth: true
                                                    value: ap.safeVol(appCard.modelData)
                                                    muted: appCard.isMuted
                                                    accentColor: ap.accentColor
                                                    railHeight: 3
                                                    notchHeight: 11
                                                    onMoved: function(v) { ap.setNodeVol(appCard.modelData, v); }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── 3C. INPUT (PRECISION MIC FADER + FLAT DEVICE LIST) ──
                        ColumnLayout {
                            visible: ap.activeTab === "input"
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                visible: audioWin.activeSource !== null
                                Layout.fillWidth: true
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Item {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22

                                        Text {
                                            anchors.centerIn: parent
                                            text: audioWin.srcMuted ? "󰍭" : "󰍬"
                                            color: audioWin.srcMuted ? ap.dangerColor : (micMuteMa.containsMouse ? ap.fgPrimary : ap.accentColor)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 15
                                        }

                                        MouseArea {
                                            id: micMuteMa
                                            anchors.fill: parent
                                            anchors.margins: -5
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
                                        text: audioWin.srcMuted ? "Muted" : (ap.safePct(audioWin.activeSource) + "%")
                                        color: audioWin.srcMuted ? ap.dangerColor : ap.fgMuted
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: audioWin.srcMuted
                                    }
                                }

                                PrecisionFader {
                                    Layout.fillWidth: true
                                    value: ap.safeVol(audioWin.activeSource)
                                    muted: audioWin.srcMuted
                                    accentColor: ap.accentColor
                                    railHeight: 3
                                    notchHeight: 12
                                    onMoved: function(v) { ap.setNodeVol(audioWin.activeSource, v); }
                                }
                            }

                            Flickable {
                                id: srcFlick
                                visible: audioWin.sources.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(180, srcCol.implicitHeight)
                                contentHeight: srcCol.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                SlimScrollBar { target: srcFlick }

                                ColumnLayout {
                                    id: srcCol
                                    width: srcFlick.width - (srcFlick.contentHeight > srcFlick.height + 1 ? 10 : 0)
                                    spacing: 2

                                    Repeater {
                                        model: audioWin.sources
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool isActive: audioWin.activeSource && audioWin.activeSource.id === modelData.id
                                            readonly property bool rowMuted: modelData.audio ? modelData.audio.muted : false

                                            Layout.fillWidth: true
                                            implicitHeight: 34
                                            radius: ap.innerRadius
                                            color: isActive ? "#10FFFFFF" : (srcRowMa.containsMouse ? "#08FFFFFF" : "transparent")
                                            Behavior on color { ColorAnimation { duration: 100 } }

                                            Rectangle {
                                                visible: isActive
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                anchors.topMargin: 7
                                                anchors.bottomMargin: 7
                                                width: 2
                                                radius: 1
                                                color: ap.accentColor
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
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
                                                    text: rowMuted ? "OFF" : (ap.safePct(modelData) + "%")
                                                    color: rowMuted ? ap.dangerColor : (isActive ? ap.accentColor : ap.fgMuted)
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 11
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
