import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: np

    property string themeId: "sumi-ink"
    property color panelBg: "#F4040406"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#1AFFFFFF"
    property int panelRadius: 14

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int trayRadius: isSumi ? 3 : 8
    readonly property int innerRadius: isSumi ? 2 : 6

    readonly property color pitchBg: "#F4040406"
    readonly property color recessedBg: "#FF070709"
    readonly property color hoverBg: "#0AFFFFFF"
    readonly property color activeRowBg: "#12FFFFFF"
    readonly property color dangerColor: "#e56b64"

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    // ── PANEL STATE ──
    property bool open: false
    property bool launchFloating: true
    property bool isWinFloating: true
    property bool isWinPinned: false
    property bool winFocused: false
    property bool sidebarOpen: true
    property string viewMode: "edit"      // "edit" | "split" | "read"
    property int editorFontSize: 13
    property string searchQuery: ""

    // ── NOTES STORE ──
    // Each note: { id, title, pinned, updated, content }
    property var notes: []
    property string activeId: ""
    property bool dirty: false
    property bool storeLoaded: false
    property bool renamingTitle: false

    // ── UNDO & FEEDBACK ──
    property var lastDeleted: null
    property string toastText: ""
    property bool toastAccent: false

    // ── INTERNAL SYNC / IO GUARDS ──
    property bool _syncingEditor: false
    property bool _saveQueued: false
    property string _pendingSaveId: ""
    property string _pendingSaveContent: ""
    property int editorSyncTick: 0

    readonly property var viewTabs: [
        { id: "edit",  label: "Edit" },
        { id: "split", label: "Split" },
        { id: "read",  label: "Read" }
    ]

    readonly property int viewTabIndex: {
        if (viewMode === "split") return 1;
        if (viewMode === "read") return 2;
        return 0;
    }

    readonly property var filteredNotes: {
        var q = np.searchQuery.trim().toLowerCase();
        var pinned = [];
        var regular = [];
        for (var i = 0; i < np.notes.length; i++) {
            var n = np.notes[i];
            if (!n) continue;
            if (q !== "") {
                var inTitle = String(n.title || "").toLowerCase().indexOf(q) !== -1;
                var inBody = String(n.content || "").toLowerCase().indexOf(q) !== -1;
                if (!inTitle && !inBody) continue;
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
            if (np.notes[i] && np.notes[i].id === np.activeId)
                return np.notes[i];
        }
        return np.notes.length > 0 ? np.notes[0] : null;
    }

    readonly property string activeContent: activeNote ? String(activeNote.content || "") : ""
    readonly property string activeTitle: activeNote ? String(activeNote.title || "Untitled") : "Notes"

    readonly property var activeStats: {
        var txt = np.activeContent;
        var trimmed = txt.trim();
        var words = trimmed === "" ? 0 : trimmed.split(/\s+/).length;
        var lines = txt === "" ? 0 : txt.split("\n").length;
        var totalTasks = 0;
        var doneTasks = 0;
        var arr = txt.split("\n");
        for (var i = 0; i < arr.length; i++) {
            var m = arr[i].match(/^\s*[-*]\s+\[([ xX])\]/);
            if (m) {
                totalTasks++;
                if (m[1] === "x" || m[1] === "X") doneTasks++;
            }
        }
        return { words: words, lines: lines, chars: txt.length, totalTasks: totalTasks, doneTasks: doneTasks };
    }

    readonly property var parsedBlocks: (np.viewMode === "split" || np.viewMode === "read")
        ? np.parseMarkdownBlocks(np.activeContent)
        : []

    // =====================================================================
    // UTILITIES & MARKDOWN PARSER
    // =====================================================================
    function showToast(msg, accent) {
        np.toastText = msg;
        np.toastAccent = !!accent;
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

    function notePreviewLine(content) {
        var lines = String(content || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var s = lines[i].trim();
            if (s === "" || s === "---" || s === "```") continue;
            s = s.replace(/^#{1,6}\s+/, "").replace(/^[-*]\s+\[[ xX]\]\s*/, "").replace(/^[-*]\s+/, "");
            if (s !== "") return s;
        }
        return "Empty note";
    }

    function noteTaskSummary(content) {
        var lines = String(content || "").split("\n");
        var total = 0, done = 0;
        for (var i = 0; i < lines.length; i++) {
            var m = lines[i].match(/^\s*[-*]\s+\[([ xX])\]/);
            if (m) {
                total++;
                if (m[1] === "x" || m[1] === "X") done++;
            }
        }
        return total > 0 ? (done + "/" + total) : "";
    }

    function escapeHtml(str) {
        return String(str || "")
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;");
    }

    function formatInlineMd(raw) {
        var s = np.escapeHtml(raw);
        var acc = String(np.accentColor);
        // Inline code spans first using placeholder tokens so * and _ inside code are untouched
        var codes = [];
        s = s.replace(/`([^`]+)`/g, function(_, c) {
            var idx = codes.length;
            codes.push("<font face='JetBrainsMono Nerd Font' color='" + acc + "'>" + c + "</font>");
            return "\x01CODE" + idx + "\x02";
        });
        // Bold + Italic
        s = s.replace(/\*\*\*([^*]+)\*\*\*/g, "<b><i>$1</i></b>");
        // Bold
        s = s.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>");
        s = s.replace(/__([^_]+)__/g, "<b>$1</b>");
        // Italic
        s = s.replace(/(^|[^*])\*([^*\n]+)\*/g, "$1<i>$2</i>");
        // Strikethrough
        s = s.replace(/~~([^~]+)~~/g, "<s>$1</s>");
        // Links [label](url)
        s = s.replace(/\[([^\]]+)\]\(([^)]+)\)/g, "<font color='" + acc + "'><u>$1</u></font>");
        // Restore inline code
        s = s.replace(/\x01CODE(\d+)\x02/g, function(_, idx) {
            return codes[parseInt(idx, 10)] || "";
        });
        return s;
    }

    function parseMarkdownBlocks(raw) {
        var text = String(raw || "");
        if (text.trim() === "") return [];
        var lines = text.split("\n");
        var blocks = [];
        var i = 0;
        var paraBuf = [];
        var paraStart = 0;

        var flushPara = function() {
            if (paraBuf.length === 0) return;
            blocks.push({
                kind: "para",
                lineIndex: paraStart,
                text: paraBuf.join(" "),
                rich: np.formatInlineMd(paraBuf.join("\n")).replace(/\n/g, "<br>")
            });
            paraBuf = [];
        };

        while (i < lines.length) {
            var line = lines[i];

            // Fenced code block
            var fence = line.match(/^\s*```(.*)$/);
            if (fence) {
                flushPara();
                var lang = fence[1].trim();
                var codeLines = [];
                var startLine = i;
                i++;
                while (i < lines.length && !/^\s*```\s*$/.test(lines[i])) {
                    codeLines.push(lines[i]);
                    i++;
                }
                if (i < lines.length) i++;
                blocks.push({
                    kind: "code",
                    lineIndex: startLine,
                    lang: lang,
                    raw: codeLines.join("\n")
                });
                continue;
            }

            // Blank line
            if (line.trim() === "") {
                flushPara();
                i++;
                continue;
            }

            // Horizontal rule
            if (/^\s*([-*_])\s*\1\s*\1[\s\-*_]*$/.test(line)) {
                flushPara();
                blocks.push({ kind: "hr", lineIndex: i });
                i++;
                continue;
            }

            // Headings
            var hm = line.match(/^(#{1,3})\s+(.*)$/);
            if (hm) {
                flushPara();
                blocks.push({
                    kind: "h" + hm[1].length,
                    lineIndex: i,
                    rich: np.formatInlineMd(hm[2])
                });
                i++;
                continue;
            }

            // Checklist item: - [ ] or - [x]
            var tm = line.match(/^(\s*)[-*]\s+\[([ xX])\]\s*(.*)$/);
            if (tm) {
                flushPara();
                blocks.push({
                    kind: "task",
                    lineIndex: i,
                    indent: Math.min(4, Math.floor(tm[1].length / 2)),
                    checked: (tm[2] === "x" || tm[2] === "X"),
                    rich: np.formatInlineMd(tm[3])
                });
                i++;
                continue;
            }

            // Bullet list item
            var bm = line.match(/^(\s*)[-*•]\s+(.*)$/);
            if (bm) {
                flushPara();
                blocks.push({
                    kind: "bullet",
                    lineIndex: i,
                    indent: Math.min(4, Math.floor(bm[1].length / 2)),
                    rich: np.formatInlineMd(bm[2])
                });
                i++;
                continue;
            }

            // Ordered list item
            var om = line.match(/^(\s*)(\d+)\.\s+(.*)$/);
            if (om) {
                flushPara();
                blocks.push({
                    kind: "ordered",
                    lineIndex: i,
                    indent: Math.min(4, Math.floor(om[1].length / 2)),
                    num: om[2],
                    rich: np.formatInlineMd(om[3])
                });
                i++;
                continue;
            }

            // Blockquote
            var qm = line.match(/^\s*>\s?(.*)$/);
            if (qm) {
                flushPara();
                var qLines = [qm[1]];
                var qStart = i;
                i++;
                while (i < lines.length && /^\s*>\s?(.*)$/.test(lines[i])) {
                    qLines.push(lines[i].replace(/^\s*>\s?/, ""));
                    i++;
                }
                blocks.push({
                    kind: "quote",
                    lineIndex: qStart,
                    rich: np.formatInlineMd(qLines.join("\n")).replace(/\n/g, "<br>")
                });
                continue;
            }

            // Normal paragraph line
            if (paraBuf.length === 0) paraStart = i;
            paraBuf.push(line);
            i++;
        }
        flushPara();
        return blocks;
    }

    // =====================================================================
    // STORE I/O (ATOMIC PYTHON HELPER + ZERO-LOSS LEGACY MIGRATION)
    // =====================================================================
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
            "    defaults = [('scratch', 'Scratch', True), ('work', 'Work', False), ('snippets', 'Snippets', False)]\n" +
            "    metas = []\n" +
            "    for i, (nid, title, pinned) in enumerate(defaults):\n" +
            "        legacy = os.path.join(base, f'notes_{nid}.md')\n" +
            "        dst = os.path.join(ndir, f'{nid}.md')\n" +
            "        body = ''\n" +
            "        upd = now - i * 1000\n" +
            "        if os.path.exists(legacy):\n" +
            "            try:\n" +
            "                body = open(legacy, 'r', encoding='utf-8', errors='replace').read()\n" +
            "                upd = int(os.path.getmtime(legacy) * 1000)\n" +
            "            except Exception:\n" +
            "                pass\n" +
            "        if not os.path.exists(dst):\n" +
            "            with open(dst, 'w', encoding='utf-8') as f: f.write(body)\n" +
            "        metas.append({'id': nid, 'title': title, 'pinned': pinned, 'updated': upd})\n" +
            "    idx = {'version': 1, 'activeId': 'scratch', 'viewMode': 'edit', 'sidebarOpen': True, 'fontSize': 13, 'notes': metas}\n" +
            "    tmp = idx_path + '.tmp'\n" +
            "    with open(tmp, 'w', encoding='utf-8') as f: json.dump(idx, f, indent=2)\n" +
            "    os.replace(tmp, idx_path)\n" +
            "else:\n" +
            "    try:\n" +
            "        idx = json.load(open(idx_path, 'r', encoding='utf-8'))\n" +
            "    except Exception:\n" +
            "        idx = {'version': 1, 'activeId': '', 'viewMode': 'edit', 'sidebarOpen': True, 'fontSize': 13, 'notes': []}\n" +
            "out_notes = []\n" +
            "for m in idx.get('notes', []):\n" +
            "    nid = str(m.get('id', ''))\n" +
            "    if not nid: continue\n" +
            "    p = os.path.join(ndir, f'{nid}.md')\n" +
            "    body = ''\n" +
            "    if os.path.exists(p):\n" +
            "        try: body = open(p, 'r', encoding='utf-8', errors='replace').read()\n" +
            "        except Exception: body = ''\n" +
            "    out_notes.append({'id': nid, 'title': str(m.get('title', 'Untitled')), 'pinned': bool(m.get('pinned', False)), 'updated': int(m.get('updated', now)), 'content': body})\n" +
            "if not out_notes:\n" +
            "    out_notes = [{'id': 'scratch', 'title': 'Scratch', 'pinned': True, 'updated': now, 'content': ''}]\n" +
            "    with open(os.path.join(ndir, 'scratch.md'), 'w', encoding='utf-8') as f: f.write('')\n" +
            "idx['notes'] = out_notes\n" +
            "print(json.dumps(idx))\n"
        ];
        loadProc.running = true;
    }

    function applyLoadedStore(raw) {
        if (!raw || raw.trim() === "") return;
        try {
            var data = JSON.parse(raw);
            var list = Array.isArray(data.notes) ? data.notes : [];
            if (list.length === 0) {
                list = [{ id: "scratch", title: "Scratch", pinned: true, updated: Date.now(), content: "" }];
            }
            np.notes = list;
            var wantId = String(data.activeId || "");
            var found = false;
            for (var i = 0; i < list.length; i++) {
                if (list[i].id === wantId) { found = true; break; }
            }
            np.activeId = found ? wantId : list[0].id;
            if (data.viewMode === "edit" || data.viewMode === "split" || data.viewMode === "read")
                np.viewMode = data.viewMode;
            if (typeof data.sidebarOpen === "boolean")
                np.sidebarOpen = data.sidebarOpen;
            if (typeof data.fontSize === "number" && data.fontSize >= 11 && data.fontSize <= 18)
                np.editorFontSize = Math.round(data.fontSize);
            np.dirty = false;
            np.storeLoaded = true;
            np.editorSyncTick++;
        } catch (err) {
            // Keep current in-memory state if parse fails
        }
    }

    function buildIndexPayload() {
        var metas = [];
        for (var i = 0; i < np.notes.length; i++) {
            var n = np.notes[i];
            if (!n) continue;
            metas.push({
                id: String(n.id),
                title: String(n.title || "Untitled"),
                pinned: !!n.pinned,
                updated: Number(n.updated || Date.now())
            });
        }
        return JSON.stringify({
            version: 1,
            activeId: np.activeId,
            viewMode: np.viewMode,
            sidebarOpen: np.sidebarOpen,
            fontSize: np.editorFontSize,
            notes: metas
        });
    }

    function persistStore(saveNoteId, saveContent, deleteId) {
        if (saveProc.running) {
            np._saveQueued = true;
            if (saveNoteId) {
                np._pendingSaveId = saveNoteId;
                np._pendingSaveContent = saveContent;
            }
            return;
        }
        np.dirty = false;
        np._saveQueued = false;
        var idxJson = buildIndexPayload();
        saveProc.command = [
            "python3", "-c",
            "import os, sys\n" +
            "ndir = os.path.expanduser('~/.config/hypr-themes/notes')\n" +
            "os.makedirs(ndir, exist_ok=True)\n" +
            "idx_json, nid, content, del_id = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]\n" +
            "if nid:\n" +
            "    p = os.path.join(ndir, f'{nid}.md')\n" +
            "    tmp = p + '.tmp'\n" +
            "    with open(tmp, 'w', encoding='utf-8') as f: f.write(content)\n" +
            "    os.replace(tmp, p)\n" +
            "if del_id:\n" +
            "    dp = os.path.join(ndir, f'{del_id}.md')\n" +
            "    if os.path.exists(dp):\n" +
            "        try: os.remove(dp)\n" +
            "        except Exception: pass\n" +
            "ip = os.path.join(ndir, 'index.json')\n" +
            "itmp = ip + '.tmp'\n" +
            "with open(itmp, 'w', encoding='utf-8') as f: f.write(idx_json)\n" +
            "os.replace(itmp, ip)\n",
            idxJson,
            saveNoteId || "",
            saveContent !== undefined ? String(saveContent) : "",
            deleteId || ""
        ];
        saveProc.running = true;
    }

    function flushCurrentNote() {
        autoSaveTimer.stop();
        var cur = np.activeNote;
        if (cur) persistStore(cur.id, cur.content, "");
        else persistStore("", "", "");
    }

    // =====================================================================
    // NOTE CRUD & ACTIONS
    // =====================================================================
    function updateActiveContent(newText, immediate) {
        var idx = -1;
        for (var i = 0; i < np.notes.length; i++) {
            if (np.notes[i] && np.notes[i].id === np.activeId) { idx = i; break; }
        }
        if (idx === -1) return;
        if (np.notes[idx].content === newText) return;
        var copy = np.notes.slice();
        var cur = copy[idx];
        copy[idx] = {
            id: cur.id,
            title: cur.title,
            pinned: cur.pinned,
            updated: Date.now(),
            content: newText
        };
        np.notes = copy;
        np.dirty = true;
        if (immediate) {
            flushCurrentNote();
        } else {
            autoSaveTimer.restart();
        }
    }

    function selectNote(id) {
        if (!id || id === np.activeId) return;
        if (np.dirty) flushCurrentNote();
        np.renamingTitle = false;
        np.activeId = id;
        np.editorSyncTick++;
        persistStore("", "", "");
    }

    function selectByShortcut(oneBasedIndex) {
        var list = np.filteredNotes;
        var idx = oneBasedIndex - 1;
        if (idx >= 0 && idx < list.length)
            selectNote(list[idx].id);
    }

    function createNote() {
        if (np.dirty) flushCurrentNote();
        var now = Date.now();
        var id = "note_" + now.toString(36) + "_" + Math.floor(Math.random() * 1000).toString(36);
        var baseName = "Untitled";
        var n = 1;
        var title = baseName;
        var exists = function(t) {
            for (var i = 0; i < np.notes.length; i++)
                if (np.notes[i] && np.notes[i].title === t) return true;
            return false;
        };
        while (exists(title)) { n++; title = baseName + " " + n; }

        var copy = np.notes.slice();
        copy.unshift({ id: id, title: title, pinned: false, updated: now, content: "" });
        np.notes = copy;
        np.searchQuery = "";
        np.activeId = id;
        if (np.viewMode === "read") np.viewMode = "edit";
        np.editorSyncTick++;
        np.renamingTitle = false;
        np.renamingTitle = true;
        persistStore(id, "", "");
    }

    function renameNote(id, newTitle) {
        var clean = String(newTitle || "").trim();
        if (clean === "") clean = "Untitled";
        var copy = np.notes.slice();
        var changed = false;
        for (var i = 0; i < copy.length; i++) {
            if (copy[i] && copy[i].id === id) {
                if (copy[i].title !== clean) {
                    copy[i] = {
                        id: copy[i].id,
                        title: clean,
                        pinned: copy[i].pinned,
                        updated: Date.now(),
                        content: copy[i].content
                    };
                    changed = true;
                }
                break;
            }
        }
        if (changed) {
            np.notes = copy;
            persistStore("", "", "");
        }
    }

    function togglePinNote(id) {
        var copy = np.notes.slice();
        for (var i = 0; i < copy.length; i++) {
            if (copy[i] && copy[i].id === id) {
                copy[i] = {
                    id: copy[i].id,
                    title: copy[i].title,
                    pinned: !copy[i].pinned,
                    updated: copy[i].updated,
                    content: copy[i].content
                };
                np.notes = copy;
                persistStore("", "", "");
                showToast(copy[i].pinned ? "Pinned note" : "Unpinned note", false);
                return;
            }
        }
    }

    function deleteNote(id) {
        if (np.notes.length <= 1) {
            // Clear the last remaining note instead of leaving an empty store
            var only = np.notes[0];
            if (!only) return;
            np.lastDeleted = {
                wasClear: true,
                note: { id: only.id, title: only.title, pinned: only.pinned, updated: only.updated, content: only.content }
            };
            updateActiveContent("", true);
            undoTimer.restart();
            showToast("Cleared note", false);
            np.editorSyncTick++;
            return;
        }

        var idx = -1;
        for (var i = 0; i < np.notes.length; i++) {
            if (np.notes[i] && np.notes[i].id === id) { idx = i; break; }
        }
        if (idx === -1) return;

        var removed = np.notes[idx];
        np.lastDeleted = {
            wasClear: false,
            note: { id: removed.id, title: removed.title, pinned: removed.pinned, updated: removed.updated, content: removed.content }
        };

        var copy = np.notes.slice();
        copy.splice(idx, 1);
        np.notes = copy;

        if (np.activeId === id) {
            var list = np.filteredNotes;
            np.activeId = list.length > 0 ? list[0].id : copy[0].id;
            np.editorSyncTick++;
        }
        persistStore("", "", id);
        undoTimer.restart();
    }

    function undoDelete() {
        if (!np.lastDeleted || !np.lastDeleted.note) return;
        var saved = np.lastDeleted;
        np.lastDeleted = null;
        undoTimer.stop();
        if (saved.wasClear) {
            var copy = np.notes.slice();
            for (var i = 0; i < copy.length; i++) {
                if (copy[i] && copy[i].id === saved.note.id) {
                    copy[i] = saved.note;
                    break;
                }
            }
            np.notes = copy;
            np.activeId = saved.note.id;
            np.editorSyncTick++;
            persistStore(saved.note.id, saved.note.content, "");
        } else {
            var list = np.notes.slice();
            list.unshift(saved.note);
            np.notes = list;
            np.activeId = saved.note.id;
            np.editorSyncTick++;
            persistStore(saved.note.id, saved.note.content, "");
        }
        showToast("Restored \"" + saved.note.title + "\"", true);
    }

    function toggleCheckboxAtLine(lineIndex) {
        var txt = np.activeContent;
        var lines = txt.split("\n");
        if (lineIndex < 0 || lineIndex >= lines.length) return;
        var line = lines[lineIndex];
        if (/^(\s*[-*]\s+\[)[ ](\].*)$/.test(line)) {
            lines[lineIndex] = line.replace(/^(\s*[-*]\s+\[)[ ](\].*)$/, "$1x$2");
        } else if (/^(\s*[-*]\s+\[)[xX](\].*)$/.test(line)) {
            lines[lineIndex] = line.replace(/^(\s*[-*]\s+\[)[xX](\].*)$/, "$1 $2");
        } else {
            return;
        }
        updateActiveContent(lines.join("\n"), true);
        np.editorSyncTick++;
    }

    function copyText(str, label) {
        copyProc.running = false;
        copyProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", String(str || "")];
        copyProc.running = true;
        showToast(label || "Copied", true);
    }

    function cycleViewMode() {
        if (np.viewMode === "edit") np.viewMode = "split";
        else if (np.viewMode === "split") np.viewMode = "read";
        else np.viewMode = "edit";
        persistStore("", "", "");
    }

    function setViewMode(m) {
        if (np.viewMode === m) return;
        np.viewMode = m;
        persistStore("", "", "");
    }

    function toggleSidebar() {
        np.sidebarOpen = !np.sidebarOpen;
        persistStore("", "", "");
    }

    function adjustFontSize(delta) {
        var next = delta === 0 ? 13 : Math.max(11, Math.min(18, np.editorFontSize + delta));
        if (next === np.editorFontSize) return;
        np.editorFontSize = next;
        persistStore("", "", "");
        showToast(next + "px", false);
    }

    // =====================================================================
    // HYPRLAND WINDOW STATE & FLOAT / TILE / PIN CONTROL
    // =====================================================================
    function normAddr(a) {
        if (!a || a === "") return "";
        return a.startsWith("0x") ? a : ("0x" + a);
    }

    function isNotesToplevel(t) {
        if (!t) return false;
        var title = String(t.title || "");
        var ipc = t.lastIpcObject || {};
        var initTitle = String(ipc.initialTitle || "");
        return title === "Notes" || title === "Notes Float" || initTitle === "Notes" || initTitle === "Notes Float";
    }

    function findNotesInfo() {
        Hyprland.refreshToplevels();
        var list = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        var active = Hyprland.activeToplevel;
        var activeAddr = (active && active.address) ? normAddr(active.address) : "";
        for (var i = 0; i < list.length; i++) {
            var t = list[i];
            if (!isNotesToplevel(t)) continue;
            var ipc = t.lastIpcObject || {};
            var addr = t.address ? normAddr(t.address) : "";
            var wsId = (t.workspace && t.workspace.id !== undefined) ? t.workspace.id : (ipc.workspace ? ipc.workspace.id : -1);
            return {
                address: addr,
                floating: !!ipc.floating,
                pinned: !!ipc.pinned,
                wsId: wsId,
                focused: (addr !== "" && addr === activeAddr)
            };
        }
        return null;
    }

    function syncHyprState() {
        if (!np.open) return;
        var info = findNotesInfo();
        if (!info) return;
        np.isWinFloating = info.floating;
        np.isWinPinned = info.pinned;
        np.winFocused = info.focused;
    }

    function runHyprEval(luaCode) {
        hyprProc.running = false;
        hyprProc.command = ["hyprctl", "eval", luaCode];
        hyprProc.running = true;
    }

    function toggleWindowFloat() {
        var info = findNotesInfo();
        if (!info || !info.address) return;
        var sel = "address:" + info.address;
        if (info.floating) {
            var cmd = "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); ";
            if (info.pinned) cmd += "hl.dispatch(hl.dsp.window.pin()); ";
            cmd += "hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))";
            runHyprEval(cmd);
            np.isWinFloating = false;
            np.isWinPinned = false;
            showToast("Tiled window", false);
        } else {
            runHyprEval(
                "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); " +
                "hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))"
            );
            np.isWinFloating = true;
            showToast("Floating window", true);
        }
    }

    function toggleWindowPin() {
        var info = findNotesInfo();
        if (!info || !info.address) return;
        var sel = "address:" + info.address;
        if (!info.floating) {
            runHyprEval(
                "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); " +
                "hl.dispatch(hl.dsp.window.float({ action = 'toggle' })); " +
                "hl.dispatch(hl.dsp.window.pin())"
            );
            np.isWinFloating = true;
            np.isWinPinned = true;
            showToast("Pinned across workspaces", true);
        } else {
            runHyprEval(
                "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); " +
                "hl.dispatch(hl.dsp.window.pin())"
            );
            np.isWinPinned = !info.pinned;
            showToast(np.isWinPinned ? "Pinned across workspaces" : "Unpinned", np.isWinPinned);
        }
    }

    function openInMode(asFloat) {
        np.launchFloating = !!asFloat;
        np.isWinFloating = !!asFloat;
        np.isWinPinned = false;
        np.renamingTitle = false;
        np.searchQuery = "";
        loadStore();
        np.open = true;
        hyprSyncTimer.restart();
    }

    function toggleFloat() {
        if (!np.open) {
            openInMode(true);
            return;
        }
        var info = findNotesInfo();
        if (!info || !info.address) {
            close();
            return;
        }
        var sel = "address:" + info.address;
        var curWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1;
        if (!info.floating) {
            // Switch open tiled Notes straight into floating on current workspace
            var cmd = "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); ";
            if (curWs > 0 && info.wsId !== curWs)
                cmd += "hl.dispatch(hl.dsp.window.move({ workspace = " + curWs + " })); ";
            cmd += "hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))";
            runHyprEval(cmd);
            np.isWinFloating = true;
            showToast("Floating window", true);
        } else if (curWs > 0 && info.wsId !== curWs && !info.pinned) {
            runHyprEval(
                "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); " +
                "hl.dispatch(hl.dsp.window.move({ workspace = " + curWs + " })); " +
                "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' }))"
            );
        } else if (!info.focused && !np.winFocused) {
            runHyprEval("hl.dispatch(hl.dsp.focus({ window = '" + sel + "' }))");
        } else {
            close();
        }
    }

    function toggleTiled() {
        if (!np.open) {
            openInMode(false);
            return;
        }
        var info = findNotesInfo();
        if (!info || !info.address) {
            close();
            return;
        }
        var sel = "address:" + info.address;
        var curWs = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1;
        if (info.floating) {
            var cmd = "hl.dispatch(hl.dsp.focus({ window = '" + sel + "' })); ";
            if (info.pinned) cmd += "hl.dispatch(hl.dsp.window.pin()); ";
            if (curWs > 0 && info.wsId !== curWs)
                cmd += "hl.dispatch(hl.dsp.window.move({ workspace = " + curWs + " })); ";
            cmd += "hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))";
            runHyprEval(cmd);
            np.isWinFloating = false;
            np.isWinPinned = false;
            showToast("Tiled window", false);
        } else if (!info.focused && !np.winFocused) {
            runHyprEval("hl.dispatch(hl.dsp.focus({ window = '" + sel + "' }))");
        } else {
            close();
        }
    }

    function toggle() {
        toggleFloat();
    }

    function close() {
        if (np.dirty) flushCurrentNote();
        np.renamingTitle = false;
        np.isWinPinned = false;
        np.winFocused = false;
        np.open = false;
    }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            if (np.open) np.syncHyprState();
        }
    }

    Timer {
        id: hyprSyncTimer
        interval: 90
        repeat: false
        onTriggered: np.syncHyprState()
    }

    Process {
        id: hyprProc
        running: false
        onExited: hyprSyncTimer.restart()
    }

    // =====================================================================
    // TIMERS & PROCESSES
    // =====================================================================
    Timer {
        id: autoSaveTimer
        interval: 450
        repeat: false
        onTriggered: if (np.dirty) np.flushCurrentNote()
    }

    Timer {
        id: toastTimer
        interval: 1400
        repeat: false
        onTriggered: np.toastText = ""
    }

    Timer {
        id: undoTimer
        interval: 6000
        repeat: false
        onTriggered: np.lastDeleted = null
    }

    Process {
        id: loadProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: np.applyLoadedStore(this.text)
        }
    }

    Process {
        id: saveProc
        running: false
        onExited: {
            if (np._saveQueued) {
                var nid = np._pendingSaveId;
                var body = np._pendingSaveContent;
                np._pendingSaveId = "";
                np._pendingSaveContent = "";
                np.persistStore(nid, body, "");
            }
        }
    }

    Process { id: copyProc; running: false }

    // =====================================================================
    // NATIVE FLOATING / TILEABLE XDG TOPLEVEL WINDOW (LazyLoaded = 0 KB idle)
    // =====================================================================
    LazyLoader {
        active: np.open

        FloatingWindow {
            id: notesWin
            title: np.launchFloating ? "Notes Float" : "Notes"
            implicitWidth: 920
            implicitHeight: 588
            minimumSize: Qt.size(520, 340)
            color: "#FF040406"
            visible: true

            onVisibleChanged: {
                if (!visible && np.open) {
                    if (np.dirty) np.flushCurrentNote();
                    np.renamingTitle = false;
                    np.isWinPinned = false;
                    np.winFocused = false;
                    np.open = false;
                }
            }

            Item {
                id: stage
                anchors.fill: parent

                Component.onCompleted: {
                    focusEditorOrStage();
                    hyprSyncTimer.restart();
                }

                function focusEditorOrStage() {
                    if (np.viewMode === "read") {
                        readKeySink.forceActiveFocus();
                    } else {
                        editor.forceActiveFocus();
                    }
                }

                // ── MAIN WINDOW SURFACE ──
                Rectangle {
                    id: notesCard
                    anchors.fill: parent
                    color: "#FF040406"
                    border.width: 0

                    // Absorb stray clicks inside window and restore key focus in Read mode
                    MouseArea {
                        anchors.fill: parent
                        onPressed: function(ev) {
                            if (np.viewMode === "read") readKeySink.forceActiveFocus();
                            ev.accepted = true;
                        }
                    }

                    // Shared global shortcut handler (returns true if consumed)
                    function handleGlobalKey(ev) {
                        var ctrl = !!(ev.modifiers & Qt.ControlModifier);
                        var shift = !!(ev.modifiers & Qt.ShiftModifier);
                        var alt = !!(ev.modifiers & Qt.AltModifier);

                        if (ctrl && !shift && !alt && ev.key === Qt.Key_N) {
                            np.createNote();
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key === Qt.Key_F) {
                            if (!np.sidebarOpen) np.toggleSidebar();
                            searchInput.forceActiveFocus();
                            searchInput.selectAll();
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && shift && !alt && ev.key === Qt.Key_F) {
                            np.toggleWindowFloat();
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key === Qt.Key_E) {
                            np.cycleViewMode();
                            stage.focusEditorOrStage();
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key === Qt.Key_Backslash) {
                            np.toggleSidebar();
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && shift && !alt && ev.key === Qt.Key_P) {
                            np.toggleWindowPin();
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key === Qt.Key_P) {
                            if (np.activeNote) np.togglePinNote(np.activeNote.id);
                            ev.accepted = true;
                            return true;
                        }
                        if ((ctrl && !shift && !alt && ev.key === Qt.Key_R) || (!ctrl && !shift && !alt && ev.key === Qt.Key_F2)) {
                            np.renamingTitle = true;
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && shift && !alt && ev.key === Qt.Key_C) {
                            if (editor.selectedText !== "") {
                                np.copyText(editor.selectedText, "Selection copied");
                            } else {
                                np.copyText(np.activeContent, "Note copied");
                            }
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && (ev.key === Qt.Key_Equal || ev.key === Qt.Key_Plus)) {
                            np.adjustFontSize(1);
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key === Qt.Key_Minus) {
                            np.adjustFontSize(-1);
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key === Qt.Key_0) {
                            np.adjustFontSize(0);
                            ev.accepted = true;
                            return true;
                        }
                        if (ctrl && !shift && !alt && ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) {
                            np.selectByShortcut(ev.key - Qt.Key_0);
                            stage.focusEditorOrStage();
                            ev.accepted = true;
                            return true;
                        }
                        return false;
                    }

                    // Key sink when in Read-only mode
                    Item {
                        id: readKeySink
                        focus: false
                        Keys.onEscapePressed: np.close()
                        Keys.onPressed: function(ev) {
                            if (notesCard.handleGlobalKey(ev)) return;
                            if (ev.key === Qt.Key_Down || ev.key === Qt.Key_J) {
                                previewFlick.contentY = Math.min(Math.max(0, previewFlick.contentHeight - previewFlick.height), previewFlick.contentY + 64);
                                ev.accepted = true;
                            } else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_K) {
                                previewFlick.contentY = Math.max(0, previewFlick.contentY - 64);
                                ev.accepted = true;
                            } else if (ev.key === Qt.Key_I || ev.key === Qt.Key_Return) {
                                np.setViewMode("edit");
                                editor.forceActiveFocus();
                                ev.accepted = true;
                            }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0

                        // =================================================
                        // LEFT SIDEBAR: SEARCH + NOTE LIST
                        // =================================================
                        Item {
                            id: sidebarPane
                            visible: np.sidebarOpen && notesWin.width >= 560
                            Layout.preferredWidth: Math.max(186, Math.min(228, Math.round(notesWin.width * 0.25)))
                            Layout.fillHeight: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 10

                                // Search + New Note row
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 32
                                        radius: np.innerRadius
                                        color: np.recessedBg
                                        border.width: 1
                                        border.color: searchInput.activeFocus ? np.accentColor : "#16FFFFFF"
                                        Behavior on border.color { ColorAnimation { duration: 120 } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 9
                                            anchors.rightMargin: 8
                                            spacing: 7

                                            Text {
                                                text: "󰍉"
                                                color: searchInput.activeFocus ? np.accentColor : np.fgMuted
                                                font.family: np.iconFont
                                                font.pixelSize: 13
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

                                                onTextChanged: {
                                                    if (np.searchQuery !== text)
                                                        np.searchQuery = text;
                                                }

                                                Connections {
                                                    target: np
                                                    function onSearchQueryChanged() {
                                                        if (searchInput.text !== np.searchQuery)
                                                            searchInput.text = np.searchQuery;
                                                    }
                                                }

                                                Keys.onEscapePressed: {
                                                    if (text !== "") {
                                                        text = "";
                                                    } else {
                                                        stage.focusEditorOrStage();
                                                    }
                                                }
                                                Keys.onReturnPressed: {
                                                    if (np.filteredNotes.length > 0)
                                                        np.selectNote(np.filteredNotes[0].id);
                                                    stage.focusEditorOrStage();
                                                }
                                                Keys.onDownPressed: {
                                                    var list = np.filteredNotes;
                                                    if (list.length === 0) return;
                                                    var cur = 0;
                                                    for (var i = 0; i < list.length; i++)
                                                        if (list[i].id === np.activeId) { cur = i; break; }
                                                    np.selectNote(list[(cur + 1) % list.length].id);
                                                }
                                                Keys.onUpPressed: {
                                                    var list = np.filteredNotes;
                                                    if (list.length === 0) return;
                                                    var cur = 0;
                                                    for (var i = 0; i < list.length; i++)
                                                        if (list[i].id === np.activeId) { cur = i; break; }
                                                    np.selectNote(list[(cur + list.length - 1) % list.length].id);
                                                }
                                                Keys.onPressed: function(ev) {
                                                    notesCard.handleGlobalKey(ev);
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    visible: searchInput.text === ""
                                                    text: "Search…"
                                                    color: np.fgMuted
                                                    font.family: np.uiFont
                                                    font.pixelSize: 12
                                                }
                                            }

                                            // Clear query x
                                            Text {
                                                visible: searchInput.text !== ""
                                                text: "✕"
                                                color: clearSearchMa.containsMouse ? np.fgPrimary : np.fgMuted
                                                font.family: np.uiFont
                                                font.pixelSize: 10
                                                MouseArea {
                                                    id: clearSearchMa
                                                    anchors.fill: parent
                                                    anchors.margins: -4
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        searchInput.text = "";
                                                        stage.focusEditorOrStage();
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // New Note button
                                    Rectangle {
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: np.innerRadius
                                        color: newNoteMa.containsMouse ? "#12FFFFFF" : np.recessedBg
                                        border.width: 1
                                        border.color: newNoteMa.containsMouse ? np.accentColor : "#18FFFFFF"
                                        Behavior on border.color { ColorAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "+"
                                            color: newNoteMa.containsMouse ? np.accentColor : np.fgPrimary
                                            font.family: np.monoFont
                                            font.pixelSize: 15
                                            font.weight: Font.Medium
                                        }

                                        MouseArea {
                                            id: newNoteMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: np.createNote()
                                        }
                                    }
                                }

                                // Scrollable flat borderless notes list
                                ListView {
                                    id: noteListView
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: np.filteredNotes
                                    spacing: 3
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    SlimScrollBar { target: noteListView }

                                    delegate: Rectangle {
                                        id: noteRow
                                        required property var modelData
                                        required property int index

                                        readonly property bool isAct: modelData.id === np.activeId
                                        readonly property bool isHov: rowHover.hovered
                                        readonly property string taskSum: np.noteTaskSummary(modelData.content)

                                        width: noteListView.width - (noteListView.contentHeight > noteListView.height + 1 ? 10 : 0)
                                        height: 50
                                        radius: np.innerRadius
                                        color: isAct ? np.activeRowBg : (isHov ? np.hoverBg : "transparent")
                                        Behavior on color { ColorAnimation { duration: 100 } }

                                        HoverHandler { id: rowHover }

                                        // 2px surgical left accent mark
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 2
                                            height: noteRow.isAct ? 26 : 0
                                            radius: 1
                                            color: np.accentColor
                                            Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutExpo } }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                np.selectNote(noteRow.modelData.id);
                                                stage.focusEditorOrStage();
                                            }
                                            onDoubleClicked: {
                                                np.selectNote(noteRow.modelData.id);
                                                np.renamingTitle = true;
                                            }
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 8
                                            anchors.topMargin: 7
                                            anchors.bottomMargin: 7
                                            spacing: 3

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 5

                                                Text {
                                                    visible: !!noteRow.modelData.pinned
                                                    text: "󰐃"
                                                    color: np.accentColor
                                                    font.family: np.iconFont
                                                    font.pixelSize: 10
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: noteRow.modelData.title
                                                    color: noteRow.isAct ? np.fgPrimary : "#C8C4BC"
                                                    font.family: np.uiFont
                                                    font.pixelSize: 12
                                                    font.weight: noteRow.isAct ? Font.DemiBold : Font.Medium
                                                    elide: Text.ElideRight
                                                }

                                                // Hover quick actions (Pin & Delete)
                                                RowLayout {
                                                    visible: noteRow.isHov
                                                    spacing: 4

                                                    Text {
                                                        text: "󰐃"
                                                        color: pinRowMa.containsMouse ? np.accentColor : (noteRow.modelData.pinned ? np.accentColor : np.fgMuted)
                                                        font.family: np.iconFont
                                                        font.pixelSize: 11
                                                        MouseArea {
                                                            id: pinRowMa
                                                            anchors.fill: parent
                                                            anchors.margins: -3
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: np.togglePinNote(noteRow.modelData.id)
                                                        }
                                                    }

                                                    Text {
                                                        text: "󰆴"
                                                        color: delRowMa.containsMouse ? np.dangerColor : np.fgMuted
                                                        font.family: np.iconFont
                                                        font.pixelSize: 11
                                                        MouseArea {
                                                            id: delRowMa
                                                            anchors.fill: parent
                                                            anchors.margins: -3
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: np.deleteNote(noteRow.modelData.id)
                                                        }
                                                    }
                                                }

                                                // Shortcut index 1..9 when not hovering
                                                Text {
                                                    visible: !noteRow.isHov && noteRow.index < 9
                                                    text: String(noteRow.index + 1)
                                                    color: "#44FFFFFF"
                                                    font.family: np.monoFont
                                                    font.pixelSize: 10
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: np.notePreviewLine(noteRow.modelData.content)
                                                    color: np.fgMuted
                                                    font.family: np.uiFont
                                                    font.pixelSize: 11
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    visible: noteRow.taskSum !== ""
                                                    text: noteRow.taskSum
                                                    color: np.accentColor
                                                    font.family: np.monoFont
                                                    font.pixelSize: 10
                                                }

                                                Text {
                                                    visible: noteRow.taskSum === ""
                                                    text: np.formatAge(noteRow.modelData.updated)
                                                    color: "#4AFFFFFF"
                                                    font.family: np.monoFont
                                                    font.pixelSize: 10
                                                }
                                            }
                                        }
                                    }

                                    // Empty search result hint
                                    Text {
                                        anchors.centerIn: parent
                                        visible: np.filteredNotes.length === 0
                                        text: "No matching notes"
                                        color: np.fgMuted
                                        font.family: np.uiFont
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            // 1px right vertical hairline divider
                            Rectangle {
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                width: 1
                                color: "#14FFFFFF"
                            }
                        }

                        // =================================================
                        // RIGHT WORKSPACE: HEADER + EDITOR/PREVIEW + FOOTER
                        // =================================================
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 0

                            // ── TOP HEADER BAR (ALSO DRAG HANDLE) ──
                            Item {
                                id: headerBar
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46

                                // Native compositor drag handle across empty header space
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.OpenHandCursor
                                    onPressed: notesWin.startSystemMove()
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 10

                                    // Sidebar toggle glyph
                                    Item {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰍜"
                                            color: sbBtnMa.containsMouse ? np.fgPrimary : (np.sidebarOpen ? "#B8B4AC" : np.fgMuted)
                                            font.family: np.iconFont
                                            font.pixelSize: 14
                                        }

                                        MouseArea {
                                            id: sbBtnMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: np.toggleSidebar()
                                        }
                                    }

                                    // Inline editable note title
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 28

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            visible: !np.renamingTitle
                                            text: np.activeTitle
                                            color: titleHoverMa.containsMouse ? "#FFFFFF" : np.fgPrimary
                                            font.family: np.uiFont
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight

                                            MouseArea {
                                                id: titleHoverMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.IBeamCursor
                                                onClicked: np.renamingTitle = true
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            visible: np.renamingTitle
                                            radius: np.innerRadius
                                            color: np.recessedBg
                                            border.width: 1
                                            border.color: np.accentColor

                                            TextInput {
                                                id: titleEdit
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: np.fgPrimary
                                                selectionColor: np.accentColor
                                                selectedTextColor: np.fgOnAccent
                                                font.family: np.uiFont
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                clip: true
                                                selectByMouse: true

                                                function commitRename() {
                                                    if (!np.renamingTitle) return;
                                                    if (np.activeNote) np.renameNote(np.activeNote.id, text);
                                                    np.renamingTitle = false;
                                                    stage.focusEditorOrStage();
                                                }

                                                Connections {
                                                    target: np
                                                    function onRenamingTitleChanged() {
                                                        if (np.renamingTitle) {
                                                            titleEdit.text = np.activeTitle;
                                                            titleEdit.forceActiveFocus();
                                                            titleEdit.selectAll();
                                                        }
                                                    }
                                                }

                                                Keys.onReturnPressed: commitRename()
                                                Keys.onEnterPressed: commitRename()
                                                Keys.onEscapePressed: {
                                                    np.renamingTitle = false;
                                                    stage.focusEditorOrStage();
                                                }
                                                onActiveFocusChanged: {
                                                    if (!activeFocus && np.renamingTitle)
                                                        commitRename();
                                                }
                                            }
                                        }
                                    }

                                    // Minimal 2px Underline Mode Switcher: Edit | Split | Read
                                    Item {
                                        id: modeTabs
                                        Layout.preferredWidth: 150
                                        Layout.preferredHeight: 30

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: 1
                                            color: "#14FFFFFF"
                                        }

                                        Rectangle {
                                            x: np.viewTabIndex * (modeTabs.width / 3)
                                            anchors.bottom: parent.bottom
                                            width: Math.round(modeTabs.width / 3)
                                            height: 2
                                            color: np.accentColor
                                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutExpo } }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            spacing: 0

                                            Repeater {
                                                model: np.viewTabs
                                                delegate: Item {
                                                    required property var modelData
                                                    required property int index
                                                    readonly property bool isAct: np.viewMode === modelData.id
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData.label
                                                        color: parent.isAct ? np.fgPrimary : (mMa.containsMouse ? np.fgPrimary : np.fgMuted)
                                                        font.family: np.uiFont
                                                        font.pixelSize: 12
                                                        font.weight: parent.isAct ? Font.DemiBold : Font.Normal
                                                        Behavior on color { ColorAnimation { duration: 110 } }
                                                    }

                                                    MouseArea {
                                                        id: mMa
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            np.setViewMode(modelData.id);
                                                            stage.focusEditorOrStage();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Checklist insert action
                                    Rectangle {
                                        visible: np.viewMode !== "read"
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 26
                                        radius: np.innerRadius
                                        color: taskBtnMa.containsMouse ? "#12FFFFFF" : "transparent"
                                        border.width: 1
                                        border.color: taskBtnMa.containsMouse ? "#28FFFFFF" : "#16FFFFFF"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰄲"
                                            color: taskBtnMa.containsMouse ? np.accentColor : np.fgMuted
                                            font.family: np.iconFont
                                            font.pixelSize: 13
                                        }

                                        MouseArea {
                                            id: taskBtnMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                editor.toggleCheckboxOnCurrentLine();
                                                editor.forceActiveFocus();
                                            }
                                        }
                                    }

                                    // Copy all button
                                    Rectangle {
                                        Layout.preferredWidth: copyLbl.implicitWidth + 16
                                        Layout.preferredHeight: 26
                                        radius: np.innerRadius
                                        color: copyMa.containsMouse ? "#12FFFFFF" : "transparent"
                                        border.width: 1
                                        border.color: copyMa.containsMouse ? "#28FFFFFF" : "#16FFFFFF"

                                        Text {
                                            id: copyLbl
                                            anchors.centerIn: parent
                                            text: "Copy"
                                            color: copyMa.containsMouse ? np.fgPrimary : np.fgMuted
                                            font.family: np.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                        }

                                        MouseArea {
                                            id: copyMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: np.copyText(np.activeContent, "Note copied")
                                        }
                                    }

                                    // Float / Tile toggle (editorial hairline style)
                                    Rectangle {
                                        Layout.preferredWidth: ftLbl.implicitWidth + 14
                                        Layout.preferredHeight: 26
                                        radius: np.innerRadius
                                        color: ftMa.containsMouse ? "#12FFFFFF" : "transparent"
                                        border.width: 1
                                        border.color: ftMa.containsMouse ? "#28FFFFFF" : "#16FFFFFF"

                                        Text {
                                            id: ftLbl
                                            anchors.centerIn: parent
                                            text: np.isWinFloating ? "TILE" : "FLOAT"
                                            color: ftMa.containsMouse ? np.fgPrimary : np.fgMuted
                                            font.family: np.monoFont
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                        }

                                        MouseArea {
                                            id: ftMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: np.toggleWindowFloat()
                                        }
                                    }

                                    // Native Hyprland Pin toggle (editorial hairline style)
                                    Rectangle {
                                        Layout.preferredWidth: pinLbl.implicitWidth + 14
                                        Layout.preferredHeight: 26
                                        radius: np.innerRadius
                                        color: np.isWinPinned ? np.recessedBg : (pinOpenMa.containsMouse ? "#12FFFFFF" : "transparent")
                                        border.width: 1
                                        border.color: np.isWinPinned ? np.accentColor : (pinOpenMa.containsMouse ? "#28FFFFFF" : "#16FFFFFF")
                                        Behavior on border.color { ColorAnimation { duration: 120 } }

                                        Text {
                                            id: pinLbl
                                            anchors.centerIn: parent
                                            text: np.isWinPinned ? "PIN ON" : "PIN"
                                            color: np.isWinPinned ? np.accentColor : (pinOpenMa.containsMouse ? np.fgPrimary : np.fgMuted)
                                            font.family: np.monoFont
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                        }

                                        MouseArea {
                                            id: pinOpenMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: np.toggleWindowPin()
                                        }
                                    }

                                    // Close glyph
                                    Item {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            color: closeMa.containsMouse ? np.fgPrimary : np.fgMuted
                                            font.family: np.uiFont
                                            font.pixelSize: 12
                                        }

                                        MouseArea {
                                            id: closeMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: np.close()
                                        }
                                    }
                                }

                                // 1px bottom hairline
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: "#14FFFFFF"
                                }
                            }

                            // ── WORKSPACE BODY: EDITOR + OPTIONAL LIVE PREVIEW ──
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 0

                                // ── EDITOR PANE ──
                                Rectangle {
                                    id: editorPane
                                    visible: np.viewMode === "edit" || np.viewMode === "split"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    color: np.recessedBg

                                    // Clicking empty space below text focuses editor cleanly
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.IBeamCursor
                                        onPressed: function(ev) {
                                            editor.forceActiveFocus();
                                            editor.cursorPosition = editor.length;
                                            ev.accepted = false;
                                        }
                                    }

                                    Flickable {
                                        id: editFlick
                                        anchors.fill: parent
                                        anchors.leftMargin: 16
                                        anchors.rightMargin: 8
                                        anchors.topMargin: 14
                                        anchors.bottomMargin: 12
                                        contentWidth: width
                                        contentHeight: Math.max(height, editor.paintedHeight + 48)
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        TextEdit {
                                            id: editor
                                            width: editFlick.width - 12
                                            height: Math.max(editFlick.height, paintedHeight + 48)
                                            color: np.fgPrimary
                                            selectionColor: np.accentColor
                                            selectedTextColor: np.fgOnAccent
                                            font.family: np.monoFont
                                            font.pixelSize: np.editorFontSize
                                            wrapMode: TextEdit.Wrap
                                            selectByMouse: true
                                            tabStopDistance: 24

                                            function syncFromStore() {
                                                var target = np.activeContent;
                                                if (editor.text !== target) {
                                                    var prevPos = editor.cursorPosition;
                                                    np._syncingEditor = true;
                                                    editor.text = target;
                                                    editor.cursorPosition = Math.min(prevPos, target.length);
                                                    np._syncingEditor = false;
                                                }
                                            }

                                            Component.onCompleted: syncFromStore()

                                            Connections {
                                                target: np
                                                function onEditorSyncTickChanged() {
                                                    editor.syncFromStore();
                                                }
                                            }

                                            onTextChanged: {
                                                if (np._syncingEditor) return;
                                                np.updateActiveContent(text, false);
                                            }

                                            onCursorRectangleChanged: {
                                                if (cursorRectangle.y < editFlick.contentY) {
                                                    editFlick.contentY = Math.max(0, cursorRectangle.y - 6);
                                                } else if (cursorRectangle.y + cursorRectangle.height > editFlick.contentY + editFlick.height) {
                                                    editFlick.contentY = Math.max(0, cursorRectangle.y + cursorRectangle.height - editFlick.height + 12);
                                                }
                                            }

                                            // ── SMART EDITING HELPERS ──
                                            function lineBoundsAt(pos) {
                                                var t = editor.text;
                                                var p = Math.max(0, Math.min(t.length, pos));
                                                var start = t.lastIndexOf("\n", p - 1);
                                                start = (start === -1) ? 0 : start + 1;
                                                var end = t.indexOf("\n", p);
                                                if (end === -1) end = t.length;
                                                return { start: start, end: end, line: t.slice(start, end) };
                                            }

                                            function replaceRange(start, end, replacement, newCursor) {
                                                var t = editor.text;
                                                var next = t.slice(0, start) + replacement + t.slice(end);
                                                editor.text = next;
                                                editor.cursorPosition = Math.max(0, Math.min(next.length, newCursor));
                                            }

                                            function toggleCheckboxOnCurrentLine() {
                                                var b = lineBoundsAt(editor.cursorPosition);
                                                var line = b.line;
                                                var cur = editor.cursorPosition;
                                                var rep = line;
                                                var delta = 0;

                                                if (/^(\s*[-*]\s+\[)[ ](\].*)$/.test(line)) {
                                                    rep = line.replace(/^(\s*[-*]\s+\[)[ ](\].*)$/, "$1x$2");
                                                } else if (/^(\s*[-*]\s+\[)[xX](\].*)$/.test(line)) {
                                                    rep = line.replace(/^(\s*[-*]\s+\[)[xX](\].*)$/, "$1 $2");
                                                } else if (/^(\s*)[-*]\s+(.*)$/.test(line)) {
                                                    rep = line.replace(/^(\s*)[-*]\s+(.*)$/, "$1- [ ] $2");
                                                    delta = 4;
                                                } else {
                                                    var ws = line.match(/^(\s*)(.*)$/);
                                                    rep = ws[1] + "- [ ] " + ws[2];
                                                    delta = 6;
                                                }
                                                replaceRange(b.start, b.end, rep, cur + delta);
                                            }

                                            function handleSmartEnter() {
                                                var pos = editor.cursorPosition;
                                                if (editor.selectionStart !== editor.selectionEnd) {
                                                    replaceRange(editor.selectionStart, editor.selectionEnd, "\n", editor.selectionStart + 1);
                                                    return true;
                                                }
                                                var b = lineBoundsAt(pos);
                                                var before = editor.text.slice(b.start, pos);

                                                // Checklist continuation
                                                var tm = before.match(/^(\s*)([-*])\s+\[[ xX]\]\s*(.*)$/);
                                                if (tm) {
                                                    if (tm[3] === "" && pos === b.end) {
                                                        replaceRange(b.start, b.end, "", b.start);
                                                    } else {
                                                        var insT = "\n" + tm[1] + tm[2] + " [ ] ";
                                                        replaceRange(pos, pos, insT, pos + insT.length);
                                                    }
                                                    return true;
                                                }

                                                // Bullet list continuation
                                                var bm = before.match(/^(\s*)([-*])\s+(.*)$/);
                                                if (bm) {
                                                    if (bm[3] === "" && pos === b.end) {
                                                        replaceRange(b.start, b.end, "", b.start);
                                                    } else {
                                                        var insB = "\n" + bm[1] + bm[2] + " ";
                                                        replaceRange(pos, pos, insB, pos + insB.length);
                                                    }
                                                    return true;
                                                }

                                                // Ordered list continuation
                                                var om = before.match(/^(\s*)(\d+)\.\s+(.*)$/);
                                                if (om) {
                                                    if (om[3] === "" && pos === b.end) {
                                                        replaceRange(b.start, b.end, "", b.start);
                                                    } else {
                                                        var nextNum = parseInt(om[2], 10) + 1;
                                                        var insO = "\n" + om[1] + nextNum + ". ";
                                                        replaceRange(pos, pos, insO, pos + insO.length);
                                                    }
                                                    return true;
                                                }
                                                return false;
                                            }

                                            function indentLines(dedent) {
                                                var selStart = editor.selectionStart;
                                                var selEnd = editor.selectionEnd;
                                                if (selStart === selEnd && !dedent) {
                                                    replaceRange(selStart, selEnd, "  ", selStart + 2);
                                                    return;
                                                }
                                                var bStart = lineBoundsAt(selStart).start;
                                                var bEnd = lineBoundsAt(selEnd).end;
                                                var chunk = editor.text.slice(bStart, bEnd);
                                                var lines = chunk.split("\n");
                                                var deltaFirst = 0;
                                                var deltaTotal = 0;
                                                for (var i = 0; i < lines.length; i++) {
                                                    if (dedent) {
                                                        var rem = 0;
                                                        if (lines[i].startsWith("  ")) { lines[i] = lines[i].slice(2); rem = 2; }
                                                        else if (lines[i].startsWith(" ") || lines[i].startsWith("\t")) { lines[i] = lines[i].slice(1); rem = 1; }
                                                        if (i === 0) deltaFirst = -rem;
                                                        deltaTotal -= rem;
                                                    } else {
                                                        lines[i] = "  " + lines[i];
                                                        if (i === 0) deltaFirst = 2;
                                                        deltaTotal += 2;
                                                    }
                                                }
                                                var rep = lines.join("\n");
                                                var next = editor.text.slice(0, bStart) + rep + editor.text.slice(bEnd);
                                                editor.text = next;
                                                if (selStart === selEnd) {
                                                    editor.cursorPosition = Math.max(bStart, selStart + deltaFirst);
                                                } else {
                                                    editor.select(Math.max(bStart, selStart + deltaFirst), Math.max(bStart, selEnd + deltaTotal));
                                                }
                                            }

                                            function moveCurrentLine(dir) {
                                                var t = editor.text;
                                                var lines = t.split("\n");
                                                var pos = editor.cursorPosition;
                                                var curLineIdx = t.slice(0, pos).split("\n").length - 1;
                                                var targetIdx = curLineIdx + dir;
                                                if (targetIdx < 0 || targetIdx >= lines.length) return;
                                                var col = pos - lineBoundsAt(pos).start;
                                                var tmp = lines[curLineIdx];
                                                lines[curLineIdx] = lines[targetIdx];
                                                lines[targetIdx] = tmp;
                                                var next = lines.join("\n");
                                                var newLineStart = 0;
                                                for (var i = 0; i < targetIdx; i++) newLineStart += lines[i].length + 1;
                                                editor.text = next;
                                                editor.cursorPosition = Math.min(next.length, newLineStart + Math.min(col, lines[targetIdx].length));
                                            }

                                            function wrapSelection(prefix, suffix) {
                                                var s = editor.selectionStart;
                                                var e = editor.selectionEnd;
                                                if (s === e) {
                                                    replaceRange(s, e, prefix + suffix, s + prefix.length);
                                                } else {
                                                    var inner = editor.text.slice(s, e);
                                                    var rep = prefix + inner + suffix;
                                                    var next = editor.text.slice(0, s) + rep + editor.text.slice(e);
                                                    editor.text = next;
                                                    editor.select(s + prefix.length, s + prefix.length + inner.length);
                                                }
                                            }

                                            Keys.onEscapePressed: np.close()

                                            Keys.onReturnPressed: function(ev) {
                                                if (!(ev.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier))) {
                                                    if (handleSmartEnter()) {
                                                        ev.accepted = true;
                                                        return;
                                                    }
                                                }
                                                ev.accepted = false;
                                            }

                                            Keys.onEnterPressed: function(ev) {
                                                if (!(ev.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier))) {
                                                    if (handleSmartEnter()) {
                                                        ev.accepted = true;
                                                        return;
                                                    }
                                                }
                                                ev.accepted = false;
                                            }

                                            Keys.onTabPressed: function(ev) {
                                                indentLines(!!(ev.modifiers & Qt.ShiftModifier));
                                                ev.accepted = true;
                                            }

                                            Keys.onBacktabPressed: function(ev) {
                                                indentLines(true);
                                                ev.accepted = true;
                                            }

                                            Keys.onPressed: function(ev) {
                                                if (notesCard.handleGlobalKey(ev)) return;
                                                var ctrl = !!(ev.modifiers & Qt.ControlModifier);
                                                var shift = !!(ev.modifiers & Qt.ShiftModifier);
                                                var alt = !!(ev.modifiers & Qt.AltModifier);

                                                if (ctrl && !shift && !alt && ev.key === Qt.Key_L) {
                                                    toggleCheckboxOnCurrentLine();
                                                    ev.accepted = true;
                                                } else if (ctrl && !shift && !alt && ev.key === Qt.Key_B) {
                                                    wrapSelection("**", "**");
                                                    ev.accepted = true;
                                                } else if (ctrl && !shift && !alt && ev.key === Qt.Key_K) {
                                                    wrapSelection("`", "`");
                                                    ev.accepted = true;
                                                } else if (alt && !ctrl && !shift && ev.key === Qt.Key_C) {
                                                    var b = lineBoundsAt(editor.cursorPosition);
                                                    if (b.line !== "") np.copyText(b.line, "Line copied");
                                                    ev.accepted = true;
                                                } else if (alt && !ctrl && !shift && ev.key === Qt.Key_Up) {
                                                    moveCurrentLine(-1);
                                                    ev.accepted = true;
                                                } else if (alt && !ctrl && !shift && ev.key === Qt.Key_Down) {
                                                    moveCurrentLine(1);
                                                    ev.accepted = true;
                                                }
                                            }

                                            // Placeholder text
                                            Text {
                                                visible: editor.text === ""
                                                text: "Start typing…\n\n- [ ] Press Ctrl+L for a checklist\n- Enter auto-continues lists & tasks\n- Ctrl+E switches Edit / Split / Read"
                                                color: "#44FFFFFF"
                                                font.family: np.monoFont
                                                font.pixelSize: Math.max(11, np.editorFontSize - 1)
                                                lineHeight: 1.5
                                            }
                                        }

                                        SlimScrollBar { target: editFlick }
                                    }
                                }

                                // 1px center divider in Split mode
                                Rectangle {
                                    visible: np.viewMode === "split"
                                    Layout.preferredWidth: 1
                                    Layout.fillHeight: true
                                    color: "#14FFFFFF"
                                }

                                // ── LIVE INTERACTIVE MARKDOWN PREVIEW PANE ──
                                Rectangle {
                                    id: previewPane
                                    visible: np.viewMode === "split" || np.viewMode === "read"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    color: "#FF050507"

                                    Flickable {
                                        id: previewFlick
                                        anchors.fill: parent
                                        anchors.leftMargin: 18
                                        anchors.rightMargin: 10
                                        anchors.topMargin: 14
                                        anchors.bottomMargin: 14
                                        contentWidth: width
                                        contentHeight: previewCol.implicitHeight + 24
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        Column {
                                            id: previewCol
                                            width: previewFlick.width - 12
                                            spacing: 8

                                            Repeater {
                                                model: np.parsedBlocks

                                                delegate: Item {
                                                    id: blk
                                                    required property var modelData
                                                    required property int index

                                                    width: previewCol.width
                                                    implicitHeight: {
                                                        if (modelData.kind === "hr") return 14;
                                                        if (modelData.kind === "code") return codeBox.implicitHeight;
                                                        if (modelData.kind === "task") return taskRow.implicitHeight;
                                                        if (modelData.kind === "bullet" || modelData.kind === "ordered") return listRow.implicitHeight;
                                                        if (modelData.kind === "quote") return quoteBox.implicitHeight;
                                                        if (modelData.kind === "h1" || modelData.kind === "h2" || modelData.kind === "h3") return headCol.implicitHeight;
                                                        return paraTxt.implicitHeight;
                                                    }
                                                    height: implicitHeight

                                                    // Headings
                                                    Column {
                                                        id: headCol
                                                        visible: blk.modelData.kind === "h1" || blk.modelData.kind === "h2" || blk.modelData.kind === "h3"
                                                        width: parent.width
                                                        spacing: 6
                                                        topPadding: blk.index === 0 ? 0 : 6

                                                        Text {
                                                            width: parent.width
                                                            text: blk.modelData.rich || ""
                                                            textFormat: Text.StyledText
                                                            wrapMode: Text.Wrap
                                                            color: np.fgPrimary
                                                            font.family: np.uiFont
                                                            font.pixelSize: blk.modelData.kind === "h1" ? 19 : (blk.modelData.kind === "h2" ? 15 : 13)
                                                            font.weight: Font.Bold
                                                        }

                                                        Rectangle {
                                                            visible: blk.modelData.kind === "h1"
                                                            width: parent.width
                                                            height: 1
                                                            color: "#16FFFFFF"
                                                        }
                                                    }

                                                    // Paragraph
                                                    Text {
                                                        id: paraTxt
                                                        visible: blk.modelData.kind === "para"
                                                        width: parent.width
                                                        text: blk.modelData.rich || ""
                                                        textFormat: Text.StyledText
                                                        wrapMode: Text.Wrap
                                                        color: "#DCD8D0"
                                                        font.family: np.uiFont
                                                        font.pixelSize: np.editorFontSize
                                                        lineHeight: 1.45
                                                    }

                                                    // Interactive Checklist Row
                                                    RowLayout {
                                                        id: taskRow
                                                        visible: blk.modelData.kind === "task"
                                                        width: parent.width
                                                        spacing: 9

                                                        Item {
                                                            visible: (blk.modelData.indent || 0) > 0
                                                            Layout.preferredWidth: (blk.modelData.indent || 0) * 16
                                                            Layout.preferredHeight: 1
                                                        }

                                                        // Clickable precision square checkbox
                                                        Rectangle {
                                                            Layout.preferredWidth: 15
                                                            Layout.preferredHeight: 15
                                                            Layout.alignment: Qt.AlignTop
                                                            Layout.topMargin: 2
                                                            radius: 2
                                                            color: blk.modelData.checked ? np.accentColor : np.recessedBg
                                                            border.width: 1
                                                            border.color: blk.modelData.checked ? np.accentColor : (chkMa.containsMouse ? np.accentColor : "#3AFFFFFF")
                                                            Behavior on color { ColorAnimation { duration: 100 } }
                                                            Behavior on border.color { ColorAnimation { duration: 100 } }

                                                            Text {
                                                                anchors.centerIn: parent
                                                                visible: !!blk.modelData.checked
                                                                text: "✓"
                                                                color: np.fgOnAccent
                                                                font.family: np.uiFont
                                                                font.pixelSize: 10
                                                                font.weight: Font.Bold
                                                            }

                                                            MouseArea {
                                                                id: chkMa
                                                                anchors.fill: parent
                                                                anchors.margins: -4
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: np.toggleCheckboxAtLine(blk.modelData.lineIndex)
                                                            }
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: blk.modelData.rich || ""
                                                            textFormat: Text.StyledText
                                                            wrapMode: Text.Wrap
                                                            color: blk.modelData.checked ? np.fgMuted : "#E8E4DC"
                                                            font.family: np.uiFont
                                                            font.pixelSize: np.editorFontSize
                                                            font.strikeout: !!blk.modelData.checked
                                                            lineHeight: 1.4

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: np.toggleCheckboxAtLine(blk.modelData.lineIndex)
                                                            }
                                                        }
                                                    }

                                                    // Bullet / Ordered List Row
                                                    RowLayout {
                                                        id: listRow
                                                        visible: blk.modelData.kind === "bullet" || blk.modelData.kind === "ordered"
                                                        width: parent.width
                                                        spacing: 8

                                                        Item {
                                                            visible: (blk.modelData.indent || 0) > 0
                                                            Layout.preferredWidth: (blk.modelData.indent || 0) * 16
                                                            Layout.preferredHeight: 1
                                                        }

                                                        Text {
                                                            Layout.alignment: Qt.AlignTop
                                                            text: blk.modelData.kind === "ordered" ? ((blk.modelData.num || "1") + ".") : "—"
                                                            color: np.accentColor
                                                            font.family: np.monoFont
                                                            font.pixelSize: Math.max(11, np.editorFontSize - 1)
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: blk.modelData.rich || ""
                                                            textFormat: Text.StyledText
                                                            wrapMode: Text.Wrap
                                                            color: "#DCD8D0"
                                                            font.family: np.uiFont
                                                            font.pixelSize: np.editorFontSize
                                                            lineHeight: 1.4
                                                        }
                                                    }

                                                    // Fenced Code Block + 1-Click Copy Button
                                                    Rectangle {
                                                        id: codeBox
                                                        visible: blk.modelData.kind === "code"
                                                        width: parent.width
                                                        implicitHeight: codeCol.implicitHeight + 18
                                                        radius: np.innerRadius
                                                        color: np.recessedBg
                                                        border.width: 1
                                                        border.color: "#18FFFFFF"

                                                        ColumnLayout {
                                                            id: codeCol
                                                            anchors.fill: parent
                                                            anchors.margins: 9
                                                            spacing: 6

                                                            RowLayout {
                                                                Layout.fillWidth: true
                                                                spacing: 6

                                                                Text {
                                                                    text: (blk.modelData.lang && blk.modelData.lang !== "") ? blk.modelData.lang : "code"
                                                                    color: np.fgMuted
                                                                    font.family: np.monoFont
                                                                    font.pixelSize: 10
                                                                }

                                                                Item { Layout.fillWidth: true }

                                                                Rectangle {
                                                                    Layout.preferredWidth: codeCopyLbl.implicitWidth + 12
                                                                    Layout.preferredHeight: 20
                                                                    radius: np.innerRadius
                                                                    color: codeCopyMa.containsMouse ? "#14FFFFFF" : "transparent"
                                                                    border.width: 1
                                                                    border.color: codeCopyMa.containsMouse ? np.accentColor : "#1AFFFFFF"

                                                                    Text {
                                                                        id: codeCopyLbl
                                                                        anchors.centerIn: parent
                                                                        text: "Copy"
                                                                        color: codeCopyMa.containsMouse ? np.accentColor : np.fgMuted
                                                                        font.family: np.monoFont
                                                                        font.pixelSize: 10
                                                                    }

                                                                    MouseArea {
                                                                        id: codeCopyMa
                                                                        anchors.fill: parent
                                                                        hoverEnabled: true
                                                                        cursorShape: Qt.PointingHandCursor
                                                                        onClicked: np.copyText(blk.modelData.raw || "", "Code copied")
                                                                    }
                                                                }
                                                            }

                                                            Text {
                                                                Layout.fillWidth: true
                                                                text: blk.modelData.raw || ""
                                                                color: np.fgPrimary
                                                                font.family: np.monoFont
                                                                font.pixelSize: Math.max(11, np.editorFontSize - 1)
                                                                wrapMode: Text.WrapAnywhere
                                                                lineHeight: 1.35
                                                            }
                                                        }
                                                    }

                                                    // Blockquote
                                                    RowLayout {
                                                        id: quoteBox
                                                        visible: blk.modelData.kind === "quote"
                                                        width: parent.width
                                                        spacing: 10

                                                        Rectangle {
                                                            Layout.preferredWidth: 2
                                                            Layout.fillHeight: true
                                                            color: np.accentColor
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: blk.modelData.rich || ""
                                                            textFormat: Text.StyledText
                                                            wrapMode: Text.Wrap
                                                            color: "#B4B0A8"
                                                            font.family: np.uiFont
                                                            font.pixelSize: np.editorFontSize
                                                            font.italic: true
                                                            lineHeight: 1.4
                                                        }
                                                    }

                                                    // Horizontal Rule
                                                    Rectangle {
                                                        visible: blk.modelData.kind === "hr"
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: parent.width
                                                        height: 1
                                                        color: "#1AFFFFFF"
                                                    }
                                                }
                                            }
                                        }

                                        SlimScrollBar { target: previewFlick }
                                    }

                                    // Empty preview state
                                    Text {
                                        anchors.centerIn: parent
                                        visible: np.parsedBlocks.length === 0
                                        text: "Nothing to preview yet"
                                        color: "#44FFFFFF"
                                        font.family: np.uiFont
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            // ── FOOTER STATUS & SHORTCUTS BAR ──
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                color: "transparent"

                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 1
                                    color: "#14FFFFFF"
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    spacing: 12

                                    // Status / Toast / Undo Delete
                                    RowLayout {
                                        spacing: 8

                                        Text {
                                            visible: np.toastText !== ""
                                            text: np.toastText
                                            color: np.toastAccent ? np.accentColor : np.fgPrimary
                                            font.family: np.monoFont
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            visible: np.toastText === ""
                                            text: np.dirty ? "saving…" : (np.activeStats.words + "w · " + np.activeStats.lines + "L")
                                            color: np.dirty ? np.accentColor : np.fgMuted
                                            font.family: np.monoFont
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            visible: np.toastText === "" && np.activeStats.totalTasks > 0
                                            text: "󰄲 " + np.activeStats.doneTasks + "/" + np.activeStats.totalTasks
                                            color: np.activeStats.doneTasks === np.activeStats.totalTasks ? np.accentColor : np.fgMuted
                                            font.family: np.monoFont
                                            font.pixelSize: 11
                                        }

                                        // Undo delete inline button
                                        Rectangle {
                                            visible: np.lastDeleted !== null
                                            Layout.preferredWidth: undoLbl.implicitWidth + 14
                                            Layout.preferredHeight: 20
                                            radius: np.innerRadius
                                            color: undoMa.containsMouse ? "#16FFFFFF" : np.recessedBg
                                            border.width: 1
                                            border.color: np.accentColor

                                            Text {
                                                id: undoLbl
                                                anchors.centerIn: parent
                                                text: "Undo delete"
                                                color: np.accentColor
                                                font.family: np.monoFont
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                            }

                                            MouseArea {
                                                id: undoMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: np.undoDelete()
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Subtle keybind cheat strip (hides gracefully on narrow tiles)
                                    Text {
                                        visible: notesWin.width >= 680
                                        text: "^N new  ^F find  ^L task  ^E view  ^1-9 jump  ^⇧P pin"
                                        color: "#4CFFFFFF"
                                        font.family: np.monoFont
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }

                    // ── NATIVE COMPOSITOR RESIZE HANDLES (FLOATING MODE) ──
                    MouseArea {
                        visible: np.isWinFloating
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        width: 5
                        z: 30
                        cursorShape: Qt.SizeHorCursor
                        onPressed: notesWin.startSystemResize(Qt.LeftEdge)
                    }

                    MouseArea {
                        visible: np.isWinFloating
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        width: 5
                        z: 30
                        cursorShape: Qt.SizeHorCursor
                        onPressed: notesWin.startSystemResize(Qt.RightEdge)
                    }

                    MouseArea {
                        visible: np.isWinFloating
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        height: 5
                        z: 30
                        cursorShape: Qt.SizeVerCursor
                        onPressed: notesWin.startSystemResize(Qt.TopEdge)
                    }

                    MouseArea {
                        visible: np.isWinFloating
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        height: 5
                        z: 30
                        cursorShape: Qt.SizeVerCursor
                        onPressed: notesWin.startSystemResize(Qt.BottomEdge)
                    }

                    MouseArea {
                        visible: np.isWinFloating
                        anchors.top: parent.top
                        anchors.left: parent.left
                        width: 10
                        height: 10
                        z: 31
                        cursorShape: Qt.SizeFDiagCursor
                        onPressed: notesWin.startSystemResize(Qt.TopEdge | Qt.LeftEdge)
                    }

                    MouseArea {
                        visible: np.isWinFloating
                        anchors.top: parent.top
                        anchors.right: parent.right
                        width: 10
                        height: 10
                        z: 31
                        cursorShape: Qt.SizeBDiagCursor
                        onPressed: notesWin.startSystemResize(Qt.TopEdge | Qt.RightEdge)
                    }

                    MouseArea {
                        visible: np.isWinFloating
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        width: 10
                        height: 10
                        z: 31
                        cursorShape: Qt.SizeBDiagCursor
                        onPressed: notesWin.startSystemResize(Qt.BottomEdge | Qt.LeftEdge)
                    }

                    // Bottom-right corner resize grip with subtle architectural notch
                    Item {
                        visible: np.isWinFloating
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: 14
                        height: 14
                        z: 32

                        Rectangle {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: 3
                            anchors.bottomMargin: 3
                            width: 7
                            height: 1
                            color: brResizeMa.containsMouse ? np.accentColor : "#36FFFFFF"
                        }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.rightMargin: 3
                            anchors.bottomMargin: 3
                            width: 1
                            height: 7
                            color: brResizeMa.containsMouse ? np.accentColor : "#36FFFFFF"
                        }

                        MouseArea {
                            id: brResizeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.SizeFDiagCursor
                            onPressed: notesWin.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
                        }
                    }
                }
            }
        }
    }
}
