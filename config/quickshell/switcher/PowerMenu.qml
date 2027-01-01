import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: pm

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color accentAlt: "#991b1b"
    property color accentAura: "#38dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#86827b"
    property color bgColor: "#F208080B"
    property color cardBg: "#FF0E0E12"
    property color borderColor: "#16FFFFFF"
    property int panelRadius: 12

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color surfaceBase: tokens ? tokens.surfaceModal : "#E0050507"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

    property bool open: false
    property int focusedIdx: 0
    property int confirmIdx: -1
    property string activeStyle: "palette" // palette | bento | strip | type

    readonly property var styleCatalog: [
        { id: "palette", name: "Palette" },
        { id: "bento",   name: "Grid" },
        { id: "strip",   name: "Strip" },
        { id: "type",    name: "Type" }
    ]

    function normalizeStyle(raw) {
        var s = (raw || "").trim();
        if (s === "palette" || s === "rail" || s === "split") return "palette";
        if (s === "bento" || s === "radial") return "bento";
        if (s === "strip" || s === "capsule" || s === "classic") return "strip";
        if (s === "type") return "type";
        return "palette";
    }

    readonly property var actions: [
        { id: "lock",      label: "Lock",      keyLabel: "L", icon: "󰌾", key: Qt.Key_L, confirm: false, danger: false, cmd: "pidof hyprlock || hyprlock" },
        { id: "suspend",   label: "Sleep",     keyLabel: "S", icon: "󰤄", key: Qt.Key_S, confirm: false, danger: false, cmd: "systemctl suspend" },
        { id: "hibernate", label: "Hibernate", keyLabel: "H", icon: "󰒲", key: Qt.Key_H, confirm: false, danger: false, cmd: "systemctl hibernate" },
        { id: "logout",    label: "Logout",    keyLabel: "E", icon: "󰍃", key: Qt.Key_E, confirm: true,  danger: false, cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; hyprctl eval 'hl.dispatch(hl.dsp.exit())'" },
        { id: "reboot",    label: "Reboot",    keyLabel: "R", icon: "󰜉", key: Qt.Key_R, confirm: true,  danger: true,  cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; systemctl reboot" },
        { id: "shutdown",  label: "Power",     keyLabel: "P", icon: "󰐥", key: Qt.Key_P, confirm: true,  danger: true,  cmd: "systemctl --user is-enabled --quiet session-shutdown-guard.service && timeout 4 python3 \"$HOME/.config/personal_scripts/session-manager.py\" save --kind shutdown >/dev/null 2>&1; systemctl poweroff" }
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

    Process { id: saveStyleProc; running: false }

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

    function setFocus(idx) {
        pm.focusedIdx = idx;
        if (pm.confirmIdx !== idx) pm.confirmIdx = -1;
    }

    function toggle() {
        if (pm.open) { pm.close(); return; }
        pm.focusedIdx = 0;
        pm.confirmIdx = -1;
        pm.open = true;
    }

    function close() {
        pm.confirmIdx = -1;
        pm.open = false;
    }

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

    Process { id: execProc; running: false }

    LazyLoader {
        active: pm.open

        PanelWindow {
            id: pmWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-power"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors { top: true; bottom: true; left: true; right: true }

            Item {
                id: stage
                anchors.fill: parent
                focus: true
                opacity: 0

                Component.onCompleted: {
                    opacity = 1;
                    stage.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: {
                    if (pm.confirmIdx !== -1) pm.confirmIdx = -1;
                    else pm.close();
                }
                Keys.onLeftPressed: pm.setFocus((pm.focusedIdx + pm.actions.length - 1) % pm.actions.length)
                Keys.onRightPressed: pm.setFocus((pm.focusedIdx + 1) % pm.actions.length)
                Keys.onUpPressed: pm.setFocus(pm.activeStyle === "bento" ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 5) % 6))
                Keys.onDownPressed: pm.setFocus(pm.activeStyle === "bento" ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 1) % 6))
                Keys.onTabPressed: pm.setFocus((pm.focusedIdx + 1) % pm.actions.length)
                Keys.onBacktabPressed: pm.setFocus((pm.focusedIdx + pm.actions.length - 1) % pm.actions.length)
                Keys.onReturnPressed: pm.triggerAction(pm.focusedIdx)
                Keys.onEnterPressed: pm.triggerAction(pm.focusedIdx)
                Keys.onPressed: function(ev) {
                    if (ev.isAutoRepeat) { ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Space) { pm.triggerAction(pm.focusedIdx); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_Q) { pm.close(); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_J) { pm.setFocus(pm.activeStyle === "bento" ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 1) % 6)); ev.accepted = true; return; }
                    if (ev.key === Qt.Key_K) { pm.setFocus(pm.activeStyle === "bento" ? ((pm.focusedIdx + 3) % 6) : ((pm.focusedIdx + 5) % 6)); ev.accepted = true; return; }
                    if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_6) { pm.setFocus(ev.key - Qt.Key_1); ev.accepted = true; return; }
                    for (var i = 0; i < pm.actions.length; i++) {
                        if (ev.key === pm.actions[i].key) { pm.triggerAction(i); ev.accepted = true; return; }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#A6040406"
                    MouseArea { anchors.fill: parent; onClicked: pm.close() }
                }

                Loader {
                    anchors.centerIn: parent
                    sourceComponent: {
                        if (pm.activeStyle === "bento") return bentoComp;
                        if (pm.activeStyle === "strip") return stripComp;
                        if (pm.activeStyle === "type") return typeComp;
                        return paletteComp;
                    }
                }

                // ── 1. PALETTE (Spacious Minimal List) ──
                Component {
                    id: paletteComp
                    Rectangle {
                        width: 296
                        height: palCol.implicitHeight + 20
                        radius: pm.cardRadius
                        color: pm.surfaceBase
                        border.width: 1
                        border.color: "#16FFFFFF"

                        MouseArea { anchors.fill: parent }

                        ColumnLayout {
                            id: palCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 2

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
                                    Layout.preferredHeight: 44
                                    radius: pm.innerRadius
                                    color: armed ? "#2Eef4444" : (sel ? "#16FFFFFF" : (palMa.containsMouse ? "#0BFFFFFF" : "transparent"))
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 14
                                        anchors.rightMargin: 14
                                        spacing: 12

                                        Text {
                                            Layout.preferredWidth: 20
                                            horizontalAlignment: Text.AlignHCenter
                                            text: palRow.modelData.icon
                                            color: (palRow.sel || palRow.armed) ? palRow.sig : (palRow.modelData.danger ? "#b87070" : pm.fgMuted)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 17
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: palRow.armed ? ("Confirm " + palRow.modelData.label) : palRow.modelData.label
                                            color: palRow.armed ? "#fca5a5" : ((palRow.sel || palMa.containsMouse) ? pm.fgPrimary : "#c6c1b8")
                                            font.family: "Inter"
                                            font.pixelSize: 14
                                            font.weight: (palRow.sel || palRow.armed) ? Font.DemiBold : Font.Medium
                                        }

                                        Text {
                                            text: palRow.modelData.keyLabel
                                            color: palRow.armed ? "#fca5a5" : (palRow.sel ? "#B0FFFFFF" : "#80FFFFFF")
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 12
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

                // ── 2. GRID (3×2 Clean Tonal Tiles) ──
                Component {
                    id: bentoComp
                    Rectangle {
                        width: 448
                        height: bentoGrid.implicitHeight + 28
                        radius: pm.cardRadius
                        color: pm.surfaceBase
                        border.width: 1
                        border.color: "#16FFFFFF"

                        MouseArea { anchors.fill: parent }

                        GridLayout {
                            id: bentoGrid
                            anchors.fill: parent
                            anchors.margins: 14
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
                                    Layout.preferredHeight: 100
                                    radius: pm.innerRadius
                                    color: armed ? "#2Eef4444" : (sel ? "#18FFFFFF" : (bMa.containsMouse ? "#0EFFFFFF" : "#08FFFFFF"))
                                    scale: bMa.pressed ? 0.96 : 1.0
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                                    Behavior on scale { NumberAnimation { duration: Motion.fast } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 8

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: bTile.modelData.icon
                                            color: (bTile.sel || bTile.armed) ? bTile.sig : (bTile.modelData.danger ? "#c87a7a" : pm.fgPrimary)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 24
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: bTile.armed ? "Confirm" : bTile.modelData.label
                                            color: bTile.armed ? "#fca5a5" : ((bTile.sel || bMa.containsMouse) ? pm.fgPrimary : pm.fgMuted)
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

                // ── 3. STRIP (Floating Horizontal Dock) ──
                Component {
                    id: stripComp
                    Rectangle {
                        width: stripRow.implicitWidth + 20
                        height: 92
                        radius: pm.cardRadius
                        color: pm.surfaceBase
                        border.width: 1
                        border.color: "#16FFFFFF"

                        MouseArea { anchors.fill: parent }

                        Row {
                            id: stripRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: pm.actions

                                delegate: Rectangle {
                                    id: sTile
                                    required property var modelData
                                    required property int index
                                    readonly property bool sel: index === pm.focusedIdx
                                    readonly property bool armed: index === pm.confirmIdx
                                    readonly property color sig: (armed || (sel && modelData.danger)) ? pm.dangerColor : pm.accentColor

                                    width: 84
                                    height: 74
                                    radius: pm.innerRadius
                                    color: armed ? "#2Eef4444" : (sel ? "#18FFFFFF" : (sMa.containsMouse ? "#0DFFFFFF" : "transparent"))
                                    scale: sMa.pressed ? 0.95 : 1.0
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                                    Behavior on scale { NumberAnimation { duration: Motion.fast } }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: sTile.modelData.icon
                                            color: (sTile.sel || sTile.armed) ? sTile.sig : (sTile.modelData.danger ? "#c87a7a" : pm.fgPrimary)
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 24
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: sTile.armed ? "Confirm" : sTile.modelData.label
                                            color: sTile.armed ? "#fca5a5" : ((sTile.sel || sMa.containsMouse) ? pm.fgPrimary : pm.fgMuted)
                                            font.family: "Inter"
                                            font.pixelSize: 12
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
                    }
                }

                // ── 4. TYPE (Large Words, No Box) ──
                Component {
                    id: typeComp
                    Column {
                        Repeater {
                            model: pm.actions

                            delegate: Item {
                                id: tRow
                                required property var modelData
                                required property int index
                                readonly property bool sel: index === pm.focusedIdx
                                readonly property bool armed: index === pm.confirmIdx
                                width: 340
                                height: 64

                                Text {
                                    anchors.right: tWord.left
                                    anchors.rightMargin: 20
                                    anchors.baseline: tWord.baseline
                                    text: tRow.modelData.keyLabel
                                    color: tRow.sel ? (tRow.modelData.danger ? pm.dangerColor : pm.accentColor) : "#80FFFFFF"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 14
                                }

                                Text {
                                    id: tWord
                                    x: 48
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tRow.modelData.label + (tRow.armed ? "?" : "")
                                    color: tRow.armed ? pm.dangerColor : (tRow.sel ? pm.fgPrimary : (tMa.containsMouse ? "#B0FFFFFF" : "#66FFFFFF"))
                                    font.family: "Inter"
                                    font.pixelSize: 46
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: -1
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                                }

                                MouseArea {
                                    id: tMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: pm.triggerAction(tRow.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
