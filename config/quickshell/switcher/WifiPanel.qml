import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import Quickshell.Networking
import QtQuick
import QtQuick.Layouts

Item {
    id: wf

    property string themeId: "sumi-ink"
    property color panelBg: "#EC0B0B0E"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#1BFFFFFF"
    property int panelRadius: 14
    property int topMargin: 44

    readonly property bool isSumi: themeId === "sumi-ink"
    property bool isSideRail: themeId === "terracotta"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10

    readonly property string uiFont: "Inter"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    // Exact theme-pigmented tonal ladder synced with BarHoverCard.qml
    readonly property color surfaceBase: {
        if (themeId === "sumi-ink") return "#F209090C";
        if (themeId === "kintsugi") return "#F20C0C12";
        if (themeId === "nordic") return "#F20E141E";
        if (themeId === "matcha") return "#F30A0E0B";
        if (themeId === "terracotta") return "#F30C0908";
        if (themeId === "yozakura") return "#F2100B12";
        if (themeId === "saffron") return "#F30B0A07";
        return "#F20B0B0F";
    }

    readonly property color tonalBg: {
        if (themeId === "sumi-ink") return "#131318";
        if (themeId === "kintsugi") return "#161621";
        if (themeId === "nordic") return "#17202E";
        if (themeId === "matcha") return "#131B15";
        if (themeId === "terracotta") return "#1A1411";
        if (themeId === "yozakura") return "#1B131E";
        if (themeId === "saffron") return "#17150F";
        return "#15151C";
    }

    readonly property color tonalHover: {
        if (themeId === "sumi-ink") return "#1B1B22";
        if (themeId === "kintsugi") return "#1F1F2D";
        if (themeId === "nordic") return "#202C3E";
        if (themeId === "matcha") return "#1C271F";
        if (themeId === "terracotta") return "#251D19";
        if (themeId === "yozakura") return "#261B2B";
        if (themeId === "saffron") return "#221E15";
        return "#1E1E28";
    }

    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color cardBorder: "#1AFFFFFF"
    readonly property color hairline: "#12FFFFFF"

    readonly property color textPrimary: {
        if (themeId === "kintsugi") return "#f2f0f8";
        if (themeId === "nordic") return "#edf3fa";
        if (themeId === "matcha") return "#f1efe6";
        if (themeId === "terracotta") return "#f5ede4";
        if (themeId === "yozakura") return "#f8f1f5";
        if (themeId === "saffron") return "#f7f3e6";
        return "#f4f1ea";
    }

    readonly property color textSub: {
        if (themeId === "kintsugi") return "#c2bed2";
        if (themeId === "nordic") return "#b7c7dc";
        if (themeId === "matcha") return "#b9c0b4";
        if (themeId === "terracotta") return "#bfaea0";
        if (themeId === "yozakura") return "#d0beca";
        if (themeId === "saffron") return "#c9c1ad";
        return "#c6c1b8";
    }

    readonly property color textMuted: {
        if (themeId === "kintsugi") return "#7e798f";
        if (themeId === "nordic") return "#75889e";
        if (themeId === "matcha") return "#6e786b";
        if (themeId === "terracotta") return "#75665b";
        if (themeId === "yozakura") return "#927c8b";
        if (themeId === "saffron") return "#7d7664";
        return "#7d7973";
    }

    property bool open: false
    property int selectedIdx: 0
    property string pskTargetSsid: ""
    property bool showPsk: false

    // Live link telemetry synced with BarHoverCard (probed only while open)
    property string netIp: "—"
    property string netRate: "—"
    property string netSsid: ""
    property string netBand: ""

    signal opened()

    readonly property var wifiDevice: {
        var devs = Networking.devices ? Networking.devices.values : [];
        for (var i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi)
                return devs[i];
        }
        return null;
    }

    readonly property var liveNet: {
        var devs = Networking.devices ? Networking.devices.values : [];
        for (var i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wired && devs[i].connected)
                return { kind: "wired", connected: true, ssid: "Ethernet", signal: 100 };
        }
        if (wf.wifiDevice && Networking.wifiEnabled && wf.wifiDevice.connected) {
            var nets = wf.wifiDevice.networks ? wf.wifiDevice.networks.values : [];
            var ssid = "";
            var pct = 0;
            for (var j = 0; j < nets.length; j++) {
                if (nets[j] && nets[j].connected) {
                    ssid = nets[j].name || "";
                    pct = wf.signalPct(nets[j]);
                    break;
                }
            }
            return { kind: "wifi", connected: true, ssid: ssid || wf.netSsid || "Wi-Fi", signal: pct };
        }
        if (!Networking.wifiEnabled)
            return { kind: "off", connected: false, ssid: "Wi-Fi Off", signal: 0 };
        return { kind: "disconnected", connected: false, ssid: "Disconnected", signal: 0 };
    }

    function refreshTelemetry() {
        netProc.running = false;
        netProc.running = true;
    }

    function toggle() {
        if (wf.open) {
            wf.close();
            return;
        }
        wf.selectedIdx = 0;
        wf.pskTargetSsid = "";
        wf.showPsk = false;
        if (wf.wifiDevice && Networking.wifiEnabled) {
            try { wf.wifiDevice.scannerEnabled = true; } catch (e) {}
        }
        wf.refreshTelemetry();
        wf.open = true;
        wf.opened();
    }

    function openForSsid(ssid) {
        wf.selectedIdx = 0;
        wf.showPsk = false;
        wf.pskTargetSsid = ssid || "";
        if (wf.wifiDevice && Networking.wifiEnabled) {
            try { wf.wifiDevice.scannerEnabled = true; } catch (e) {}
        }
        wf.refreshTelemetry();
        wf.open = true;
        wf.opened();
    }

    function close() {
        if (wf.wifiDevice && wf.wifiDevice.scannerEnabled) {
            try { wf.wifiDevice.scannerEnabled = false; } catch (e) {}
        }
        wf.pskTargetSsid = "";
        wf.showPsk = false;
        wf.open = false;
    }

    function togglePower() {
        if (Networking.wifiEnabled && wf.wifiDevice && wf.wifiDevice.scannerEnabled) {
            try { wf.wifiDevice.scannerEnabled = false; } catch (e) {}
        }
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    function toggleScan() {
        if (!wf.wifiDevice || !Networking.wifiEnabled) return;
        wf.wifiDevice.scannerEnabled = !wf.wifiDevice.scannerEnabled;
    }

    function signalPct(net) {
        if (!net) return 0;
        var s = net.signalStrength;
        if (s <= 1.0) return Math.max(0, Math.min(100, Math.round(s * 100)));
        return Math.max(0, Math.min(100, Math.round(s)));
    }

    function signalIconPct(p) {
        if (p < 20) return "󰤯";
        if (p < 40) return "󰤟";
        if (p < 65) return "󰤢";
        if (p < 85) return "󰤥";
        return "󰤨";
    }

    function signalIcon(net) {
        return signalIconPct(signalPct(net));
    }

    function signalQuality(pct) {
        if (pct >= 80) return "Excellent";
        if (pct >= 60) return "Good";
        if (pct >= 35) return "Fair";
        return "Weak";
    }

    function isSecured(net) {
        if (!net) return false;
        return net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe;
    }

    function activateNetwork(net) {
        if (!net) return;
        if (net.connected || net.state === ConnectionState.Connecting) {
            wf.pskTargetSsid = "";
            try { net.disconnect(); } catch (e) {}
            return;
        }
        if (net.known || !wf.isSecured(net)) {
            wf.pskTargetSsid = "";
            try { net.connect(); } catch (e) {}
            return;
        }
        if (wf.pskTargetSsid === net.name) {
            wf.pskTargetSsid = "";
        } else {
            wf.showPsk = false;
            wf.pskTargetSsid = net.name;
        }
    }

    function submitPassword(net, psk) {
        if (!net || !psk || psk.length === 0) return;
        wf.pskTargetSsid = "";
        wf.showPsk = false;
        try { net.connectWithPsk(psk); } catch (e) {}
    }

    function forgetNetwork(net) {
        if (!net) return;
        if (wf.pskTargetSsid === net.name) wf.pskTargetSsid = "";
        try { net.forget(); } catch (e) {}
    }

    Process {
        id: netProc
        running: false
        command: ["sh", "-c", "python3 -c 'import subprocess,re\nip=\"—\"; rate=\"—\"; ssid=\"\"; band=\"\"\ntry:\n r=subprocess.run([\"nmcli\",\"-t\",\"-f\",\"ACTIVE,SSID,FREQ,RATE\",\"dev\",\"wifi\"],capture_output=True,text=True,timeout=1.5)\n for l in r.stdout.splitlines():\n  if l.startswith(\"yes:\"):\n   p=l.split(\":\")\n   ssid=p[1] if len(p)>1 else \"\"\n   fr=p[2] if len(p)>2 else \"\"\n   rt=p[3] if len(p)>3 else \"\"\n   m=re.search(r\"(\\d+)\",fr)\n   if m:\n    mhz=int(m.group(1))\n    band=\"6 GHz\" if mhz>=5900 else (\"5 GHz\" if mhz>=4900 else \"2.4 GHz\")\n   rate=rt.strip() or \"—\"\n   break\nexcept Exception: pass\ntry:\n r=subprocess.run([\"ip\",\"-4\",\"-o\",\"addr\",\"show\",\"scope\",\"global\"],capture_output=True,text=True,timeout=1)\n for l in r.stdout.splitlines():\n  m=re.search(r\"inet (\\d+\\.\\d+\\.\\d+\\.\\d+)\",l)\n  if m:\n   ip=m.group(1); break\nexcept Exception: pass\nprint(f\"{ip}\\t{rate}\\t{ssid}\\t{band}\")'"]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split("\t");
                if (parts.length >= 2) {
                    wf.netIp = parts[0] || "—";
                    wf.netRate = parts[1] || "—";
                    wf.netSsid = parts.length >= 3 ? (parts[2] || "") : "";
                    wf.netBand = parts.length >= 4 ? (parts[3] || "") : "";
                }
            }
        }
    }

    Timer {
        interval: 3500
        running: wf.open
        repeat: true
        onTriggered: wf.refreshTelemetry()
    }

    // Native NetworkManager Wi-Fi Sheet synced 1:1 with BarHoverCard (LazyLoaded = 0 KB idle RAM)
    LazyLoader {
        active: wf.open

        PanelWindow {
            id: wfWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-wifi"
            WlrLayershell.keyboardFocus: wfWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: wfWin._focusReleased = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            readonly property bool powered: Networking.wifiEnabled
            readonly property bool scanning: wf.wifiDevice ? wf.wifiDevice.scannerEnabled : false
            readonly property var rawNets: (wf.wifiDevice && wf.wifiDevice.networks) ? wf.wifiDevice.networks.values : []

            readonly property var sortedNetworks: {
                var byName = {};
                for (var i = 0; i < rawNets.length; i++) {
                    var n = rawNets[i];
                    if (!n || !n.name || n.name.trim() === "") continue;
                    var existing = byName[n.name];
                    if (!existing || n.connected || (!existing.connected && n.signalStrength > existing.signalStrength)) {
                        byName[n.name] = n;
                    }
                }
                var list = [];
                for (var k in byName) list.push(byName[k]);

                function rank(n) {
                    if (n.connected) return 0;
                    if (n.state === ConnectionState.Connecting) return 1;
                    if (n.known) return 2;
                    return 3;
                }
                list.sort(function(a, b) {
                    var ra = rank(a), rb = rank(b);
                    if (ra !== rb) return ra - rb;
                    return b.signalStrength - a.signalStrength;
                });
                return list;
            }

            Item {
                id: wfRoot
                anchors.fill: parent
                focus: wf.pskTargetSsid === ""

                Keys.onEscapePressed: {
                    if (wf.pskTargetSsid !== "")
                        wf.pskTargetSsid = "";
                    else
                        wf.close();
                }
                Keys.onDownPressed: {
                    if (wf.pskTargetSsid === "" && wfWin.sortedNetworks.length > 0)
                        wf.selectedIdx = (wf.selectedIdx + 1) % wfWin.sortedNetworks.length;
                }
                Keys.onUpPressed: {
                    if (wf.pskTargetSsid === "" && wfWin.sortedNetworks.length > 0)
                        wf.selectedIdx = (wf.selectedIdx + wfWin.sortedNetworks.length - 1) % wfWin.sortedNetworks.length;
                }
                Keys.onReturnPressed: {
                    if (wf.pskTargetSsid === "" && wfWin.powered && wf.selectedIdx >= 0 && wf.selectedIdx < wfWin.sortedNetworks.length)
                        wf.activateNetwork(wfWin.sortedNetworks[wf.selectedIdx]);
                }
                Keys.onEnterPressed: {
                    if (wf.pskTargetSsid === "" && wfWin.powered && wf.selectedIdx >= 0 && wf.selectedIdx < wfWin.sortedNetworks.length)
                        wf.activateNetwork(wfWin.sortedNetworks[wf.selectedIdx]);
                }
                Keys.onPressed: function(ev) {
                    if (wf.pskTargetSsid !== "") return;
                    if (ev.key === Qt.Key_Q) {
                        wf.close();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_J && wfWin.sortedNetworks.length > 0) {
                        wf.selectedIdx = (wf.selectedIdx + 1) % wfWin.sortedNetworks.length;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_K && wfWin.sortedNetworks.length > 0) {
                        wf.selectedIdx = (wf.selectedIdx + wfWin.sortedNetworks.length - 1) % wfWin.sortedNetworks.length;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_S) {
                        wf.toggleScan();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_P) {
                        wf.togglePower();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Space && wfWin.powered && wf.selectedIdx >= 0 && wf.selectedIdx < wfWin.sortedNetworks.length) {
                        wf.activateNetwork(wfWin.sortedNetworks[wf.selectedIdx]);
                        ev.accepted = true;
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: wf.close()
                }

                // Exact same 316px width, 16px right margin (or left rail anchor), 22px radius & pigmented tonal ladder as BarHoverCard
                ClippingRectangle {
                    id: panel
                    property bool entered: false

                    anchors.top: wf.isSideRail ? undefined : parent.top
                    anchors.right: wf.isSideRail ? undefined : parent.right
                    anchors.bottom: wf.isSideRail ? parent.bottom : undefined
                    anchors.left: wf.isSideRail ? parent.left : undefined
                    anchors.topMargin: wf.isSideRail ? 0 : wf.topMargin
                    anchors.rightMargin: wf.isSideRail ? 0 : 16
                    anchors.leftMargin: wf.isSideRail ? 66 : 0
                    anchors.bottomMargin: wf.isSideRail ? 28 : 0

                    width: 316
                    height: Math.min(484, Math.ceil(contentCol.implicitHeight) + 32)
                    radius: wf.cardRadius
                    color: wf.surfaceBase
                    border.width: 1
                    border.color: wf.cardBorder

                    opacity: entered ? 1.0 : 0.0
                    scale: entered ? 1.0 : 0.96
                    transformOrigin: wf.isSideRail ? Item.BottomLeft : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 210; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutExpo } }

                    // Subtle top glass catchlight matching BarHoverCard
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: wf.cardRadius
                        anchors.rightMargin: wf.cardRadius
                        height: 1
                        color: "#18FFFFFF"
                        z: 20
                    }

                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        id: contentCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 12

                        // Header: Identical Icon Squircle + Active SSID + Scan + Tactile Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: wf.isSumi ? 4 : 13
                                color: wf.liveNet.connected ? wf.accentSoft : wf.tonalBg
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: wf.liveNet.kind === "wired"
                                        ? "󰈀"
                                        : (wf.liveNet.connected ? wf.signalIconPct(wf.liveNet.signal) : "󰤭")
                                    color: wf.liveNet.connected ? wf.accentColor : wf.textMuted
                                    font.family: wf.iconFont
                                    font.pixelSize: 16
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: wf.liveNet.ssid
                                    color: wf.textPrimary
                                    font.family: wf.uiFont
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (!wf.liveNet.connected) {
                                            if (!Networking.wifiEnabled) return "Radio off";
                                            return wfWin.scanning ? "Scanning…" : "Not connected";
                                        }
                                        if (wf.liveNet.kind === "wired")
                                            return "Ethernet · Connected";
                                        var band = wf.netBand !== "" ? (wf.netBand + " · ") : "";
                                        return band + wf.liveNet.signal + "% · " + wf.signalQuality(wf.liveNet.signal);
                                    }
                                    color: wf.liveNet.connected ? wf.textSub : wf.textMuted
                                    font.family: wf.uiFont
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            // Quiet Circular Scan Button
                            Rectangle {
                                visible: wfWin.powered && wf.wifiDevice !== null
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                radius: wf.isSumi ? 4 : 14
                                color: wfWin.scanning ? wf.accentSoft : (scanMa.containsMouse ? wf.tonalHover : wf.tonalBg)
                                scale: scanMa.pressed ? 0.92 : 1.0
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰑓"
                                    color: wfWin.scanning ? wf.accentColor : (scanMa.containsMouse ? wf.textPrimary : wf.textMuted)
                                    font.family: wf.iconFont
                                    font.pixelSize: 13

                                    RotationAnimator on rotation {
                                        from: 0
                                        to: 360
                                        duration: 1000
                                        loops: Animation.Infinite
                                        running: wfWin.scanning
                                    }
                                }

                                MouseArea {
                                    id: scanMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wf.toggleScan()
                                }
                            }

                            // Identical M3-style tactile toggle switch (44x24)
                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: 12
                                color: wfWin.powered ? wf.accentColor : wf.tonalHover
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Rectangle {
                                    y: 3
                                    width: powerToggleMa.pressed ? 21 : 18
                                    height: 18
                                    radius: 9
                                    x: wfWin.powered ? (parent.width - width - 3) : 3
                                    color: wfWin.powered ? wf.fgOnAccent : wf.textSub
                                    Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                                    Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: powerToggleMa
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wf.togglePower()
                                }
                            }
                        }

                        // Identical Quiet IP + Link Rate Pill (only when connected)
                        Rectangle {
                            visible: wf.liveNet.connected
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: wf.innerRadius
                            color: wf.tonalBg

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 8

                                Text {
                                    text: wf.netIp
                                    color: wf.textSub
                                    font.family: wf.iconFont
                                    font.pixelSize: 11
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: wf.liveNet.kind === "wired" ? "1000 Mb/s" : wf.netRate
                                    color: wf.textMuted
                                    font.family: wf.iconFont
                                    font.pixelSize: 11
                                }
                            }
                        }

                        // Empty / Off State inside clean tonal tray
                        Rectangle {
                            visible: !wfWin.powered || wfWin.sortedNetworks.length === 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 84
                            radius: wf.trayRadius
                            color: wf.tonalBg

                            Column {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: !wf.wifiDevice ? "󰤭" : (!wfWin.powered ? "󰤭" : "󰤨")
                                    color: wf.textMuted
                                    opacity: 0.45
                                    font.family: wf.iconFont
                                    font.pixelSize: 22
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: !wf.wifiDevice ? "No Wi-Fi device" : (!wfWin.powered ? "Wi-Fi is off" : (wfWin.scanning ? "Scanning for networks…" : "No networks found"))
                                    color: wf.textMuted
                                    font.family: wf.uiFont
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // Unified Tonal Network Tray (Borderless rows matching BarHoverCard + full scroll, forget & PSK prompt)
                        Rectangle {
                            visible: wfWin.powered && wfWin.sortedNetworks.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(340, netList.contentHeight) + 8
                            radius: wf.trayRadius
                            color: wf.tonalBg

                            ListView {
                                id: netList
                                anchors.fill: parent
                                anchors.margins: 4
                                model: wfWin.sortedNetworks
                                spacing: 2
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                delegate: Rectangle {
                                    id: netRow
                                    required property var modelData
                                    required property int index

                                    width: netList.width
                                    readonly property var net: modelData
                                    readonly property bool isConn: net ? net.connected : false
                                    readonly property bool isBusy: net ? (net.state === ConnectionState.Connecting || net.state === ConnectionState.Disconnecting) : false
                                    readonly property bool isPrompt: net ? (wf.pskTargetSsid === net.name) : false
                                    readonly property bool isSel: index === wf.selectedIdx || rowMa.containsMouse
                                    readonly property int pct: wf.signalPct(net)

                                    height: isPrompt ? 86 : 38
                                    radius: wf.innerRadius
                                    color: isConn
                                        ? wf.accentSoft
                                        : ((isSel || isPrompt) ? wf.tonalHover : "transparent")
                                    clip: true

                                    Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.OutExpo } }
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: 0

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 38

                                            MouseArea {
                                                id: rowMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: wf.selectedIdx = netRow.index
                                                onClicked: wf.activateNetwork(netRow.net)
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 10
                                                spacing: 8

                                                Text {
                                                    text: wf.signalIcon(netRow.net)
                                                    color: netRow.isConn ? wf.accentColor : wf.textSub
                                                    font.family: wf.iconFont
                                                    font.pixelSize: 14
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: netRow.net ? netRow.net.name : ""
                                                    color: (netRow.isConn || netRow.isSel) ? wf.textPrimary : wf.textSub
                                                    font.family: wf.uiFont
                                                    font.pixelSize: 12
                                                    font.weight: netRow.isConn ? Font.DemiBold : Font.Normal
                                                    elide: Text.ElideRight
                                                }

                                                // Subtle Forget Action (appears cleanly on hover for known/connected networks)
                                                Rectangle {
                                                    visible: netRow.net && (netRow.net.known || netRow.isConn) && (rowMa.containsMouse || forgetMa.containsMouse)
                                                    Layout.preferredWidth: 24
                                                    Layout.preferredHeight: 24
                                                    radius: wf.isSumi ? 3 : 12
                                                    color: forgetMa.containsMouse ? "#2AE56B64" : "transparent"
                                                    Behavior on color { ColorAnimation { duration: 110 } }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰆴"
                                                        color: forgetMa.containsMouse ? "#e56b64" : wf.textMuted
                                                        font.family: wf.iconFont
                                                        font.pixelSize: 12
                                                    }

                                                    MouseArea {
                                                        id: forgetMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: wf.forgetNetwork(netRow.net)
                                                    }
                                                }

                                                Text {
                                                    visible: !netRow.isConn && !netRow.isBusy && netRow.net && wf.isSecured(netRow.net)
                                                    text: "󰌾"
                                                    color: wf.textMuted
                                                    opacity: 0.7
                                                    font.family: wf.iconFont
                                                    font.pixelSize: 10
                                                }

                                                Text {
                                                    text: {
                                                        if (netRow.isBusy) return "…";
                                                        if (netRow.isConn) return "󰄬";
                                                        if (netRow.net && netRow.net.known) return "Saved";
                                                        return netRow.pct + "%";
                                                    }
                                                    color: netRow.isConn ? wf.accentColor : wf.textMuted
                                                    font.family: netRow.isConn ? wf.iconFont : wf.uiFont
                                                    font.pixelSize: netRow.isConn ? 13 : 11
                                                }
                                            }
                                        }

                                        // Inline Password Entry (expands smoothly inside row)
                                        RowLayout {
                                            visible: netRow.isPrompt
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 8
                                            Layout.rightMargin: 8
                                            Layout.bottomMargin: 8
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: 34
                                                radius: wf.innerRadius
                                                color: wf.surfaceBase
                                                border.width: 1
                                                border.color: pskInput.activeFocus ? wf.accentColor : wf.hairline
                                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 9
                                                    spacing: 6

                                                    TextInput {
                                                        id: pskInput
                                                        Layout.fillWidth: true
                                                        color: wf.textPrimary
                                                        selectionColor: wf.accentColor
                                                        selectedTextColor: wf.fgOnAccent
                                                        font.family: wf.uiFont
                                                        font.pixelSize: 12
                                                        echoMode: wf.showPsk ? TextInput.Normal : TextInput.Password
                                                        clip: true
                                                        selectByMouse: true
                                                        focus: netRow.isPrompt

                                                        onVisibleChanged: {
                                                            if (visible) {
                                                                text = "";
                                                                forceActiveFocus();
                                                            }
                                                        }

                                                        Keys.onReturnPressed: wf.submitPassword(netRow.net, text)
                                                        Keys.onEnterPressed: wf.submitPassword(netRow.net, text)
                                                        Keys.onEscapePressed: {
                                                            wf.pskTargetSsid = "";
                                                            wfRoot.forceActiveFocus();
                                                        }

                                                        Text {
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            visible: pskInput.text === ""
                                                            text: "Password"
                                                            color: wf.textMuted
                                                            font.family: wf.uiFont
                                                            font.pixelSize: 12
                                                        }
                                                    }

                                                    Text {
                                                        text: wf.showPsk ? "󰈉" : "󰈈"
                                                        color: eyeMa.containsMouse ? wf.textPrimary : wf.textMuted
                                                        font.family: wf.iconFont
                                                        font.pixelSize: 13

                                                        MouseArea {
                                                            id: eyeMa
                                                            anchors.fill: parent
                                                            anchors.margins: -4
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: wf.showPsk = !wf.showPsk
                                                        }
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredWidth: 34
                                                Layout.preferredHeight: 34
                                                radius: wf.innerRadius
                                                color: pskInput.text.length > 0 ? wf.accentColor : wf.surfaceBase
                                                scale: subMa.pressed ? 0.93 : 1.0
                                                Behavior on color { ColorAnimation { duration: 130 } }
                                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰁔"
                                                    color: pskInput.text.length > 0 ? wf.fgOnAccent : wf.textMuted
                                                    font.family: wf.iconFont
                                                    font.pixelSize: 15
                                                }

                                                MouseArea {
                                                    id: subMa
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: wf.submitPassword(netRow.net, pskInput.text)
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
