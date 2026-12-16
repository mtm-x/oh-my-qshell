import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: pm

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property color bgColor: "#E807070A"
    property color cardBg: "#FF131318"
    property color borderColor: "#22FFFFFF"
    property int panelRadius: 14

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10
    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)
    readonly property color tonalHover: Qt.lighter(tonalBg, 1.18)
    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color dangerColor: "#e56b64"
    readonly property color dangerSoft: "#26E56B64"

    property bool open: false
    property int focusedIdx: 0

    property string activeStyle: "capsule"

    readonly property var styleCatalog: [
        { id: "classic", num: "01", name: "Classic" },
        { id: "capsule", num: "02", name: "Capsule" },
        { id: "bento",   num: "03", name: "Bento" },
        { id: "rail",    num: "04", name: "Rail" },
        { id: "radial",  num: "05", name: "Radial" },
        { id: "split",   num: "06", name: "Split" },
        { id: "strip",   num: "07", name: "Strip" },
        { id: "palette", num: "08", name: "Palette" }
    ]

    function themeKanji() {
        if (pm.themeId === "monolith") return "零";
        if (pm.themeId === "kintsugi") return "紫";
        if (pm.themeId === "nordic") return "霜";
        if (pm.themeId === "matcha") return "茶";
        if (pm.themeId === "terracotta") return "陶";
        if (pm.themeId === "yozakura") return "桜";
        if (pm.themeId === "saffron") return "黄";
        return "墨";
    }

    function formattedNow() {
        var d = new Date();
        var hh = (d.getHours() < 10 ? "0" : "") + d.getHours();
        var mm = (d.getMinutes() < 10 ? "0" : "") + d.getMinutes();
        return hh + ":" + mm;
    }

    readonly property var actions: [
        { id: "lock",      label: "Lock",      hint: "Lock current session",  keyLabel: "L", icon: "󰌾", key: Qt.Key_L, danger: false, cmd: "pidof hyprlock || hyprlock" },
        { id: "suspend",   label: "Sleep",     hint: "Suspend to RAM",        keyLabel: "S", icon: "󰤄", key: Qt.Key_S, danger: false, cmd: "systemctl suspend" },
        { id: "logout",    label: "Logout",    hint: "Exit Hyprland session", keyLabel: "E", icon: "󰍃", key: Qt.Key_E, danger: false, cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; hyprctl eval 'hl.dispatch(hl.dsp.exit())'" },
        { id: "hibernate", label: "Hibernate", hint: "Suspend to disk",       keyLabel: "H", icon: "󰒲", key: Qt.Key_H, danger: false, cmd: "systemctl hibernate" },
        { id: "reboot",    label: "Reboot",    hint: "Restart system",        keyLabel: "R", icon: "󰜉", key: Qt.Key_R, danger: false, cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; systemctl reboot" },
        { id: "shutdown",  label: "Power",     hint: "Shut down machine",     keyLabel: "P", icon: "󰐥", key: Qt.Key_P, danger: true,  cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; systemctl poweroff" }
    ]

    Process {
        id: initStyleProc
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/power_style\" 2>/dev/null || echo capsule"]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                for (var i = 0; i < pm.styleCatalog.length; i++) {
                    if (pm.styleCatalog[i].id === s) {
                        pm.activeStyle = s;
                        break;
                    }
                }
            }
        }
    }

    Process {
        id: saveStyleProc
        running: false
    }

    function setStyleById(styleId) {
        var valid = false;
        for (var i = 0; i < pm.styleCatalog.length; i++) {
            if (pm.styleCatalog[i].id === styleId) {
                valid = true;
                break;
            }
        }
        if (!valid) return;
        pm.activeStyle = styleId;
        saveStyleProc.running = false;
        saveStyleProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/power_style\"",
            "sh", styleId
        ];
        saveStyleProc.running = true;
    }

    function stepStyle(delta) {
        var idx = 0;
        for (var i = 0; i < pm.styleCatalog.length; i++) {
            if (pm.styleCatalog[i].id === pm.activeStyle) {
                idx = i;
                break;
            }
        }
        var next = (idx + delta + pm.styleCatalog.length) % pm.styleCatalog.length;
        pm.setStyleById(pm.styleCatalog[next].id);
    }

    function toggle() {
        if (pm.open) {
            pm.open = false;
            return;
        }
        pm.focusedIdx = 0;
        pm.open = true;
    }

    function close() {
        pm.open = false;
    }

    function runAction(idx) {
        if (idx < 0 || idx >= pm.actions.length) return;
        var cmd = pm.actions[idx].cmd;
        pm.open = false;
        execProc.command = ["sh", "-c", cmd];
        execProc.running = true;
    }

    Process {
        id: execProc
        running: false
    }

    // =====================================================================
    // 1. POWER MENU OVERLAY (CAPSULE · BENTO · RAIL · RADIAL — 0 KB IDLE)
    // =====================================================================
    LazyLoader {
        active: pm.open

        PanelWindow {
            id: pmWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-power"
            WlrLayershell.keyboardFocus: pmWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: pmWin._focusReleased = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                id: stage
                anchors.fill: parent
                focus: true
                opacity: 0

                Component.onCompleted: {
                    opacity = 1;
                    dockPill.scale = 1.0;
                    bentoBox.scale = 1.0;
                    railPanel.anchors.rightMargin = 18;
                    radialHub.scale = 1.0;
                    paletteBox.scale = 1.0;
                }

                Behavior on opacity {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                Keys.onEscapePressed: pm.close()
                Keys.onLeftPressed: pm.focusedIdx = (pm.focusedIdx + pm.actions.length - 1) % pm.actions.length
                Keys.onRightPressed: pm.focusedIdx = (pm.focusedIdx + 1) % pm.actions.length
                Keys.onUpPressed: {
                    if (pm.activeStyle === "bento") pm.focusedIdx = (pm.focusedIdx + 3) % 6;
                    else pm.focusedIdx = (pm.focusedIdx + pm.actions.length - 1) % pm.actions.length;
                }
                Keys.onDownPressed: {
                    if (pm.activeStyle === "bento") pm.focusedIdx = (pm.focusedIdx + 3) % 6;
                    else pm.focusedIdx = (pm.focusedIdx + 1) % pm.actions.length;
                }
                Keys.onTabPressed: pm.focusedIdx = (pm.focusedIdx + 1) % pm.actions.length
                Keys.onBacktabPressed: pm.focusedIdx = (pm.focusedIdx + pm.actions.length - 1) % pm.actions.length
                Keys.onReturnPressed: pm.runAction(pm.focusedIdx)
                Keys.onEnterPressed: pm.runAction(pm.focusedIdx)
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Space) {
                        pm.runAction(pm.focusedIdx);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_J) {
                        pm.focusedIdx = (pm.activeStyle === "bento") ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 1) % 6);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_K) {
                        pm.focusedIdx = (pm.activeStyle === "bento") ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 5) % 6);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_BracketLeft) {
                        pm.stepStyle(-1);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_BracketRight) {
                        pm.stepStyle(1);
                        ev.accepted = true;
                        return;
                    }
                    if (ev.key === Qt.Key_1) { pm.focusedIdx = 0; ev.accepted = true; return; }
                    if (ev.key === Qt.Key_2) { pm.focusedIdx = 1; ev.accepted = true; return; }
                    if (ev.key === Qt.Key_3) { pm.focusedIdx = 2; ev.accepted = true; return; }
                    if (ev.key === Qt.Key_4) { pm.focusedIdx = 3; ev.accepted = true; return; }
                    if (ev.key === Qt.Key_5) { pm.focusedIdx = 4; ev.accepted = true; return; }
                    if (ev.key === Qt.Key_6) { pm.focusedIdx = 5; ev.accepted = true; return; }
                    for (var i = 0; i < pm.actions.length; i++) {
                        if (ev.key === pm.actions[i].key) {
                            pm.runAction(i);
                            ev.accepted = true;
                            return;
                        }
                    }
                }

                // Dimmed scrim
                Rectangle {
                    anchors.fill: parent
                    color: "#78040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: pm.close()
                    }
                }

                // ── STYLE 02: CAPSULE (Kinetic Horizontal Accordion Pill) ──
                Rectangle {
                    id: dockPill
                    visible: pm.activeStyle === "capsule" || pm.activeStyle === "classic"
                    anchors.centerIn: parent
                    width: btnRow.implicitWidth + 24
                    height: 82
                    radius: pm.isSumi ? 6 : 41
                    color: pm.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    scale: 0.92

                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }

                    MouseArea { anchors.fill: parent }

                    Row {
                        id: btnRow
                        anchors.centerIn: parent
                        spacing: 8

                        Repeater {
                            model: pm.actions

                            delegate: Rectangle {
                                id: pill
                                readonly property bool active: index === pm.focusedIdx
                                readonly property color fillCol: modelData.danger ? Qt.rgba(0.86, 0.15, 0.15, 0.24) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.20)
                                readonly property color edgeCol: modelData.danger ? Qt.rgba(0.94, 0.27, 0.27, 0.72) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.65)
                                readonly property color icoCol: modelData.danger ? "#f87171" : pm.accentColor
                                readonly property color txtCol: "#f4f1ea"

                                width: active ? 148 : 58
                                height: 58
                                radius: pm.isSumi ? 4 : 29
                                color: active ? fillCol : pm.tonalBg
                                border.width: 1
                                border.color: active ? edgeCol : "transparent"
                                clip: true

                                Behavior on width { NumberAnimation { duration: 210; easing.type: Easing.OutExpo } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: pill.active ? 9 : 0

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        color: pill.active ? pill.icoCol : (modelData.danger ? "#ef4444" : "#d8d3ca")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 21
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        visible: pill.width > 92
                                        opacity: pill.active ? 1.0 : 0.0
                                        color: pill.txtCol
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                        font.bold: true
                                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: pm.focusedIdx = index
                                    onClicked: pm.runAction(index)
                                }
                            }
                        }
                    }
                }

                // ── STYLE 03: BENTO (Architectural 3×2 Frosted Glass Grid) ──
                Rectangle {
                    id: bentoBox
                    visible: pm.activeStyle === "bento"
                    anchors.centerIn: parent
                    width: 552
                    height: 332
                    radius: pm.cardRadius
                    color: pm.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    scale: 0.93

                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.leftMargin: pm.cardRadius; anchors.rightMargin: pm.cardRadius
                        height: 1; color: "#18FFFFFF"
                    }

                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }

                    MouseArea { anchors.fill: parent }

                    GridLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        columns: 3
                        rowSpacing: 12
                        columnSpacing: 12

                        Repeater {
                            model: pm.actions

                            delegate: Rectangle {
                                id: bTile
                                readonly property bool active: index === pm.focusedIdx
                                readonly property color fillCol: modelData.danger ? Qt.rgba(0.86, 0.15, 0.15, 0.24) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.20)
                                readonly property color edgeCol: modelData.danger ? Qt.rgba(0.94, 0.27, 0.27, 0.72) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.65)
                                readonly property color icoCol: modelData.danger ? "#f87171" : pm.accentColor
                                readonly property color txtCol: "#f4f1ea"

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: pm.trayRadius
                                color: active ? fillCol : pm.tonalBg
                                border.width: 1
                                border.color: active ? edgeCol : "transparent"
                                scale: active ? 1.02 : 1.0

                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: 10
                                    anchors.rightMargin: 12
                                    text: modelData.keyLabel
                                    color: bTile.active ? bTile.icoCol : "#5a5a64"
                                    opacity: bTile.active ? 0.9 : 0.8
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.icon
                                        color: bTile.active ? bTile.icoCol : (modelData.danger ? "#ef4444" : "#e4e0d8")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 28
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        color: bTile.active ? bTile.txtCol : "#a8a49c"
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                        font.bold: bTile.active
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: pm.focusedIdx = index
                                    onClicked: pm.runAction(index)
                                }
                            }
                        }
                    }
                }

                // ── STYLE 04: RAIL (Vertical Right-Edge Docked Power Strip) ──
                Rectangle {
                    id: railPanel
                    visible: pm.activeStyle === "rail"
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: -280
                    width: 248
                    height: railCol.implicitHeight + 28
                    radius: pm.cardRadius
                    color: pm.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"

                    Behavior on anchors.rightMargin {
                        NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                    }

                    MouseArea { anchors.fill: parent }

                    Column {
                        id: railCol
                        anchors.centerIn: parent
                        width: parent.width - 24
                        spacing: 6

                        Repeater {
                            model: pm.actions

                            delegate: Rectangle {
                                id: rRow
                                readonly property bool active: index === pm.focusedIdx
                                readonly property color fillCol: modelData.danger ? Qt.rgba(0.86, 0.15, 0.15, 0.24) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.20)
                                readonly property color edgeCol: modelData.danger ? Qt.rgba(0.94, 0.27, 0.27, 0.72) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.65)
                                readonly property color icoCol: modelData.danger ? "#f87171" : pm.accentColor
                                readonly property color txtCol: "#f4f1ea"

                                width: parent.width
                                height: 50
                                radius: pm.trayRadius
                                color: active ? fillCol : pm.tonalBg
                                border.width: 1
                                border.color: active ? edgeCol : "transparent"

                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 14

                                    Text {
                                        text: modelData.icon
                                        color: rRow.active ? rRow.icoCol : (modelData.danger ? "#ef4444" : "#d8d3ca")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 19
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        color: rRow.active ? rRow.txtCol : "#e4e0d8"
                                        font.family: "Inter"
                                        font.pixelSize: 14
                                        font.bold: rRow.active
                                    }

                                    Text {
                                        text: modelData.keyLabel
                                        color: rRow.active ? rRow.icoCol : "#68666e"
                                        opacity: rRow.active ? 0.9 : 0.9
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: pm.focusedIdx = index
                                    onClicked: pm.runAction(index)
                                }
                            }
                        }
                    }
                }

                // ── STYLE 05: RADIAL (Precision Circular Orbital Ring) ──
                Item {
                    id: radialHub
                    visible: pm.activeStyle === "radial"
                    anchors.centerIn: parent
                    width: 368
                    height: 368
                    scale: 0.90

                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }

                    // Subtle orbital ring guide
                    Rectangle {
                        anchors.centerIn: parent
                        width: 256
                        height: 256
                        radius: 128
                        color: "transparent"
                        border.width: 1
                        border.color: pm.borderColor
                    }

                    // Center hub readout showing active action
                    Rectangle {
                        id: centerDial
                        readonly property var cur: pm.actions[pm.focusedIdx] || pm.actions[0]
                        readonly property color ringCol: cur.danger ? "#dc2626" : pm.accentColor
                        anchors.centerIn: parent
                        width: 132
                        height: 132
                        radius: 66
                        color: pm.bgColor
                        border.width: 1
                        border.color: ringCol

                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: centerDial.cur.icon
                                color: centerDial.ringCol
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 28
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: centerDial.cur.label
                                color: "#f4f1ea"
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.bold: true
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pm.runAction(pm.focusedIdx)
                        }
                    }

                    // 6 orbital circular nodes
                    Repeater {
                        model: pm.actions

                        delegate: Rectangle {
                            id: radNode
                            readonly property bool active: index === pm.focusedIdx
                            readonly property real angleRad: (-Math.PI / 2.0) + (index * Math.PI / 3.0)
                            readonly property color fillCol: modelData.danger ? Qt.rgba(0.86, 0.15, 0.15, 0.28) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.22)
                            readonly property color edgeCol: modelData.danger ? Qt.rgba(0.94, 0.27, 0.27, 0.78) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.72)
                            readonly property color txtCol: modelData.danger ? "#f87171" : pm.accentColor

                            width: active ? 68 : 58
                            height: active ? 68 : 58
                            radius: width / 2
                            x: Math.round((radialHub.width / 2) + Math.cos(angleRad) * 128 - (width / 2))
                            y: Math.round((radialHub.height / 2) + Math.sin(angleRad) * 128 - (height / 2))
                            color: active ? fillCol : pm.bgColor
                            border.width: 1
                            border.color: active ? edgeCol : pm.borderColor

                            Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                            Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                color: radNode.active ? radNode.txtCol : (modelData.danger ? "#ef4444" : "#d8d3ca")
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: radNode.active ? 23 : 20
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: pm.focusedIdx = index
                                onClicked: pm.runAction(index)
                            }
                        }
                    }
                }

                // ── STYLE 06: SPLIT (Editorial 2-Column Session Card) ──
                Rectangle {
                    visible: pm.activeStyle === "split"
                    anchors.centerIn: parent
                    width: 560
                    height: 332
                    radius: pm.cardRadius
                    color: pm.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"

                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        anchors.leftMargin: pm.cardRadius; anchors.rightMargin: pm.cardRadius
                        height: 1; color: "#18FFFFFF"
                    }

                    MouseArea { anchors.fill: parent }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Left Editorial Pane: Live Time + Theme Watermark + Selected Action
                        Item {
                            Layout.preferredWidth: 214
                            Layout.fillHeight: true

                            Text {
                                anchors.centerIn: parent
                                text: pm.themeKanji()
                                color: "#0DFFFFFF"
                                font.family: "Noto Sans CJK JP"
                                font.pixelSize: 132
                                font.bold: true
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 24
                                anchors.rightMargin: 20
                                spacing: 8

                                Text {
                                    text: pm.formattedNow()
                                    color: "#f4f1ea"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 42
                                    font.bold: true
                                }

                                Rectangle {
                                    width: 34
                                    height: 2
                                    radius: 1
                                    color: pm.accentColor
                                }

                                Text {
                                    text: pm.actions[pm.focusedIdx].label.toUpperCase()
                                    color: pm.actions[pm.focusedIdx].danger ? "#f87171" : pm.accentColor
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.bold: true
                                    font.letterSpacing: 2
                                }
                            }
                        }

                        // Vertical hairline divider
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            Layout.topMargin: 18
                            Layout.bottomMargin: 18
                            color: pm.borderColor
                        }

                        // Right Action List
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.margins: 16
                            spacing: 6

                            Repeater {
                                model: pm.actions

                                delegate: Rectangle {
                                    id: spRow
                                    readonly property bool active: index === pm.focusedIdx
                                    readonly property color fillCol: modelData.danger ? Qt.rgba(0.86, 0.15, 0.15, 0.24) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.20)
                                    readonly property color edgeCol: modelData.danger ? Qt.rgba(0.94, 0.27, 0.27, 0.72) : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.65)
                                    readonly property color icoCol: modelData.danger ? "#f87171" : pm.accentColor
                                    readonly property color txtCol: "#f4f1ea"

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: pm.innerRadius
                                    color: active ? fillCol : pm.tonalBg
                                    border.width: 1
                                    border.color: active ? edgeCol : "transparent"
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 12
                                        spacing: 12

                                        Text {
                                            text: modelData.icon
                                            color: spRow.active ? spRow.icoCol : (modelData.danger ? "#ef4444" : "#d8d3ca")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 17
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.label
                                            color: spRow.active ? spRow.txtCol : "#e4e0d8"
                                            font.family: "Inter"
                                            font.pixelSize: 13
                                            font.bold: spRow.active
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 22
                                            Layout.preferredHeight: 22
                                            radius: 5
                                            color: spRow.active ? "#24000000" : "#14FFFFFF"

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.keyLabel
                                                color: spRow.active ? spRow.icoCol : "#8a857d"
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 10
                                                font.bold: true
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: pm.focusedIdx = index
                                        onClicked: pm.runAction(index)
                                    }
                                }
                            }
                        }
                    }
                }

                // ── STYLE 07: STRIP (Full-Width Cinematic Letterbox Command Ribbon) ──
                Rectangle {
                    visible: pm.activeStyle === "strip"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 128
                    color: pm.bgColor

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: pm.borderColor
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: pm.borderColor
                    }

                    MouseArea { anchors.fill: parent }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 60
                        anchors.rightMargin: 60
                        spacing: 0

                        Repeater {
                            model: pm.actions

                            delegate: Rectangle {
                                id: stCol
                                readonly property bool active: index === pm.focusedIdx
                                readonly property color hiCol: modelData.danger ? "#dc2626" : pm.accentColor

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: active ? (modelData.danger ? "#26dc2626" : "#16FFFFFF") : "transparent"
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Rectangle {
                                    visible: index > 0
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.topMargin: 24
                                    anchors.bottomMargin: 24
                                    width: 1
                                    color: "#16FFFFFF"
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.icon
                                        color: stCol.active ? stCol.hiCol : (modelData.danger ? "#ef4444" : "#b8b3aa")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: stCol.active ? 28 : 24
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label.toUpperCase()
                                        color: stCol.active ? "#f4f1ea" : "#7e7971"
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.bold: stCol.active
                                        font.letterSpacing: 2
                                    }
                                }

                                // Accent sweep bar at bottom
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: stCol.active ? Math.round(parent.width * 0.65) : 0
                                    height: 3
                                    radius: 1
                                    color: stCol.hiCol
                                    Behavior on width { NumberAnimation { duration: 170; easing.type: Easing.OutExpo } }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: pm.focusedIdx = index
                                    onClicked: pm.runAction(index)
                                }
                            }
                        }
                    }
                }

                // ── STYLE 08: PALETTE (Centered Command Sheet with Hints & Keycaps) ──
                Rectangle {
                    id: paletteBox
                    visible: pm.activeStyle === "palette"
                    anchors.centerIn: parent
                    width: 416
                    height: palCol.implicitHeight + 28
                    radius: pm.cardRadius
                    color: pm.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    scale: 0.94

                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: parent.radius
                        anchors.rightMargin: parent.radius
                        height: 1
                        color: "#18FFFFFF"
                    }

                    MouseArea { anchors.fill: parent }

                    Column {
                        id: palCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 14
                        spacing: 6

                        // Quiet header bar
                        RowLayout {
                            width: parent.width
                            height: 28

                            Text {
                                Layout.leftMargin: 6
                                text: "Session"
                                color: "#f4f1ea"
                                font.family: "Inter"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                Layout.rightMargin: 6
                                text: pm.formattedNow()
                                color: "#8a857d"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#16FFFFFF"
                        }

                        Item { width: 1; height: 2 }

                        Repeater {
                            model: pm.actions

                            delegate: Rectangle {
                                id: palRow
                                required property var modelData
                                required property int index
                                readonly property bool active: index === pm.focusedIdx
                                readonly property color fillCol: modelData.danger
                                    ? Qt.rgba(0.86, 0.15, 0.15, 0.22)
                                    : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.16)
                                readonly property color edgeCol: modelData.danger
                                    ? Qt.rgba(0.94, 0.27, 0.27, 0.65)
                                    : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.52)
                                readonly property color icoCol: modelData.danger ? "#f87171" : pm.accentColor

                                width: palCol.width
                                height: 48
                                radius: Math.max(pm.panelRadius - 4, 10)
                                color: active ? fillCol : "transparent"
                                border.width: 1
                                border.color: active ? edgeCol : "transparent"

                                Behavior on color { ColorAnimation { duration: 130 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 12
                                    spacing: 12

                                    // Icon squircle
                                    Rectangle {
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: 8
                                        color: palRow.active
                                            ? (palRow.modelData.danger ? "#2Eef4444" : Qt.rgba(pm.accentColor.r, pm.accentColor.g, pm.accentColor.b, 0.22))
                                            : "#12FFFFFF"

                                        Text {
                                            anchors.centerIn: parent
                                            text: palRow.modelData.icon
                                            color: palRow.active ? palRow.icoCol : (palRow.modelData.danger ? "#ef4444" : "#d8d3ca")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 16
                                        }
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: palRow.modelData.label
                                            color: palRow.active ? "#f5f2eb" : "#dcd8cf"
                                            font.family: "Inter"
                                            font.pixelSize: 13
                                            font.weight: palRow.active ? Font.DemiBold : Font.Medium
                                        }

                                        Text {
                                            text: palRow.modelData.hint
                                            color: palRow.active ? "#b4afa6" : "#76726b"
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 6
                                        color: palRow.active ? "#26000000" : "#12FFFFFF"
                                        border.width: 1
                                        border.color: palRow.active ? palRow.edgeCol : "#16FFFFFF"

                                        Text {
                                            anchors.centerIn: parent
                                            text: palRow.modelData.keyLabel
                                            color: palRow.active ? palRow.icoCol : "#8a857d"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: pm.focusedIdx = palRow.index
                                    onClicked: pm.runAction(palRow.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
