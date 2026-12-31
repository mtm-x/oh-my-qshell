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
    property color fgPrimary: "#f2efe9"
    property color fgMuted: "#7d7973"
    property color bgColor: "#F4040406"
    property color cardBg: "#FF070709"
    property color borderColor: "#1AFFFFFF"
    property int panelRadius: 10

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int innerRadius: isSumi ? 2 : 6
    readonly property color surfaceBase: "#F4040406"
    readonly property color tileIdle: "#FF070709"
    readonly property color dangerColor: "#ef4444"

    property bool open: false
    property int focusedIdx: 0
    property int confirmIdx: -1
    property string activeStyle: "palette" // palette | bento | strip

    readonly property var styleCatalog: [
        { id: "palette", name: "Palette" },
        { id: "bento",   name: "Grid" },
        { id: "strip",   name: "Strip" }
    ]

    function normalizeStyle(raw) {
        var s = (raw || "").trim();
        if (s === "palette" || s === "rail" || s === "split") return "palette";
        if (s === "bento" || s === "radial") return "bento";
        if (s === "strip" || s === "capsule" || s === "classic") return "strip";
        return "palette";
    }

    SystemClock {
        id: pmClock
        enabled: pm.open
        precision: SystemClock.Minutes
    }

    readonly property string formattedNow: {
        var d = pmClock.date || new Date();
        var hh = (d.getHours() < 10 ? "0" : "") + d.getHours();
        var mm = (d.getMinutes() < 10 ? "0" : "") + d.getMinutes();
        return hh + ":" + mm;
    }

    readonly property var actions: [
        { id: "lock",      label: "Lock",      hint: "Lock current session",  keyLabel: "L", icon: "󰌾", key: Qt.Key_L, confirm: false, danger: false, cmd: "pidof hyprlock || hyprlock" },
        { id: "suspend",   label: "Sleep",     hint: "Suspend to RAM",        keyLabel: "S", icon: "󰤄", key: Qt.Key_S, confirm: false, danger: false, cmd: "systemctl suspend" },
        { id: "hibernate", label: "Hibernate", hint: "Suspend to disk",       keyLabel: "H", icon: "󰒲", key: Qt.Key_H, confirm: false, danger: false, cmd: "systemctl hibernate" },
        { id: "logout",    label: "Logout",    hint: "Exit Hyprland session", keyLabel: "E", icon: "󰍃", key: Qt.Key_E, confirm: true,  danger: false, cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; hyprctl eval 'hl.dispatch(hl.dsp.exit())'" },
        { id: "reboot",    label: "Reboot",    hint: "Restart system",        keyLabel: "R", icon: "󰜉", key: Qt.Key_R, confirm: true,  danger: true,  cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; systemctl reboot" },
        { id: "shutdown",  label: "Power",     hint: "Shut down machine",     keyLabel: "P", icon: "󰐥", key: Qt.Key_P, confirm: true,  danger: true,  cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; systemctl poweroff" }
    ]

    Process {
        id: initStyleProc
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/power_style\" 2>/dev/null || echo palette"]
        stdout: SplitParser {
            onRead: function(line) {
                var s = line.trim();
                if (s !== "") pm.activeStyle = pm.normalizeStyle(s);
            }
        }
    }

    Process {
        id: saveStyleProc
        running: false
    }

    function setStyleById(styleId) {
        var norm = pm.normalizeStyle(styleId);
        pm.activeStyle = norm;
        saveStyleProc.running = false;
        saveStyleProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/power_style\"",
            "sh", norm
        ];
        saveStyleProc.running = true;
    }

    function stepStyle(delta) {
        var idx = 0;
        for (var i = 0; i < pm.styleCatalog.length; i++) {
            if (pm.styleCatalog[i].id === pm.activeStyle) { idx = i; break; }
        }
        pm.setStyleById(pm.styleCatalog[(idx + delta + pm.styleCatalog.length) % pm.styleCatalog.length].id);
    }

    function setFocus(idx) {
        pm.focusedIdx = idx;
        if (pm.confirmIdx !== idx) pm.confirmIdx = -1;
    }

    function toggle() {
        if (pm.open) {
            pm.close();
            return;
        }
        pm.focusedIdx = 0;
        pm.confirmIdx = -1;
        pm.open = true;
    }

    function close() {
        pm.confirmIdx = -1;
        pm.open = false;
    }

    // Two-step confirm for destructive actions (Logout / Reboot / Power)
    function triggerAction(idx) {
        if (idx < 0 || idx >= pm.actions.length) return;
        var act = pm.actions[idx];
        if (act.confirm && pm.confirmIdx !== idx) {
            pm.focusedIdx = idx;
            pm.confirmIdx = idx;
            return;
        }
        pm.confirmIdx = -1;
        pm.open = false;
        execProc.running = false;
        execProc.command = ["sh", "-c", act.cmd];
        execProc.running = true;
    }

    Process {
        id: execProc
        running: false
    }

    LazyLoader {
        active: pm.open

        PanelWindow {
            id: pmWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-power"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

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
                    stage.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: {
                    if (pm.confirmIdx !== -1) pm.confirmIdx = -1;
                    else pm.close();
                }
                Keys.onLeftPressed: pm.setFocus((pm.focusedIdx + pm.actions.length - 1) % pm.actions.length)
                Keys.onRightPressed: pm.setFocus((pm.focusedIdx + 1) % pm.actions.length)
                Keys.onUpPressed: {
                    if (pm.activeStyle === "bento") pm.setFocus((pm.focusedIdx + 3) % 6);
                    else pm.setFocus((pm.focusedIdx + pm.actions.length - 1) % pm.actions.length);
                }
                Keys.onDownPressed: {
                    if (pm.activeStyle === "bento") pm.setFocus((pm.focusedIdx + 3) % 6);
                    else pm.setFocus((pm.focusedIdx + 1) % pm.actions.length);
                }
                Keys.onTabPressed: pm.setFocus((pm.focusedIdx + 1) % pm.actions.length)
                Keys.onBacktabPressed: pm.setFocus((pm.focusedIdx + pm.actions.length - 1) % pm.actions.length)
                Keys.onReturnPressed: pm.triggerAction(pm.focusedIdx)
                Keys.onEnterPressed: pm.triggerAction(pm.focusedIdx)
                Keys.onPressed: function(ev) {
                    if (ev.isAutoRepeat) { ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Space) { pm.triggerAction(pm.focusedIdx); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Q) { pm.close(); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_J) {
                        pm.setFocus((pm.activeStyle === "bento") ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 1) % 6));
                        ev.accepted = true; return;
                    }
                    if (ev.key === Qt.Key_K) {
                        pm.setFocus((pm.activeStyle === "bento") ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 5) % 6));
                        ev.accepted = true; return;
                    }
                    if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_6) {
                        pm.setFocus(ev.key - Qt.Key_1);
                        ev.accepted = true; return;
                    }
                    for (var i = 0; i < pm.actions.length; i++) {
                        if (ev.key === pm.actions[i].key) {
                            pm.triggerAction(i);
                            ev.accepted = true;
                            return;
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#72040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: pm.close()
                    }
                }

                // Only the active style is instantiated
                Loader {
                    id: styleLoader
                    anchors.centerIn: parent
                    sourceComponent: {
                        if (pm.activeStyle === "bento") return bentoComp;
                        if (pm.activeStyle === "strip") return stripComp;
                        return paletteComp;
                    }
                }

                // ── 1. PALETTE (Editorial Command List) ──
                Component {
                    id: paletteComp
                    Rectangle {
                        width: 360
                        height: palCol.implicitHeight + 28
                        radius: pm.cardRadius
                        color: pm.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            id: palCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 4
                                Layout.rightMargin: 4
                                Layout.bottomMargin: 4

                                Text {
                                    text: "Power"
                                    color: pm.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: pm.formattedNow
                                    color: pm.fgMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: "#14FFFFFF"
                            }

                            Repeater {
                                model: pm.actions

                                delegate: Rectangle {
                                    id: palRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: index === pm.focusedIdx
                                    readonly property bool armed: index === pm.confirmIdx
                                    readonly property color sig: (armed || (sel && modelData.danger)) ? pm.dangerColor : pm.accentColor

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    radius: pm.innerRadius
                                    color: armed ? "#22ef4444" : (sel ? "#10FFFFFF" : (palMa.containsMouse ? "#08FFFFFF" : "transparent"))

                                    Rectangle {
                                        visible: palRow.sel || palRow.armed
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 8
                                        anchors.bottomMargin: 8
                                        width: 2
                                        radius: 1
                                        color: palRow.sig
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Text {
                                            Layout.preferredWidth: 18
                                            horizontalAlignment: Text.AlignHCenter
                                            text: palRow.modelData.icon
                                            color: (palRow.sel || palRow.armed) ? palRow.sig : pm.fgMuted
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 15
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: palRow.armed ? ("Confirm " + palRow.modelData.label + "?") : palRow.modelData.label
                                                color: palRow.armed ? pm.dangerColor : ((palRow.sel || palMa.containsMouse) ? pm.fgPrimary : "#b6b2aa")
                                                font.family: "Inter"
                                                font.pixelSize: 13
                                                font.weight: (palRow.sel || palRow.armed) ? Font.DemiBold : Font.Normal
                                            }

                                            Text {
                                                text: palRow.armed ? ("Press Enter or " + palRow.modelData.keyLabel + " again") : palRow.modelData.hint
                                                color: palRow.armed ? "#e5a0a0" : pm.fgMuted
                                                font.family: "Inter"
                                                font.pixelSize: 10
                                            }
                                        }

                                        Text {
                                            text: palRow.modelData.keyLabel
                                            color: (palRow.sel || palRow.armed) ? palRow.sig : "#5a5652"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: palMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pm.triggerAction(palRow.index)
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 2. GRID (3×2 Architectural Bento) ──
                Component {
                    id: bentoComp
                    Rectangle {
                        width: 468
                        height: bentoCol.implicitHeight + 28
                        radius: pm.cardRadius
                        color: pm.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            id: bentoCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: pm.confirmIdx >= 0
                                        ? ("Confirm " + pm.actions[pm.confirmIdx].label + "? Press Enter or click again")
                                        : "Power"
                                    color: pm.confirmIdx >= 0 ? pm.dangerColor : pm.fgPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: pm.formattedNow
                                    color: pm.fgMuted
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: 3
                                rowSpacing: 8
                                columnSpacing: 8

                                Repeater {
                                    model: pm.actions

                                    delegate: Rectangle {
                                        id: bTile
                                        required property var modelData
                                        required property int index
                                        readonly property bool sel: index === pm.focusedIdx
                                        readonly property bool armed: index === pm.confirmIdx
                                        readonly property color sig: (armed || (sel && modelData.danger)) ? pm.dangerColor : pm.accentColor

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 92
                                        radius: pm.innerRadius
                                        color: armed ? "#22ef4444" : (sel ? "#12FFFFFF" : (bMa.containsMouse ? "#08FFFFFF" : pm.tileIdle))
                                        border.width: 1
                                        border.color: (sel || armed) ? sig : "#16FFFFFF"

                                        Text {
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.margins: 8
                                            text: bTile.modelData.keyLabel
                                            color: (bTile.sel || bTile.armed) ? bTile.sig : "#5a5652"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }

                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 6

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: bTile.modelData.icon
                                                color: (bTile.sel || bTile.armed) ? bTile.sig : pm.fgPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 22
                                            }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: bTile.armed ? "Confirm?" : bTile.modelData.label
                                                color: bTile.armed ? pm.dangerColor : ((bTile.sel || bMa.containsMouse) ? pm.fgPrimary : pm.fgMuted)
                                                font.family: "Inter"
                                                font.pixelSize: 12
                                                font.weight: (bTile.sel || bTile.armed) ? Font.DemiBold : Font.Normal
                                            }
                                        }

                                        MouseArea {
                                            id: bMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: pm.triggerAction(bTile.index)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── 3. STRIP (Compact Horizontal Dock) ──
                Component {
                    id: stripComp
                    Rectangle {
                        width: stripCol.implicitWidth + 24
                        height: stripCol.implicitHeight + 24
                        radius: pm.cardRadius
                        color: pm.surfaceBase
                        border.width: 1
                        border.color: "#1AFFFFFF"

                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            id: stripCol
                            anchors.centerIn: parent
                            spacing: 8

                            Row {
                                spacing: 6

                                Repeater {
                                    model: pm.actions

                                    delegate: Rectangle {
                                        id: sTile
                                        required property var modelData
                                        required property int index
                                        readonly property bool sel: index === pm.focusedIdx
                                        readonly property bool armed: index === pm.confirmIdx
                                        readonly property color sig: (armed || (sel && modelData.danger)) ? pm.dangerColor : pm.accentColor

                                        width: 82
                                        height: 76
                                        radius: pm.innerRadius
                                        color: armed ? "#22ef4444" : (sel ? "#12FFFFFF" : (sMa.containsMouse ? "#08FFFFFF" : pm.tileIdle))
                                        border.width: 1
                                        border.color: (sel || armed) ? sig : "#16FFFFFF"

                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 5

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: sTile.modelData.icon
                                                color: (sTile.sel || sTile.armed) ? sTile.sig : pm.fgPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 20
                                            }

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: sTile.armed ? "Confirm?" : sTile.modelData.label
                                                color: sTile.armed ? pm.dangerColor : ((sTile.sel || sMa.containsMouse) ? pm.fgPrimary : pm.fgMuted)
                                                font.family: "Inter"
                                                font.pixelSize: 11
                                                font.weight: (sTile.sel || sTile.armed) ? Font.DemiBold : Font.Normal
                                            }
                                        }

                                        MouseArea {
                                            id: sMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: pm.triggerAction(sTile.index)
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: pm.confirmIdx >= 0
                                Layout.alignment: Qt.AlignHCenter
                                text: pm.confirmIdx >= 0 ? ("Press Enter or " + pm.actions[pm.confirmIdx].keyLabel + " again to " + pm.actions[pm.confirmIdx].label.toLowerCase()) : ""
                                color: pm.dangerColor
                                font.family: "Inter"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                }
            }
        }
    }
}
