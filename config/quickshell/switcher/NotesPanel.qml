import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: np

    property string themeId: "sumi-ink"
    property color panelBg: "#F208080B"
    property color surfaceBg: "#08080b"
    property color tonalBg: "#121216"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#86827b"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#16FFFFFF"
    property int panelRadius: 12

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int innerRadius: isSumi ? 4 : 8
    readonly property color windowBg: "#FF08080B"
    readonly property color sidebarBg: "#FF0B0B0F"
    readonly property color dangerColor: "#ef4444"
    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property bool launchFloating: true
    property bool isWinFloating: true
    property bool sidebarOpen: true
    property string searchQuery: ""

    property var notes: []
    property string activeId: ""
    property bool dirty: false
    property string confirmDeleteId: ""
    property string toastText: ""

    property bool _loadingEditor: false
    property int _editorLoadTick: 0
    property string _draftText: ""
    property bool _saveQueued: false

    readonly property var filteredNotes: {
        var q = np.searchQuery.trim().toLowerCase();
        var pinned = [];
        var regular = [];
        for (var i = 0; i < np.notes.length; i++) {
            var n = np.notes[i];
            if (!n) continue;
            if (q !== "") {
                var inT = String(n.title || "").toLowerCase().indexOf(q) !== -1;
                var inB = String(n.content || "").toLowerCase().indexOf(q) !== -1;
                if (!inT && !inB) continue;
            }
            if (n.pinned) pinned.push(n);
            else regular.push(n);
        }
        var cmp = function(a, b) { return (b.updated || 0) - (a.updated || 0); };
        pinned.sort(cmp);
        regular.sort(cmp);
        return pinned.concat(regular);
    }

    readonly property var activeNote: {
        for (var i = 0; i < np.notes.length; i++) {
            if (np.notes[i] && np.notes[i].id === np.activeId) return np.notes[i];
        }
        return np.notes.length > 0 ? np.notes[0] : null;
    }

    function showToast(msg) {
        np.toastText = msg;
        toastTimer.restart();
    }

    function formatAge(ms) {
        if (!ms || ms <= 0) return "";
        var diff = Math.max(0, Math.floor((Date.now() - ms) / 1000));
        if (diff < 60) return "now";
        if (diff < 3600) return Math.floor(diff / 60) + "m";
        if (diff < 86400) return Math.floor(diff / 3600) + "h";
        return Math.floor(diff / 86400) + "d";
    }

    function previewLine(content) {
        var lines = String(content || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var s = lines[i].trim().replace(/^#+\s+/, "");
            if (s !== "") return s;
        }
        return "Empty";
    }

    // Atomic store loader — preserves 100% compatibility with ~/.config/hypr-themes/notes/
    function loadStore() {
        loadProc.running = false;
        loadProc.command = [
            "python3", "-c",
            "import json, os, time\n" +
            "base = os.path.expanduser('~/.config/hypr-themes')\n" +
            "ndir = os.path.join(base, 'notes')\n" +
            "os.makedirs(ndir, exist_ok=True)\n" +
            "idx_path = os.path.join(ndir, 'index.json')\n" +
            "now = int(time.time() * 1000)\n" +
            "if not os.path.exists(idx_path):\n" +
            "    metas = [{'id': 'scratch', 'title': 'Scratch', 'pinned': True, 'updated': now}]\n" +
            "    idx = {'version': 1, 'activeId': 'scratch', 'sidebarOpen': True, 'notes': metas}\n" +
            "    with open(os.path.join(ndir, 'scratch.md'), 'w', encoding='utf-8') as f: f.write('')\n" +
            "    with open(idx_path, 'w', encoding='utf-8') as f: json.dump(idx, f, indent=2)\n" +
            "else:\n" +
            "    try: idx = json.load(open(idx_path, 'r', encoding='utf-8'))\n" +
            "    except Exception: idx = {'version': 1, 'activeId': '', 'sidebarOpen': True, 'notes': []}\n" +
            "out = []\n" +
            "for m in idx.get('notes', []):\n" +
            "    nid = str(m.get('id', ''))\n" +
            "    if not nid: continue\n" +
            "    p = os.path.join(ndir, f'{nid}.md')\n" +
            "    body = ''\n" +
            "    if os.path.exists(p):\n" +
            "        try: body = open(p, 'r', encoding='utf-8', errors='replace').read()\n" +
            "        except Exception: body = ''\n" +
            "    out.append({'id': nid, 'title': str(m.get('title', 'Untitled')), 'pinned': bool(m.get('pinned', False)), 'updated': int(m.get('updated', now)), 'content': body})\n" +
            "if not out:\n" +
            "    out = [{'id': 'scratch', 'title': 'Scratch', 'pinned': True, 'updated': now, 'content': ''}]\n" +
            "    with open(os.path.join(ndir, 'scratch.md'), 'w', encoding='utf-8') as f: f.write('')\n" +
            "idx['notes'] = out\n" +
            "print(json.dumps(idx))\n"
        ];
        loadProc.running = true;
    }

    function applyLoadedStore(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            var data = JSON.parse(raw);
            var list = Array.isArray(data.notes) ? data.notes : [];
            if (list.length === 0)
                list = [{ id: "scratch", title: "Scratch", pinned: true, updated: Date.now(), content: "" }];
            np.notes = list;
            if (data.sidebarOpen !== undefined) np.sidebarOpen = !!data.sidebarOpen;
            var targetId = String(data.activeId || "");
            var found = false;
            for (var i = 0; i < list.length; i++) {
                if (list[i].id === targetId) { found = true; break; }
            }
            np.activeId = found ? targetId : list[0].id;
            np._draftText = np.activeNote ? String(np.activeNote.content || "") : "";
            np.dirty = false;
            np._editorLoadTick++;
        } catch (e) {}
    }

    function persistStore(writeNoteId, writeBody, deleteNoteId) {
        if (saveProc.running) {
            np._saveQueued = true;
            return;
        }
        np._saveQueued = false;
        var metas = [];
        for (var i = 0; i < np.notes.length; i++) {
            var n = np.notes[i];
            if (!n) continue;
            metas.push({ id: n.id, title: n.title, pinned: !!n.pinned, updated: n.updated || Date.now() });
        }
        var payload = JSON.stringify({
            index: { version: 1, activeId: np.activeId, sidebarOpen: np.sidebarOpen, notes: metas },
            writeId: writeNoteId || "",
            writeBody: writeBody !== undefined ? String(writeBody) : "",
            deleteId: deleteNoteId || ""
        });
        saveProc.command = [
            "python3", "-c",
            "import json, os, sys\n" +
            "d = json.loads(sys.argv[1])\n" +
            "ndir = os.path.expanduser('~/.config/hypr-themes/notes')\n" +
            "os.makedirs(ndir, exist_ok=True)\n" +
            "wid = d.get('writeId', '')\n" +
            "if wid:\n" +
            "    p = os.path.join(ndir, f'{wid}.md')\n" +
            "    t = p + '.tmp'\n" +
            "    with open(t, 'w', encoding='utf-8') as f: f.write(d.get('writeBody', ''))\n" +
            "    os.replace(t, p)\n" +
            "did = d.get('deleteId', '')\n" +
            "if did:\n" +
            "    p = os.path.join(ndir, f'{did}.md')\n" +
            "    if os.path.exists(p): os.remove(p)\n" +
            "ip = os.path.join(ndir, 'index.json')\n" +
            "it = ip + '.tmp'\n" +
            "with open(it, 'w', encoding='utf-8') as f: json.dump(d.get('index', {}), f, indent=2)\n" +
            "os.replace(it, ip)\n",
            payload
        ];
        saveProc.running = true;
    }

    function commitDraftToStore() {
        if (!np.dirty || !np.activeNote) return;
        var nid = np.activeId;
        var body = np._draftText;
        var now = Date.now();
        var next = np.notes.slice();
        for (var i = 0; i < next.length; i++) {
            if (next[i] && next[i].id === nid) {
                next[i] = Object.assign({}, next[i], { content: body, updated: now });
                break;
            }
        }
        np.notes = next;
        np.dirty = false;
        np.persistStore(nid, body, "");
    }

    function selectNote(nid) {
        if (!nid || nid === np.activeId) return;
        if (np.dirty) np.commitDraftToStore();
        np.confirmDeleteId = "";
        np.activeId = nid;
        np._draftText = np.activeNote ? String(np.activeNote.content || "") : "";
        np._editorLoadTick++;
        np.persistStore("", "", "");
    }

    function createNote() {
        if (np.dirty) np.commitDraftToStore();
        var now = Date.now();
        var nid = "note_" + now;
        var next = [{ id: nid, title: "Untitled", pinned: false, updated: now, content: "" }].concat(np.notes);
        np.notes = next;
        np.activeId = nid;
        np._draftText = "";
        np.dirty = false;
        np.confirmDeleteId = "";
        np._editorLoadTick++;
        np.persistStore(nid, "", "");
    }

    function renameActiveNote(newTitle) {
        var clean = String(newTitle || "").trim();
        if (clean === "") clean = "Untitled";
        var nid = np.activeId;
        var next = np.notes.slice();
        for (var i = 0; i < next.length; i++) {
            if (next[i] && next[i].id === nid) {
                if (next[i].title === clean) return;
                next[i] = Object.assign({}, next[i], { title: clean, updated: Date.now() });
                break;
            }
        }
        np.notes = next;
        np.persistStore("", "", "");
    }

    function togglePinNote(nid) {
        var next = np.notes.slice();
        for (var i = 0; i < next.length; i++) {
            if (next[i] && next[i].id === nid) {
                next[i] = Object.assign({}, next[i], { pinned: !next[i].pinned });
                break;
            }
        }
        np.notes = next;
        np.persistStore("", "", "");
    }

    function deleteNote(nid) {
        if (np.notes.length <= 1) {
            np._draftText = "";
            np.dirty = true;
            np.commitDraftToStore();
            np._editorLoadTick++;
            np.showToast("Cleared");
            return;
        }
        if (np.confirmDeleteId !== nid) {
            np.confirmDeleteId = nid;
            return;
        }
        np.confirmDeleteId = "";
        var next = [];
        for (var i = 0; i < np.notes.length; i++) {
            if (np.notes[i] && np.notes[i].id !== nid) next.push(np.notes[i]);
        }
        np.notes = next;
        if (np.activeId === nid && next.length > 0) {
            np.activeId = next[0].id;
            np._draftText = String(next[0].content || "");
            np.dirty = false;
            np._editorLoadTick++;
        }
        np.persistStore("", "", nid);
    }

    function copyCurrentNote() {
        copyProc.running = false;
        copyProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", np._draftText];
        copyProc.running = true;
        np.showToast("Copied");
    }

    function openInMode(asFloat) {
        np.launchFloating = !!asFloat;
        np.isWinFloating = !!asFloat;
        np.searchQuery = "";
        np.confirmDeleteId = "";
        np.loadStore();
        np.open = true;
    }

    function toggleFloat() {
        if (np.open) { np.close(); return; }
        np.openInMode(true);
    }

    function toggleTiled() {
        if (np.open) { np.close(); return; }
        np.openInMode(false);
    }

    function toggle() { np.toggleFloat(); }

    function close() {
        if (np.dirty) np.commitDraftToStore();
        np.confirmDeleteId = "";
        np.open = false;
    }

    Timer {
        id: autoSaveTimer
        interval: 550
        repeat: false
        onTriggered: np.commitDraftToStore()
    }

    Timer {
        id: toastTimer
        interval: 1200
        repeat: false
        onTriggered: np.toastText = ""
    }

    Process {
        id: loadProc
        running: false
        stdout: StdioCollector { onStreamFinished: np.applyLoadedStore(this.text) }
    }

    Process {
        id: saveProc
        running: false
        onExited: if (np._saveQueued) np.commitDraftToStore()
    }

    Process { id: copyProc; running: false }
    Process { id: hyprProc; running: false }

    function toggleWindowFloat() {
        hyprProc.running = false;
        hyprProc.command = ["hyprctl", "eval", "hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))"];
        hyprProc.running = true;
        np.isWinFloating = !np.isWinFloating;
    }

    LazyLoader {
        active: np.open

        FloatingWindow {
            id: notesWin
            title: np.launchFloating ? "Notes Float" : "Notes"
            implicitWidth: 780
            implicitHeight: 540
            minimumSize: Qt.size(480, 320)
            color: np.windowBg
            visible: true

            onVisibleChanged: {
                if (!visible && np.open) np.close();
            }

            Item {
                id: notesStage
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: np.close()

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // ── LEFT SIDEBAR ──
                Rectangle {
                    visible: np.sidebarOpen
                    Layout.preferredWidth: 224
                    Layout.fillHeight: true
                    color: np.sidebarBg

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: "#12FFFFFF"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Search + New Note
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: np.innerRadius
                                color: "#10FFFFFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Text {
                                        text: "󰍉"
                                        color: np.fgMuted
                                        font.family: np.monoFont
                                        font.pixelSize: 12
                                    }

                                    TextInput {
                                        id: searchInput
                                        Layout.fillWidth: true
                                        color: np.fgPrimary
                                        selectionColor: np.accentColor
                                        selectedTextColor: np.fgOnAccent
                                        font.family: np.uiFont
                                        font.pixelSize: 12
                                        clip: true
                                        selectByMouse: true
                                        text: np.searchQuery
                                        onTextChanged: np.searchQuery = text
                                        Keys.onEscapePressed: {
                                            text = "";
                                            editor.forceActiveFocus();
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: searchInput.text === ""
                                            text: "Search"
                                            color: "#5e5a54"
                                            font.family: np.uiFont
                                            font.pixelSize: 12
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                radius: np.innerRadius
                                color: addMa.containsMouse ? "#1CFFFFFF" : "#10FFFFFF"

                                Text {
                                    anchors.centerIn: parent
                                    text: "+"
                                    color: addMa.containsMouse ? np.accentColor : np.fgPrimary
                                    font.family: np.uiFont
                                    font.pixelSize: 16
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: addMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        np.createNote();
                                        titleInput.forceActiveFocus();
                                        titleInput.selectAll();
                                    }
                                }
                            }
                        }

                        // Notes List
                        ListView {
                            id: notesList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            model: np.filteredNotes
                            spacing: 3
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            SlimScrollBar { target: notesList }

                            delegate: Rectangle {
                                id: noteRow
                                required property var modelData
                                readonly property bool active: modelData.id === np.activeId
                                readonly property bool armedDel: modelData.id === np.confirmDeleteId

                                width: notesList.width
                                height: 52
                                radius: np.innerRadius
                                color: armedDel ? "#26ef4444" : (active ? "#16FFFFFF" : (nMa.containsMouse ? "#0BFFFFFF" : "transparent"))

                                MouseArea {
                                    id: nMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: np.selectNote(noteRow.modelData.id)
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    anchors.topMargin: 7
                                    anchors.bottomMargin: 7
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 5

                                        Text {
                                            visible: !!noteRow.modelData.pinned
                                            text: "󰐃"
                                            color: np.accentColor
                                            font.family: np.monoFont
                                            font.pixelSize: 10
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: noteRow.armedDel ? "Click trash to delete" : (noteRow.modelData.title || "Untitled")
                                            color: noteRow.armedDel ? "#fca5a5" : (noteRow.active ? np.fgPrimary : "#ccc8c0")
                                            font.family: np.uiFont
                                            font.pixelSize: 12
                                            font.weight: noteRow.active ? Font.DemiBold : Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: !nMa.containsMouse && !pinMa.containsMouse && !delMa.containsMouse
                                            text: np.formatAge(noteRow.modelData.updated)
                                            color: "#5e5a54"
                                            font.family: np.monoFont
                                            font.pixelSize: 10
                                        }

                                        // Quiet pin & delete icons on hover
                                        Row {
                                            visible: nMa.containsMouse || pinMa.containsMouse || delMa.containsMouse || noteRow.armedDel
                                            spacing: 4

                                            Text {
                                                text: "󰐃"
                                                color: (noteRow.modelData.pinned || pinMa.containsMouse) ? np.accentColor : np.fgMuted
                                                font.family: np.monoFont
                                                font.pixelSize: 11
                                                MouseArea {
                                                    id: pinMa
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: np.togglePinNote(noteRow.modelData.id)
                                                }
                                            }

                                            Text {
                                                text: "󰆴"
                                                color: (noteRow.armedDel || delMa.containsMouse) ? np.dangerColor : np.fgMuted
                                                font.family: np.monoFont
                                                font.pixelSize: 11
                                                MouseArea {
                                                    id: delMa
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: np.deleteNote(noteRow.modelData.id)
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: np.previewLine(noteRow.modelData.content)
                                        color: "#6c6861"
                                        font.family: np.uiFont
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }

                // ── RIGHT EDITOR PANE (Pure, Fast, Distraction-Free) ──
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Minimal header: sidebar toggle · editable title · copy · float · close
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        Layout.leftMargin: 16
                        Layout.rightMargin: 14
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: np.innerRadius
                            color: sbMa.containsMouse ? "#14FFFFFF" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "󰕮"
                                color: np.sidebarOpen ? np.fgPrimary : np.fgMuted
                                font.family: np.monoFont
                                font.pixelSize: 14
                            }

                            MouseArea {
                                id: sbMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    np.sidebarOpen = !np.sidebarOpen;
                                    np.persistStore("", "", "");
                                }
                            }
                        }

                        TextInput {
                            id: titleInput
                            Layout.fillWidth: true
                            color: np.fgPrimary
                            selectionColor: np.accentColor
                            selectedTextColor: np.fgOnAccent
                            font.family: np.uiFont
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            clip: true
                            selectByMouse: true
                            text: np.activeNote ? (np.activeNote.title || "Untitled") : "Notes"
                            onEditingFinished: np.renameActiveNote(text)
                            Keys.onReturnPressed: {
                                np.renameActiveNote(text);
                                editor.forceActiveFocus();
                            }
                            Keys.onEscapePressed: {
                                text = np.activeNote ? (np.activeNote.title || "Untitled") : "Notes";
                                editor.forceActiveFocus();
                            }
                        }

                        Text {
                            visible: np.toastText !== "" || np.dirty
                            text: np.toastText !== "" ? np.toastText : "Saving…"
                            color: np.toastText !== "" ? np.accentColor : "#5e5a54"
                            font.family: np.uiFont
                            font.pixelSize: 11
                        }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: np.innerRadius
                            color: copyMa.containsMouse ? "#14FFFFFF" : "transparent"
                            Text { anchors.centerIn: parent; text: "󰆏"; color: copyMa.containsMouse ? np.fgPrimary : np.fgMuted; font.family: np.monoFont; font.pixelSize: 13 }
                            MouseArea { id: copyMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: np.copyCurrentNote() }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: np.innerRadius
                            color: floatMa.containsMouse ? "#14FFFFFF" : "transparent"
                            Text { anchors.centerIn: parent; text: np.isWinFloating ? "󰖯" : "󰖲"; color: floatMa.containsMouse ? np.fgPrimary : np.fgMuted; font.family: np.monoFont; font.pixelSize: 13 }
                            MouseArea { id: floatMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: np.toggleWindowFloat() }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: np.innerRadius
                            color: closeMa.containsMouse ? "#14FFFFFF" : "transparent"
                            Text { anchors.centerIn: parent; text: "✕"; color: closeMa.containsMouse ? np.fgPrimary : np.fgMuted; font.family: np.uiFont; font.pixelSize: 12 }
                            MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: np.close() }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: "#10FFFFFF"
                    }

                    // Spacious zero-lag editor
                    Flickable {
                        id: editorFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: Math.max(height, editor.paintedHeight + 56)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        SlimScrollBar { target: editorFlick }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: editor.forceActiveFocus()
                        }

                        TextEdit {
                            id: editor
                            width: editorFlick.width
                            leftPadding: 24
                            rightPadding: 24
                            topPadding: 20
                            bottomPadding: 36
                            color: np.fgPrimary
                            selectionColor: np.accentColor
                            selectedTextColor: np.fgOnAccent
                            font.family: np.uiFont
                            font.pixelSize: 14
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            focus: true

                            function syncFromStore() {
                                np._loadingEditor = true;
                                editor.text = np._draftText;
                                np._loadingEditor = false;
                            }

                            Component.onCompleted: {
                                syncFromStore();
                                editor.forceActiveFocus();
                            }

                            Connections {
                                target: np
                                function on_EditorLoadTickChanged() {
                                    editor.syncFromStore();
                                }
                            }

                            onTextChanged: {
                                if (np._loadingEditor) return;
                                np._draftText = text;
                                np.dirty = true;
                                autoSaveTimer.restart();
                            }

                            onCursorRectangleChanged: {
                                if (cursorRectangle.y < editorFlick.contentY + 20)
                                    editorFlick.contentY = Math.max(0, cursorRectangle.y - 20);
                                else if (cursorRectangle.y + cursorRectangle.height > editorFlick.contentY + editorFlick.height - 20)
                                    editorFlick.contentY = Math.max(0, cursorRectangle.y + cursorRectangle.height - editorFlick.height + 20);
                            }

                            Keys.onEscapePressed: function(ev) {
                                notesStage.forceActiveFocus();
                                ev.accepted = true;
                            }

                            Keys.onPressed: function(ev) {
                                if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_N) {
                                    np.createNote(); titleInput.forceActiveFocus(); titleInput.selectAll(); ev.accepted = true;
                                } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_B) {
                                    np.sidebarOpen = !np.sidebarOpen; np.persistStore("", "", ""); ev.accepted = true;
                                } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_F) {
                                    np.sidebarOpen = true; searchInput.forceActiveFocus(); ev.accepted = true;
                                } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_S) {
                                    np.commitDraftToStore(); np.showToast("Saved"); ev.accepted = true;
                                } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_W) {
                                    np.close(); ev.accepted = true;
                                }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.leftMargin: 24
                                anchors.topMargin: 20
                                visible: editor.text === ""
                                text: "Start typing…"
                                color: "#44FFFFFF"
                                font.family: np.uiFont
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
