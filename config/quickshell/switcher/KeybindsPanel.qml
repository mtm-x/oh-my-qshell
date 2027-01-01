import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: kb

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#f4f1ea"
    property color fgOnAccent: "#09090b"
    property color bgColor: "#EC0A0A0D"
    property color borderColor: "#1EFFFFFF"

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color oledSurface: tokens ? tokens.surfaceModal : "#E0050507"

    property bool open: false
    property string query: ""
    property var allBinds: []

    readonly property var categories: ["Desktop", "Apps", "Windows", "Workspaces", "Media & capture"]

    readonly property int rowH: 28

    // Groups packed into 3 columns; each goes to the shortest column so far
    readonly property var columns: {
        var q = kb.query.trim().toLowerCase();
        var cols = [[], [], []];
        var used = [0, 0, 0];
        var groups = kb.categories.map(function(c) {
            return { title: c, rows: kb.allBinds.filter(function(b) {
                return b.category === c && (q === "" || (b.combos.join(" ").replace(/\|/g, " ") + " " + b.desc + " " + c).toLowerCase().indexOf(q) !== -1);
            }) };
        }).filter(function(g) { return g.rows.length > 0; });
        groups.sort(function(a, b) { return b.rows.length - a.rows.length; });
        for (var i = 0; i < groups.length; i++) {
            var c = used.indexOf(Math.min(used[0], used[1], used[2]));
            cols[c].push(groups[i]);
            used[c] += groups[i].rows.length + 2;
        }
        return cols;
    }

    function toggle() {
        if (kb.open) {
            kb.open = false;
            return;
        }
        kb.query = "";
        kb.loadBinds();
        kb.open = true;
    }

    function close() {
        kb.open = false;
    }

    function loadBinds() {
        bindsProc.running = false;
        bindsProc.running = true;
    }

    function formatKeyName(k) {
        var map = {
            "slash": "/",
            "question": "?",
            "comma": ",",
            "period": ".",
            "bracketleft": "[",
            "bracketright": "]",
            "Return": "Enter",
            "Escape": "Esc",
            "Delete": "Del",
            "BackSpace": "Bksp",
            "Left": "←",
            "Right": "→",
            "Up": "↑",
            "Down": "↓",
            "Print": "PrtSc",
            "TAB": "Tab",
            "grave": "`",
            "equal": "=",
            "XF86Calculator": "Calc key",
            "mouse:272": "left drag",
            "mouse:273": "right drag",
            "mouse_down": "scroll ↓",
            "mouse_up": "scroll ↑",
            "XF86AudioRaiseVolume": "Vol +",
            "XF86AudioLowerVolume": "Vol −",
            "XF86AudioMute": "Mute",
            "XF86AudioMicMute": "Mic mute",
            "XF86MonBrightnessUp": "Bright +",
            "XF86MonBrightnessDown": "Bright −",
            "XF86AudioPlay": "Play",
            "XF86AudioPause": "Pause",
            "XF86AudioNext": "Next",
            "XF86AudioPrev": "Prev"
        };
        return map[k] || k;
    }

    function modChips(mask) {
        var chips = [];
        if ((mask & 64) !== 0) chips.push("Super");
        if ((mask & 4) !== 0) chips.push("Ctrl");
        if ((mask & 8) !== 0) chips.push("Alt");
        if ((mask & 1) !== 0) chips.push("Shift");
        return chips;
    }

    function categorize(d) {
        d = d.toLowerCase();
        if (/workspace|scratchpad/.test(d)) return "Workspaces";
        if (/volume|mute|brightness|media|track|snip|capture|color picker/.test(d)) return "Media & capture";
        if (/switcher|theme|bar |notification|launcher|lock screen|power|wallpaper|keybind|profile|exit hyprland|session|caffeine|wi-fi|bluetooth|clipboard/.test(d)) return "Desktop";
        if (/focus hub|focus or launch|focus \/|pomodoro/.test(d)) return "Apps";
        if (/window|focus|resize|floating$|fullscreen|group|split/.test(d)) return "Windows";
        return "Apps";
    }

    // "Super Shift" quiet, the key itself bright
    function comboText(combos) {
        return combos.map(function(c) {
            var p = c.split("|");
            var key = p.pop().replace(/&/g, "&amp;").replace(/</g, "&lt;");
            return (p.length ? "<font color='#7c766d'>" + p.join(" ") + "</font> " : "") + "<b>" + key + "</b>";
        }).join("<font color='#7c766d'>  ·  </font>");
    }

    function parseBinds(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            var arr = JSON.parse(raw);
            var list = [];
            var byDesc = {};
            for (var i = 0; i < arr.length; i++) {
                var b = arr[i];
                if (!b || (b.submap && b.submap !== "")) continue;
                var desc = (b.description || "").trim();
                if (desc === "") continue;
                // Same action under two names
                desc = ({ "Media next": "Next track", "Media previous": "Previous track", "Media play/pause": "Play/pause media" })[desc] || desc;
                var key = kb.formatKeyName(String(b.key || ""));

                // Workspaces 1–10 and the four arrow directions become one row each
                if (/orkspace \d+$/.test(desc)) {
                    desc = desc.replace(/^Workspace \d+$/, "Go to workspace 1–10").replace(/workspace \d+$/, "workspace 1–10");
                    key = "1…0";
                } else if (/ (left|right|up|down)$/.test(desc) && /^[←→↑↓]$/.test(key)) {
                    desc = desc.replace(/ (left|right|up|down)$/, "");
                    if (desc === "Focus") desc = "Move focus";
                    key = "arrows";
                }

                var combo = kb.modChips(b.modmask || 0).concat([key]).join("|");
                var row = byDesc[desc];
                if (!row) {
                    row = byDesc[desc] = { desc: desc, combos: [], category: kb.categorize(desc) };
                    list.push(row);
                }
                // Same action on several keys: one row, at most two shown
                if (row.combos.length < 2 && row.combos.indexOf(combo) === -1 && !(row.combos.length === 1 && b.modmask === 0 && key === "Pause")) row.combos.push(combo);
            }

            kb.allBinds = list;
        } catch (e) {}
    }

    Process {
        id: bindsProc
        running: false
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: kb.parseBinds(this.text)
        }
    }

    // Visual Keybindings Sheet (LazyLoaded = 0 KB idle RAM)
    LazyLoader {
        active: kb.open

        PanelWindow {
            id: kbWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-keybinds"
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
                id: kbStage
                anchors.fill: parent
                focus: true
                opacity: 0

                Component.onCompleted: {
                    opacity = 1;
                    kbCard.scale = 1.0;
                    kbSearch.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: kb.close()
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Slash && !kbSearch.activeFocus) {
                        kbSearch.forceActiveFocus();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Q && !kbSearch.activeFocus) {
                        kb.close();
                        ev.accepted = true;
                    } else if ((ev.key === Qt.Key_J || ev.key === Qt.Key_Down) && !kbSearch.activeFocus) {
                        kbGrid.contentY = Math.min(Math.max(0, kbGrid.contentHeight - kbGrid.height), kbGrid.contentY + kb.rowH * 3);
                        ev.accepted = true;
                    } else if ((ev.key === Qt.Key_K || ev.key === Qt.Key_Up) && !kbSearch.activeFocus) {
                        kbGrid.contentY = Math.max(0, kbGrid.contentY - kb.rowH * 3);
                        ev.accepted = true;
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#9E040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: kb.close()
                    }
                }

                Rectangle {
                    id: kbCard
                    anchors.centerIn: parent
                    width: Math.min(1320, kbWin.width - 48)
                    // Sized to whole rows, so nothing is cut in half
                    readonly property int fullRows: Math.ceil(sheet.fullHeight / kb.rowH)
                    readonly property int fitRows: Math.floor((kbWin.height - 180) / kb.rowH)
                    height: Math.min(fullRows, fitRows) * kb.rowH + 36 + 24 + 56
                    radius: kb.cardRadius
                    color: kb.oledSurface
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    clip: true
                    scale: 0.96

                    Behavior on scale { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo } }

                    MouseArea {
                        anchors.fill: parent
                        z: -1
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 28
                        spacing: 24

                        // Header: Title + Live Search + Close
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Text {
                                text: "Keybindings"
                                color: "#f4f1ea"
                                font.family: kb.uiFont
                                font.pixelSize: 17
                                font.bold: true
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: kb.innerRadius
                                color: "#10FFFFFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        text: "󰍉"
                                        color: "#82828a"
                                        font.family: kb.monoFont
                                        font.pixelSize: 14
                                    }

                                    TextInput {
                                        id: kbSearch
                                        Layout.fillWidth: true
                                        color: "#f4f1ea"
                                        selectionColor: kb.accentColor
                                        selectedTextColor: kb.fgOnAccent
                                        font.family: kb.uiFont
                                        font.pixelSize: 14
                                        clip: true
                                        selectByMouse: true
                                        onTextChanged: kb.query = text
                                        Keys.onEscapePressed: {
                                            if (text !== "") text = "";
                                            else kb.close();
                                        }
                                        Keys.onDownPressed: kbGrid.contentY = Math.min(Math.max(0, kbGrid.contentHeight - kbGrid.height), kbGrid.contentY + kb.rowH * 3)
                                        Keys.onUpPressed: kbGrid.contentY = Math.max(0, kbGrid.contentY - kb.rowH * 3)
                                        Keys.onPressed: function(ev) {
                                            if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_R) {
                                                kb.loadBinds();
                                                ev.accepted = true;
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: kbSearch.text === ""
                                            text: "Search"
                                            color: "#8a8378"
                                            font.family: kb.uiFont
                                            font.pixelSize: 14
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                radius: 9
                                color: kbCloseMa.containsMouse ? "#18FFFFFF" : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    color: kbCloseMa.containsMouse ? "#f4f1ea" : "#82828a"
                                    font.family: kb.uiFont
                                    font.pixelSize: 14
                                }

                                MouseArea {
                                    id: kbCloseMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: kb.close()
                                }
                            }
                        }

                        // One sheet: groups under headings, in three columns
                        Flickable {
                            id: kbGrid
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            contentHeight: sheet.height
                            boundsBehavior: Flickable.StopAtBounds

                            SlimScrollBar { target: kbGrid }

                            Row {
                                id: sheet
                                width: kbGrid.width - (height > kbGrid.height + 1 ? 16 : 0)
                                spacing: 48
                                // Keeps the card still while searching shrinks the list
                                property real fullHeight: 0
                                onHeightChanged: if (kb.query === "") fullHeight = height

                                Repeater {
                                    model: kb.columns

                                    delegate: Column {
                                        id: kbCol
                                        required property var modelData
                                        width: (sheet.width - sheet.spacing * 2) / 3
                                        spacing: kb.rowH

                                        Repeater {
                                            model: kbCol.modelData

                                            delegate: Column {
                                                id: kbGroup
                                                required property var modelData
                                                width: kbCol.width

                                                Text {
                                                    height: kb.rowH
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: kbGroup.modelData.title
                                                    color: kb.accentColor
                                                    font.family: kb.uiFont
                                                    font.pixelSize: 14
                                                    font.weight: Font.DemiBold
                                                }

                                                Repeater {
                                                    model: kbGroup.modelData.rows

                                                    delegate: RowLayout {
                                                        required property var modelData
                                                        width: kbGroup.width
                                                        height: kb.rowH
                                                        spacing: 12

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.desc
                                                            color: "#c6c1b8"
                                                            font.family: kb.uiFont
                                                            font.pixelSize: 14
                                                            elide: Text.ElideRight
                                                        }
                                                        Text {
                                                            textFormat: Text.StyledText
                                                            text: kb.comboText(modelData.combos)
                                                            color: "#f4f1ea"
                                                            font.family: kb.uiFont
                                                            font.pixelSize: 14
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
}
