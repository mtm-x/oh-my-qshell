import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts

Item {
    id: bt

    property string themeId: "sumi-ink"
    property bool isSideRail: false
    property color panelBg: "#EC0B0B0E"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#1BFFFFFF"
    property int panelRadius: 14
    property int topMargin: 44

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10
    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)
    readonly property color tonalHover: Qt.lighter(tonalBg, 1.18)
    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color dangerColor: "#e56b64"

    readonly property color uiAccent: bt.accentColor
    readonly property color uiAccentFg: bt.fgOnAccent
    readonly property string uiFont: "Inter"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property int selectedIdx: 0

    readonly property var adapter: Bluetooth.defaultAdapter

    function toggle() {
        if (bt.open) {
            bt.close();
            return;
        }
        bt.selectedIdx = 0;
        bt.open = true;
    }

    function close() {
        if (bt.adapter && bt.adapter.discovering) {
            try { bt.adapter.discovering = false; } catch (e) {}
        }
        bt.open = false;
    }

    function togglePower() {
        if (!bt.adapter) return;
        if (bt.adapter.enabled && bt.adapter.discovering) {
            try { bt.adapter.discovering = false; } catch (e) {}
        }
        bt.adapter.enabled = !bt.adapter.enabled;
    }

    function toggleScan() {
        if (!bt.adapter || !bt.adapter.enabled) return;
        bt.adapter.discovering = !bt.adapter.discovering;
    }

    function deviceIcon(dev) {
        if (!dev) return "󰂯";
        var ic = String(dev.icon || "").toLowerCase();
        var nm = String(dev.name || dev.deviceName || "").toLowerCase();
        if (ic.indexOf("headset") !== -1 || ic.indexOf("headphone") !== -1 || nm.indexOf("buds") !== -1 || nm.indexOf("pods") !== -1 || nm.indexOf("headphone") !== -1 || nm.indexOf("wh-") !== -1)
            return "󰋋";
        if (ic.indexOf("audio") !== -1 || ic.indexOf("speaker") !== -1)
            return "󰓃";
        if (ic.indexOf("keyboard") !== -1)
            return "󰌌";
        if (ic.indexOf("mouse") !== -1 || ic.indexOf("trackpad") !== -1)
            return "󰍽";
        if (ic.indexOf("gaming") !== -1 || ic.indexOf("joystick") !== -1 || nm.indexOf("controller") !== -1 || nm.indexOf("xbox") !== -1 || nm.indexOf("dualsense") !== -1)
            return "󰊴";
        if (ic.indexOf("phone") !== -1)
            return "󰏲";
        if (ic.indexOf("computer") !== -1 || ic.indexOf("laptop") !== -1)
            return "󰌢";
        return "󰂯";
    }

    function deviceLabel(dev) {
        if (!dev) return "";
        var n = (dev.name && dev.name !== "") ? dev.name : dev.deviceName;
        return (n && n !== "") ? n : (dev.address || "Unknown");
    }

    function looksLikeMac(str) {
        if (!str) return true;
        return /^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test(str.trim());
    }

    function batteryPct(dev) {
        if (!dev || !dev.connected || !dev.batteryAvailable || dev.battery < 0) return -1;
        return dev.battery <= 1.0 ? Math.round(dev.battery * 100) : Math.round(dev.battery);
    }

    function statusText(dev) {
        if (!dev) return "";
        if (dev.pairing) return "Pairing…";
        if (dev.state === BluetoothDeviceState.Connecting) return "Connecting…";
        if (dev.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…";
        if (dev.connected) return "Connected";
        if (dev.paired) return "Saved";
        return "Tap to pair";
    }

    function activateDevice(dev) {
        if (!dev) return;
        if (dev.pairing) {
            try { dev.cancelPair(); } catch (e) {}
            return;
        }
        if (dev.connected || dev.state === BluetoothDeviceState.Connecting) {
            try { dev.disconnect(); } catch (e) {}
        } else if (dev.paired) {
            try {
                if (!dev.trusted) dev.trusted = true;
                dev.connect();
            } catch (e) {}
        } else {
            try {
                dev.trusted = true;
                dev.pair();
            } catch (e) {
                try { dev.connect(); } catch (e2) {}
            }
        }
    }

    function forgetDevice(dev) {
        if (!dev) return;
        try { dev.forget(); } catch (e) {}
    }

    // Modern Minimal Bluetooth Popover (LazyLoaded = 0 KB idle RAM)
    LazyLoader {
        active: bt.open

        PanelWindow {
            id: btWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-bluetooth"
            WlrLayershell.keyboardFocus: btWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: btWin._focusReleased = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            readonly property var rawDevices: (bt.adapter && bt.adapter.devices) ? bt.adapter.devices.values : []
            readonly property bool powered: bt.adapter ? bt.adapter.enabled : false
            readonly property bool scanning: bt.adapter ? bt.adapter.discovering : false

            readonly property var sortedDevices: {
                var list = [];
                for (var i = 0; i < rawDevices.length; i++) {
                    var d = rawDevices[i];
                    if (!d) continue;
                    var nm = bt.deviceLabel(d);
                    if (!d.paired && !d.connected && !d.pairing && bt.looksLikeMac(nm))
                        continue;
                    list.push(d);
                }
                function rank(d) {
                    if (d.connected) return 0;
                    if (d.state === BluetoothDeviceState.Connecting || d.pairing) return 1;
                    if (d.paired) return 2;
                    return 3;
                }
                list.sort(function(a, b) {
                    var ra = rank(a), rb = rank(b);
                    if (ra !== rb) return ra - rb;
                    return bt.deviceLabel(a).localeCompare(bt.deviceLabel(b));
                });
                return list;
            }

            Item {
                id: btRoot
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: bt.close()
                Keys.onDownPressed: {
                    if (btWin.sortedDevices.length > 0)
                        bt.selectedIdx = (bt.selectedIdx + 1) % btWin.sortedDevices.length;
                }
                Keys.onUpPressed: {
                    if (btWin.sortedDevices.length > 0)
                        bt.selectedIdx = (bt.selectedIdx + btWin.sortedDevices.length - 1) % btWin.sortedDevices.length;
                }
                Keys.onReturnPressed: {
                    if (btWin.powered && bt.selectedIdx >= 0 && bt.selectedIdx < btWin.sortedDevices.length)
                        bt.activateDevice(btWin.sortedDevices[bt.selectedIdx]);
                }
                Keys.onEnterPressed: {
                    if (btWin.powered && bt.selectedIdx >= 0 && bt.selectedIdx < btWin.sortedDevices.length)
                        bt.activateDevice(btWin.sortedDevices[bt.selectedIdx]);
                }
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_J && btWin.sortedDevices.length > 0) {
                        bt.selectedIdx = (bt.selectedIdx + 1) % btWin.sortedDevices.length;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_K && btWin.sortedDevices.length > 0) {
                        bt.selectedIdx = (bt.selectedIdx + btWin.sortedDevices.length - 1) % btWin.sortedDevices.length;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_S) {
                        bt.toggleScan();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_P) {
                        bt.togglePower();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Space && btWin.powered && bt.selectedIdx >= 0 && bt.selectedIdx < btWin.sortedDevices.length) {
                        bt.activateDevice(btWin.sortedDevices[bt.selectedIdx]);
                        ev.accepted = true;
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: bt.close()
                }

                ClippingRectangle {
                    id: panel
                    property bool entered: false

                    anchors.top: bt.isSideRail ? undefined : parent.top
                    anchors.right: bt.isSideRail ? undefined : parent.right
                    anchors.bottom: bt.isSideRail ? parent.bottom : undefined
                    anchors.left: bt.isSideRail ? parent.left : undefined
                    anchors.topMargin: bt.isSideRail ? 0 : bt.topMargin
                    anchors.rightMargin: bt.isSideRail ? 0 : 16
                    anchors.leftMargin: bt.isSideRail ? 66 : 0
                    anchors.bottomMargin: bt.isSideRail ? 28 : 0

                    width: 326
                    height: Math.min(484, Math.ceil(contentCol.implicitHeight) + 32)
                    radius: bt.cardRadius
                    color: bt.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    opacity: entered ? 1.0 : 0.0
                    scale: entered ? 1.0 : 0.96
                    transformOrigin: bt.isSideRail ? Item.BottomLeft : Item.Top

                    Component.onCompleted: entered = true

                    Behavior on opacity { NumberAnimation { duration: 165; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 210; easing.type: Easing.OutExpo } }

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: bt.cardRadius
                        anchors.rightMargin: bt.cardRadius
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

                        // Header: Concentric Icon Squircle + Title + Scan + M3 Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: bt.isSumi ? 4 : 13
                                color: btWin.powered ? bt.accentSoft : bt.tonalBg
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: btWin.powered ? "󰂯" : "󰂲"
                                    color: btWin.powered ? bt.accentColor : bt.fgMuted
                                    font.family: bt.iconFont
                                    font.pixelSize: 16
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: "Bluetooth"
                                    color: bt.fgPrimary
                                    font.family: bt.uiFont
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: !bt.adapter ? "No adapter" : (!btWin.powered ? "Off" : (btWin.scanning ? "Scanning…" : (btWin.sortedDevices.length + " devices")))
                                    color: bt.fgMuted
                                    font.family: bt.uiFont
                                    font.pixelSize: 11
                                }
                            }

                            // Scan chip
                            Rectangle {
                                visible: btWin.powered
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: bt.innerRadius
                                color: btWin.scanning ? bt.accentSoft : (scanMa.containsMouse ? bt.tonalHover : bt.tonalBg)
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰑓"
                                    color: btWin.scanning ? bt.accentColor : (scanMa.containsMouse ? bt.fgPrimary : bt.fgMuted)
                                    font.family: bt.iconFont
                                    font.pixelSize: 14

                                    RotationAnimator on rotation {
                                        from: 0
                                        to: 360
                                        duration: 1000
                                        loops: Animation.Infinite
                                        running: btWin.scanning
                                    }
                                }

                                MouseArea {
                                    id: scanMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bt.toggleScan()
                                }
                            }

                            // M3-style tactile pill switch (matches BarHoverCard & WifiPanel)
                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 24
                                radius: bt.isSumi ? 4 : 12
                                color: btWin.powered ? bt.accentColor : bt.tonalBg
                                border.width: btWin.powered ? 0 : 1
                                border.color: "#18FFFFFF"
                                Behavior on color { ColorAnimation { duration: 160 } }

                                Rectangle {
                                    y: 3
                                    width: btPowMa.pressed ? 21 : 18
                                    height: 18
                                    radius: bt.isSumi ? 3 : 9
                                    x: btWin.powered ? (parent.width - width - 3) : 3
                                    color: btWin.powered ? bt.fgOnAccent : bt.fgMuted
                                    Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                                    Behavior on width { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                MouseArea {
                                    id: btPowMa
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bt.togglePower()
                                }
                            }
                        }

                        // Subtle divider + live scanning hairline pulse
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 2

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 1
                                color: "#12FFFFFF"
                            }

                            Rectangle {
                                id: scanBar
                                visible: btWin.scanning
                                height: 2
                                width: 84
                                radius: 1
                                color: bt.accentColor
                                opacity: 0.85

                                SequentialAnimation on x {
                                    running: btWin.scanning
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0; to: Math.max(0, panel.width - 116); duration: 1100; easing.type: Easing.InOutSine }
                                    NumberAnimation { from: Math.max(0, panel.width - 116); to: 0; duration: 1100; easing.type: Easing.InOutSine }
                                }
                            }
                        }

                        // Empty / Off state
                        ColumnLayout {
                            visible: !btWin.powered || btWin.sortedDevices.length === 0
                            Layout.fillWidth: true
                            Layout.topMargin: 20
                            Layout.bottomMargin: 20
                            spacing: 8

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: !bt.adapter ? "󰂲" : (!btWin.powered ? "󰂲" : "󰂯")
                                color: "#2EFFFFFF"
                                font.family: bt.iconFont
                                font.pixelSize: 28
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: !bt.adapter ? "No adapter" : (!btWin.powered ? "Bluetooth is off" : (btWin.scanning ? "Searching nearby…" : "No devices"))
                                color: bt.fgMuted
                                font.family: bt.uiFont
                                font.pixelSize: 12
                            }
                        }

                        // Device list inside tonal tray
                        ListView {
                            id: devList
                            visible: btWin.powered && btWin.sortedDevices.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(368, contentHeight)
                            model: btWin.sortedDevices
                            spacing: 6
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Rectangle {
                                id: devRow
                                required property var modelData
                                required property int index
                                width: devList.width
                                height: 56
                                radius: bt.trayRadius

                                readonly property var dev: modelData
                                readonly property bool isConn: dev ? dev.connected : false
                                readonly property int batVal: bt.batteryPct(dev)
                                readonly property bool isSel: index === bt.selectedIdx || rowMa.containsMouse

                                color: isConn ? bt.accentSoft : (isSel ? bt.tonalHover : bt.tonalBg)
                                border.width: 1
                                border.color: isConn ? Qt.rgba(bt.accentColor.r, bt.accentColor.g, bt.accentColor.b, 0.45) : "transparent"

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                MouseArea {
                                    id: rowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: bt.selectedIdx = devRow.index
                                    onClicked: bt.activateDevice(devRow.dev)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    // Concentric icon squircle
                                    Rectangle {
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        radius: bt.innerRadius
                                        color: devRow.isConn ? bt.accentColor : bt.surfaceBase
                                        Behavior on color { ColorAnimation { duration: 130 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: bt.deviceIcon(devRow.dev)
                                            color: devRow.isConn ? bt.fgOnAccent : bt.fgPrimary
                                            font.family: bt.iconFont
                                            font.pixelSize: 15
                                        }
                                    }

                                    // Name & status
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: bt.deviceLabel(devRow.dev)
                                            color: bt.fgPrimary
                                            font.family: bt.uiFont
                                            font.pixelSize: 13
                                            font.weight: devRow.isConn ? Font.DemiBold : Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: bt.statusText(devRow.dev)
                                            color: devRow.isConn ? bt.accentColor : bt.fgMuted
                                            font.family: bt.uiFont
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Live peripheral battery readout (when exposed by BlueZ)
                                    Text {
                                        visible: devRow.batVal >= 0
                                        text: devRow.batVal + "%"
                                        color: devRow.batVal <= 20 ? bt.dangerColor : bt.fgPrimary
                                        font.family: bt.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        font.features: ({ "tnum": 1 })
                                    }

                                    // Forget button
                                    Rectangle {
                                        visible: devRow.dev && devRow.dev.paired
                                        opacity: (rowMa.containsMouse || forgetMa.containsMouse) ? 1.0 : 0.25
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: bt.innerRadius
                                        color: forgetMa.containsMouse ? "#28E56B64" : "transparent"
                                        Behavior on opacity { NumberAnimation { duration: 110 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰆴"
                                            color: forgetMa.containsMouse ? bt.dangerColor : bt.fgMuted
                                            font.family: bt.iconFont
                                            font.pixelSize: 13
                                        }

                                        MouseArea {
                                            id: forgetMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: bt.forgetDevice(devRow.dev)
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
