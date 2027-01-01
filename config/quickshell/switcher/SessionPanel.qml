import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: sp

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#16FFFFFF"
    property int panelRadius: 10

    property bool open: false
    property var snapshots: []
    property int selectedIndex: 0
    readonly property var selectedSnap: (selectedIndex >= 0 && selectedIndex < snapshots.length) ? snapshots[selectedIndex] : null

    property bool replaceCurrent: false
    property bool confirmReplace: false
    property bool saveMode: false
    property string saveName: ""
    property string renameId: ""
    property string renameText: ""
    property string confirmDeleteId: ""

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string scriptPath: "$HOME/.config/personal_scripts/session-manager.py"

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color surfaceBg: tokens ? tokens.surfaceModal : "#E0050507"
    readonly property color scrimBg: tokens ? tokens.scrimBg : "#A2040406"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color fgPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color fgSecondary: tokens ? tokens.fgSecondary : "#b4aea4"
    readonly property color fgMuted: tokens ? tokens.fgMuted : "#7c766d"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

    function toggle() {
        if (sp.open) {
            close();
        } else {
            sp.saveMode = false;
            sp.saveName = "";
            sp.renameId = "";
            sp.confirmDeleteId = "";
            sp.confirmReplace = false;
            sp.open = true;
            refreshList();
        }
    }

    function openPanel() {
        if (!sp.open) toggle();
        else refreshList();
    }

    function close() {
        sp.open = false;
        sp.saveMode = false;
        sp.renameId = "";
        sp.confirmDeleteId = "";
        sp.confirmReplace = false;
    }

    function quickSave() {
        quickSaveProc.running = false;
        quickSaveProc.command = ["sh", "-c", "python3 " + sp.scriptPath + " save --kind manual --notify"];
        quickSaveProc.running = true;
    }

    function saveNow() {
        var nm = sp.saveName.trim();
        sp.saveMode = false;
        sp.saveName = "";
        actionProc.running = false;
        actionProc.command = [
            "sh", "-c",
            "python3 " + sp.scriptPath + " save --kind manual --notify --name \"$1\"",
            "sh", nm
        ];
        actionProc.running = true;
    }

    function restoreSnap(snap) {
        if (!snap) return;
        if (sp.replaceCurrent && !sp.confirmReplace) {
            sp.confirmReplace = true;
            confirmReplaceTimer.restart();
            return;
        }
        sp.confirmReplace = false;
        confirmReplaceTimer.stop();
        var flags = sp.replaceCurrent
            ? "--notify --skip-running --switch --save-first"
            : "--notify --skip-running";
        Quickshell.execDetached([
            "sh", "-c",
            "python3 " + sp.scriptPath + " restore \"$1\" " + flags,
            "sh", snap.id
        ]);
        sp.close();
    }

    function togglePin(snap) {
        if (!snap) return;
        actionProc.running = false;
        actionProc.command = ["sh", "-c", "python3 " + sp.scriptPath + " pin \"$1\" --toggle", "sh", snap.id];
        actionProc.running = true;
    }

    function commitRename() {
        var id = sp.renameId;
        var nm = sp.renameText.trim();
        sp.renameId = "";
        if (!id || nm === "") return;
        actionProc.running = false;
        actionProc.command = ["sh", "-c", "python3 " + sp.scriptPath + " rename \"$1\" \"$2\"", "sh", id, nm];
        actionProc.running = true;
    }

    function requestDelete(snap) {
        if (!snap) return;
        if (sp.confirmDeleteId !== snap.id) {
            sp.confirmDeleteId = snap.id;
            confirmDelTimer.restart();
            return;
        }
        sp.confirmDeleteId = "";
        confirmDelTimer.stop();
        actionProc.running = false;
        actionProc.command = ["sh", "-c", "python3 " + sp.scriptPath + " delete \"$1\"", "sh", snap.id];
        actionProc.running = true;
    }

    function snapSubtitle(snap) {
        if (!snap) return "";
        var parts = [];
        if (snap.display_time) parts.push(snap.display_time);
        var s = snap.summary || {};
        if (s.workspace_ids && s.workspace_ids.length > 0)
            parts.push(s.workspace_ids.length + " ws");
        var totalApps = (s.gui_count || 0) + (s.kitty_count || 0);
        if (totalApps > 0) parts.push(totalApps + (totalApps === 1 ? " window" : " windows"));
        return parts.join(" · ");
    }

    function snapApps(snap) {
        if (!snap || !snap.summary || !snap.summary.workspaces) return [];
        var seen = {};
        var out = [];
        var wsList = snap.summary.workspaces;
        for (var i = 0; i < wsList.length && out.length < 4; i++) {
            var w = wsList[i];
            if (w.kitty_count > 0 && !seen["kitty"]) {
                seen["kitty"] = true;
                out.push("kitty");
            }
            if (w.gui_apps) {
                for (var j = 0; j < w.gui_apps.length && out.length < 4; j++) {
                    var cls = String(w.gui_apps[j]);
                    if (!seen[cls]) {
                        seen[cls] = true;
                        out.push(cls);
                    }
                }
            }
        }
        return out;
    }

    function appIconUrl(appClass) {
        if (!appClass) return "";
        var norm = /^(kitty-ws-.+|kitty-session.*|floating-kitty)$/i.test(appClass) ? "kitty" : appClass;
        try {
            var entry = DesktopEntries.heuristicLookup(norm);
            if (entry && entry.icon) {
                var p = Quickshell.iconPath(entry.icon, true);
                if (p) return p;
            }
            return Quickshell.iconPath(String(norm).toLowerCase(), true) || "";
        } catch (e) {
            return "";
        }
    }

    property string _listBuf: ""
    function refreshList() {
        sp._listBuf = "";
        listProc.running = false;
        listProc.command = ["sh", "-c", "python3 " + sp.scriptPath + " list"];
        listProc.running = true;
    }

    Timer {
        id: confirmDelTimer
        interval: 2600
        repeat: false
        onTriggered: sp.confirmDeleteId = ""
    }

    Timer {
        id: confirmReplaceTimer
        interval: 3000
        repeat: false
        onTriggered: sp.confirmReplace = false
    }

    Process {
        id: listProc
        running: false
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { sp._listBuf += chunk; }
        }
        onExited: {
            try {
                var parsed = JSON.parse(sp._listBuf || "[]");
                sp.snapshots = Array.isArray(parsed) ? parsed : [];
            } catch (e) {
                sp.snapshots = [];
            }
            if (sp.selectedIndex >= sp.snapshots.length)
                sp.selectedIndex = Math.max(0, sp.snapshots.length - 1);
        }
    }

    Process { id: actionProc; running: false; onExited: sp.refreshList() }
    Process { id: quickSaveProc; running: false; onExited: if (sp.open) sp.refreshList() }

    LazyLoader {
        active: sp.open

        PanelWindow {
            id: sessionWin

            WlrLayershell.namespace: "quickshell-session"
            WlrLayershell.layer: WlrLayer.Overlay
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
                    card.scale = 1.0;
                    stage.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: {
                    if (sp.renameId !== "") { sp.renameId = ""; stage.forceActiveFocus(); }
                    else if (sp.saveMode) { sp.saveMode = false; sp.saveName = ""; stage.forceActiveFocus(); }
                    else sp.close();
                }

                Keys.onPressed: function(ev) {
                    if (sp.saveMode || sp.renameId !== "") return;
                    if (ev.key === Qt.Key_Q) {
                        sp.close();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Down || ev.key === Qt.Key_J) {
                        if (sp.snapshots.length > 0) {
                            sp.selectedIndex = (sp.selectedIndex + 1) % sp.snapshots.length;
                            sp.confirmReplace = false;
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_K) {
                        if (sp.snapshots.length > 0) {
                            sp.selectedIndex = (sp.selectedIndex + sp.snapshots.length - 1) % sp.snapshots.length;
                            sp.confirmReplace = false;
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        sp.restoreSnap(sp.selectedSnap);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_N) {
                        sp.saveMode = true;
                        sp.saveName = "";
                        saveInput.forceActiveFocus();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_P && sp.selectedSnap) {
                        sp.togglePin(sp.selectedSnap);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_R && sp.selectedSnap) {
                        sp.renameId = sp.selectedSnap.id;
                        sp.renameText = sp.selectedSnap.name || "";
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Delete && sp.selectedSnap) {
                        sp.requestDelete(sp.selectedSnap);
                        ev.accepted = true;
                    }
                }

                // Frosted scrim
                Rectangle {
                    anchors.fill: parent
                    color: sp.scrimBg
                    MouseArea { anchors.fill: parent; onClicked: sp.close() }
                }

                // Single focused session palette
                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: Math.min(520, sessionWin.width - 48)
                    height: Math.min(460, Math.max(200, cardCol.implicitHeight + 32))
                    radius: sp.cardRadius
                    color: sp.surfaceBg
                    border.width: 1
                    border.color: sp.hairline
                    clip: true
                    scale: 0.97

                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutExpo } }
                    MouseArea { anchors.fill: parent; z: -1 }

                    ColumnLayout {
                        id: cardCol
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        // Header: Sessions + Save trigger (or inline Save input)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                visible: !sp.saveMode
                                Layout.fillWidth: true
                                text: "Sessions"
                                color: sp.fgPrimary
                                font.family: sp.uiFont
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                visible: sp.saveMode
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: sp.innerRadius
                                color: "#10FFFFFF"

                                TextInput {
                                    id: saveInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: sp.fgPrimary
                                    selectionColor: sp.accentColor
                                    selectedTextColor: sp.fgOnAccent
                                    font.family: sp.uiFont
                                    font.pixelSize: 13
                                    text: sp.saveName
                                    onTextChanged: sp.saveName = text
                                    Keys.onReturnPressed: sp.saveNow()
                                    Keys.onEnterPressed: sp.saveNow()
                                    Keys.onEscapePressed: { sp.saveMode = false; sp.saveName = ""; stage.forceActiveFocus(); }

                                    Text {
                                        visible: saveInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Session name (optional)…"
                                        color: sp.fgMuted
                                        font.family: sp.uiFont
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: saveBtnTxt.implicitWidth + 20
                                Layout.preferredHeight: 30
                                radius: sp.innerRadius
                                color: sp.saveMode
                                    ? sp.accentColor
                                    : (saveBtnMa.containsMouse ? "#18FFFFFF" : "#10FFFFFF")
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: saveBtnTxt
                                    anchors.centerIn: parent
                                    text: sp.saveMode ? "Save" : "+ Save current"
                                    color: sp.saveMode ? sp.fgOnAccent : sp.fgPrimary
                                    font.family: sp.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: saveBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (sp.saveMode) {
                                            sp.saveNow();
                                            stage.forceActiveFocus();
                                        } else {
                                            sp.saveMode = true;
                                            sp.saveName = "";
                                            saveInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: sp.hairline
                        }

                        // Empty state
                        Text {
                            visible: sp.snapshots.length === 0
                            Layout.fillWidth: true
                            Layout.topMargin: 28
                            Layout.bottomMargin: 28
                            horizontalAlignment: Text.AlignHCenter
                            text: "No saved sessions yet"
                            color: sp.fgMuted
                            font.family: sp.uiFont
                            font.pixelSize: 13
                        }

                        // Flat borderless session list
                        ListView {
                            id: snapList
                            visible: sp.snapshots.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(310, contentHeight)
                            model: sp.snapshots
                            currentIndex: sp.selectedIndex
                            onCurrentIndexChanged: {
                                if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain);
                            }
                            spacing: 2
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            SlimScrollBar { target: snapList }

                            delegate: Rectangle {
                                id: sRow
                                required property var modelData
                                required property int index
                                readonly property bool isSel: index === sp.selectedIndex
                                readonly property bool isRenaming: sp.renameId === modelData.id
                                readonly property bool delArmed: sp.confirmDeleteId === modelData.id
                                readonly property bool rowHovered: rowMa.containsMouse || pinMa.containsMouse || renMa.containsMouse || delMa.containsMouse
                                readonly property var apps: sp.snapApps(modelData)

                                width: snapList.width - (snapList.contentHeight > snapList.height + 1 ? 10 : 0)
                                height: 52
                                radius: sp.innerRadius
                                color: isSel ? "#14FFFFFF" : (rowHovered ? "#0AFFFFFF" : "transparent")
                                Behavior on color { ColorAnimation { duration: 100 } }

                                // 2px surgical left accent mark
                                Rectangle {
                                    visible: sRow.isSel
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.topMargin: 9
                                    anchors.bottomMargin: 9
                                    width: 2
                                    radius: 1
                                    color: sp.accentColor
                                }

                                MouseArea {
                                    id: rowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        sp.selectedIndex = sRow.index;
                                        sp.confirmReplace = false;
                                    }
                                    onDoubleClicked: {
                                        sp.selectedIndex = sRow.index;
                                        sp.restoreSnap(sRow.modelData);
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 8
                                    spacing: 10

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        // Name or inline rename field
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                visible: Boolean(sRow.modelData.pinned) && !sRow.isRenaming
                                                text: "󰐃"
                                                color: sp.accentColor
                                                font.family: sp.monoFont
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                visible: !sRow.isRenaming
                                                Layout.fillWidth: true
                                                text: sRow.modelData.name || sRow.modelData.id
                                                color: sRow.isSel ? sp.fgPrimary : sp.fgSecondary
                                                font.family: sp.uiFont
                                                font.pixelSize: 13
                                                font.weight: sRow.isSel ? Font.DemiBold : Font.Normal
                                                elide: Text.ElideRight
                                            }

                                            TextInput {
                                                id: inlineRename
                                                visible: sRow.isRenaming
                                                Layout.fillWidth: true
                                                color: sp.fgPrimary
                                                selectionColor: sp.accentColor
                                                selectedTextColor: sp.fgOnAccent
                                                font.family: sp.uiFont
                                                font.pixelSize: 13
                                                text: sp.renameText
                                                onTextChanged: if (sRow.isRenaming) sp.renameText = text
                                                onVisibleChanged: {
                                                    if (visible) {
                                                        text = sp.renameText;
                                                        forceActiveFocus();
                                                        selectAll();
                                                    }
                                                }
                                                Keys.onReturnPressed: { sp.commitRename(); stage.forceActiveFocus(); }
                                                Keys.onEnterPressed: { sp.commitRename(); stage.forceActiveFocus(); }
                                                Keys.onEscapePressed: { sp.renameId = ""; stage.forceActiveFocus(); }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: sp.snapSubtitle(sRow.modelData)
                                            color: sp.fgMuted
                                            font.family: sp.uiFont
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Quiet app icons preview (hidden when row actions show on hover)
                                    Row {
                                        visible: !sRow.rowHovered && !sRow.delArmed && sRow.apps.length > 0
                                        spacing: 4
                                        Repeater {
                                            model: sRow.apps
                                            delegate: Image {
                                                required property var modelData
                                                readonly property string ico: sp.appIconUrl(modelData)
                                                visible: ico !== ""
                                                width: 16
                                                height: 16
                                                source: ico
                                                sourceSize: Qt.size(24, 24)
                                                smooth: true
                                                opacity: sRow.isSel ? 0.9 : 0.55
                                            }
                                        }
                                    }

                                    // Hover-only quiet row actions (Pin · Rename · Delete)
                                    Row {
                                        visible: sRow.rowHovered || sRow.delArmed
                                        spacing: 2

                                        Rectangle {
                                            width: 26; height: 26; radius: sp.innerRadius
                                            color: pinMa.containsMouse ? "#16FFFFFF" : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰐃"
                                                color: sRow.modelData.pinned ? sp.accentColor : (pinMa.containsMouse ? sp.fgPrimary : sp.fgMuted)
                                                font.family: sp.monoFont
                                                font.pixelSize: 12
                                            }
                                            MouseArea {
                                                id: pinMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: sp.togglePin(sRow.modelData)
                                            }
                                        }

                                        Rectangle {
                                            width: 26; height: 26; radius: sp.innerRadius
                                            color: renMa.containsMouse ? "#16FFFFFF" : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰏫"
                                                color: renMa.containsMouse ? sp.fgPrimary : sp.fgMuted
                                                font.family: sp.monoFont
                                                font.pixelSize: 12
                                            }
                                            MouseArea {
                                                id: renMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    sp.renameId = sRow.modelData.id;
                                                    sp.renameText = sRow.modelData.name || "";
                                                }
                                            }
                                        }

                                        Rectangle {
                                            width: sRow.delArmed ? 52 : 26
                                            height: 26
                                            radius: sp.innerRadius
                                            color: sRow.delArmed ? "#34dc2626" : (delMa.containsMouse ? "#20dc2626" : "transparent")
                                            Text {
                                                anchors.centerIn: parent
                                                text: sRow.delArmed ? "Delete" : "󰆴"
                                                color: (sRow.delArmed || delMa.containsMouse) ? sp.dangerColor : sp.fgMuted
                                                font.family: sRow.delArmed ? sp.uiFont : sp.monoFont
                                                font.pixelSize: sRow.delArmed ? 11 : 12
                                                font.weight: sRow.delArmed ? Font.DemiBold : Font.Normal
                                            }
                                            MouseArea {
                                                id: delMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: sp.requestDelete(sRow.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Minimal footer: Replace toggle + Restore CTA
                        Rectangle {
                            visible: sp.snapshots.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: sp.hairline
                        }

                        RowLayout {
                            visible: sp.snapshots.length > 0
                            Layout.fillWidth: true
                            spacing: 10

                            // Clean optional switch: Replace current windows (auto-saves before closing)
                            Rectangle {
                                Layout.preferredWidth: repRow.implicitWidth + 16
                                Layout.preferredHeight: 28
                                radius: sp.innerRadius
                                color: sp.replaceCurrent
                                    ? Qt.rgba(sp.accentColor.r, sp.accentColor.g, sp.accentColor.b, 0.16)
                                    : (repMa.containsMouse ? "#10FFFFFF" : "transparent")
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Row {
                                    id: repRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text {
                                        text: sp.replaceCurrent ? "󰄬" : "󰄰"
                                        color: sp.replaceCurrent ? sp.accentColor : sp.fgMuted
                                        font.family: sp.monoFont
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "Replace open windows"
                                        color: sp.replaceCurrent ? sp.fgPrimary : sp.fgMuted
                                        font.family: sp.uiFont
                                        font.pixelSize: 11
                                    }
                                }

                                MouseArea {
                                    id: repMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        sp.replaceCurrent = !sp.replaceCurrent;
                                        sp.confirmReplace = false;
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredWidth: ctaTxt.implicitWidth + 24
                                Layout.preferredHeight: 30
                                radius: sp.innerRadius
                                color: sp.confirmReplace
                                    ? sp.dangerColor
                                    : (ctaMa.containsMouse ? sp.accentColor : Qt.rgba(sp.accentColor.r, sp.accentColor.g, sp.accentColor.b, 0.20))
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: ctaTxt
                                    anchors.centerIn: parent
                                    text: sp.confirmReplace ? "Confirm replace" : "Restore"
                                    color: (sp.confirmReplace || ctaMa.containsMouse) ? sp.fgOnAccent : sp.accentColor
                                    font.family: sp.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: ctaMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: sp.restoreSnap(sp.selectedSnap)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
