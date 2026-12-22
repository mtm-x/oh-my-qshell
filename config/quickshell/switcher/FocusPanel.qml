import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: fp

    property string themeId: "sumi-ink"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color bgColor: "#E80A0A0D"
    property color borderColor: "#1FFFFFFF"
    property int panelRadius: 14

    signal requestDnd(bool enable)
    signal tasksChanged()

    Component.onCompleted: loadTasks()

    property bool open: false

    // Pomodoro state (persists when panel is closed)
    property string phase: "focus"          // focus | short | long
    property int focusMins: 25
    property int shortMins: 5
    property int longMins: 15
    property int totalSeconds: 25 * 60
    property int remainingSeconds: 25 * 60
    property bool running: false
    property int completedSessions: 0
    property bool autoDnd: true
    property string pinnedTaskId: ""

    // Persistent multi-list task store: [{ id, title, tasks: [{ id, text, done, urgent }] }]
    property var taskLists: [{ id: "today", title: "Today", tasks: [] }]
    property string activeListId: "today"
    property bool tasksLoaded: false

    // Inline UI state
    property bool creatingList: false
    property string renamingListId: ""
    property string editingTaskId: ""
    property bool newTaskUrgent: false

    // Hover tooltip
    property string tipText: ""
    property real tipAnchorX: 0
    property real tipAnchorY: 0

    function showTip(item, rootItem, text) {
        if (!item || !rootItem || !text) { fp.tipText = ""; return; }
        var p = item.mapToItem(rootItem, item.width / 2, item.height + 6);
        fp.tipAnchorX = p.x;
        fp.tipAnchorY = p.y;
        fp.tipText = text;
    }

    function hideTip() { fp.tipText = ""; }

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    readonly property int cardRadius: themeId === "sumi-ink" ? 4 : Math.min(panelRadius, 14)
    readonly property int innerRadius: themeId === "sumi-ink" ? 3 : 8

    readonly property color surfaceBg: {
        if (themeId === "sumi-ink") return "#F80A0A0D";
        if (themeId === "kintsugi") return "#F80B0B0F";
        if (themeId === "nordic") return "#F80F131A";
        if (themeId === "matcha") return "#F8090C0A";
        if (themeId === "terracotta") return "#F80A0807";
        if (themeId === "yozakura") return "#F80F0B12";
        if (themeId === "saffron") return "#F80B0A07";
        return "#F80B0B0E";
    }

    readonly property color railBg: {
        if (themeId === "sumi-ink") return "#FF070709";
        if (themeId === "kintsugi") return "#FF08080C";
        if (themeId === "nordic") return "#FF0C1016";
        if (themeId === "matcha") return "#FF070A08";
        if (themeId === "terracotta") return "#FF070504";
        if (themeId === "yozakura") return "#FF0B080E";
        if (themeId === "saffron") return "#FF080705";
        return "#FF08080B";
    }

    readonly property string barLabel: {
        if (!running && remainingSeconds === totalSeconds) return "";
        return formatMMSS(remainingSeconds);
    }

    readonly property var activeListObj: {
        for (var i = 0; i < taskLists.length; i++) {
            if (taskLists[i].id === activeListId) return taskLists[i];
        }
        return taskLists.length > 0 ? taskLists[0] : null;  // no lists at all is allowed
    }

    readonly property var activeTasks: activeListObj ? (activeListObj.tasks || []) : []

    readonly property var pendingTasks: {
        var out = [];
        for (var i = 0; i < activeTasks.length; i++)
            if (!activeTasks[i].done) out.push(activeTasks[i]);
        return out;
    }

    readonly property var finishedTasks: {
        var out = [];
        for (var i = 0; i < activeTasks.length; i++)
            if (activeTasks[i].done) out.push(activeTasks[i]);
        return out;
    }

    readonly property real listProgress: activeTasks.length === 0 ? 0 : (finishedTasks.length / activeTasks.length)

    readonly property string pinnedTaskText: {
        if (!pinnedTaskId) return "";
        for (var i = 0; i < taskLists.length; i++) {
            var arr = taskLists[i].tasks || [];
            for (var j = 0; j < arr.length; j++)
                if (arr[j].id === pinnedTaskId) return arr[j].text;
        }
        return "";
    }

    function formatMMSS(sec) {
        var s = Math.max(0, sec);
        var m = Math.floor(s / 60);
        var r = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    function phaseDuration(p) {
        if (p === "short") return shortMins * 60;
        if (p === "long") return longMins * 60;
        return focusMins * 60;
    }

    function setPhase(p) {
        fp.running = false;
        fp.phase = p;
        fp.totalSeconds = phaseDuration(p);
        fp.remainingSeconds = fp.totalSeconds;
    }

    function setPresetMinutes(mins) {
        if (fp.running) return;
        if (fp.phase === "focus") fp.focusMins = mins;
        else if (fp.phase === "short") fp.shortMins = mins;
        else fp.longMins = mins;
        fp.totalSeconds = phaseDuration(fp.phase);
        fp.remainingSeconds = fp.totalSeconds;
    }

    function toggleRun() {
        if (fp.remainingSeconds <= 0) fp.remainingSeconds = fp.totalSeconds;
        fp.running = !fp.running;
        if (fp.autoDnd) fp.requestDnd(fp.running && fp.phase === "focus");
    }

    function resetTimer() {
        fp.running = false;
        fp.totalSeconds = phaseDuration(fp.phase);
        fp.remainingSeconds = fp.totalSeconds;
        if (fp.autoDnd) fp.requestDnd(false);
    }

    function advancePhase(fromCompletion) {
        var wasFocus = (fp.phase === "focus");
        fp.running = false;
        if (wasFocus) {
            if (fromCompletion) fp.completedSessions = fp.completedSessions + 1;
            var nextP = (fp.completedSessions > 0 && fp.completedSessions % 4 === 0) ? "long" : "short";
            fp.phase = nextP;
            if (fp.autoDnd) fp.requestDnd(false);
            if (fromCompletion)
                notifyDone("Focus complete", "Session #" + fp.completedSessions + " done — " + (nextP === "long" ? fp.longMins : fp.shortMins) + "m break.");
        } else {
            fp.phase = "focus";
            if (fromCompletion)
                notifyDone("Break finished", "Next " + fp.focusMins + "m focus block ready.");
        }
        fp.totalSeconds = phaseDuration(fp.phase);
        fp.remainingSeconds = fp.totalSeconds;
    }

    function notifyDone(title, body) {
        notifyProc.running = false;
        notifyProc.command = ["notify-send", "-a", "Focus", "-u", "normal", title, body];
        notifyProc.running = true;
    }

    function toggle() {
        if (!fp.tasksLoaded) loadTasks();
        fp.creatingList = false;
        fp.renamingListId = "";
        fp.editingTaskId = "";
        fp.tipText = "";
        fp.open = !fp.open;
    }

    function close() {
        fp.creatingList = false;
        fp.renamingListId = "";
        fp.editingTaskId = "";
        fp.tipText = "";
        fp.open = false;
    }

    // --- Persistence (~/.config/hypr-themes/tasks.json) ---
    function loadTasks() {
        loadBuf = "";
        loadTasksProc.running = false;
        loadTasksProc.running = true;
    }

    function saveTasks() {
        var json = JSON.stringify({ activeListId: fp.activeListId, lists: fp.taskLists });
        saveTasksProc.running = false;
        saveTasksProc.command = [
            "sh", "-c",
            "mkdir -p \"$HOME/.config/hypr-themes\" && printf '%s\\n' \"$1\" > \"$HOME/.config/hypr-themes/tasks.json\"",
            "sh", json
        ];
        saveTasksProc.running = true;
    }

    function sortTasks(arr) {
        var copy = arr.slice();
        copy.sort(function(a, b) {
            if (a.done !== b.done) return a.done ? 1 : -1;
            if (a.urgent !== b.urgent) return a.urgent ? -1 : 1;
            return 0;
        });
        return copy;
    }

    function updateActiveListTasks(fn) {
        // No lists (user deleted them all): adding a task creates a fresh "Tasks" list so the
        // task isn't silently dropped.
        if (!fp.activeListObj) {
            var nid = "list_" + String(Date.now()) + "_" + Math.floor(Math.random() * 1000);
            fp.taskLists = [{ id: nid, title: "Tasks", tasks: fn([]) }];
            fp.activeListId = nid;
            saveTasks();
            return;
        }
        var updated = [];
        for (var i = 0; i < fp.taskLists.length; i++) {
            var lst = fp.taskLists[i];
            if (lst.id === fp.activeListId)
                updated.push({ id: lst.id, title: lst.title, tasks: fn(lst.tasks || []) });
            else
                updated.push(lst);
        }
        fp.taskLists = updated;
        saveTasks();
    }

    function addList(rawTitle) {
        var title = (rawTitle || "").trim();
        if (!title) return;
        var id = "list_" + String(Date.now()) + "_" + Math.floor(Math.random() * 1000);
        var next = fp.taskLists.slice();
        next.push({ id: id, title: title, tasks: [] });
        fp.taskLists = next;
        fp.activeListId = id;
        fp.creatingList = false;
        saveTasks();
    }

    function renameList(listId, rawTitle) {
        var title = (rawTitle || "").trim();
        fp.renamingListId = "";
        if (!title) return;
        var next = [];
        for (var i = 0; i < fp.taskLists.length; i++) {
            var lst = fp.taskLists[i];
            next.push(lst.id === listId ? { id: lst.id, title: title, tasks: lst.tasks || [] } : lst);
        }
        fp.taskLists = next;
        saveTasks();
    }

    function deleteList(listId) {
        var next = [];
        for (var i = 0; i < fp.taskLists.length; i++) {
            var lst = fp.taskLists[i];
            if (lst.id === listId) {
                var arr = lst.tasks || [];
                for (var j = 0; j < arr.length; j++)
                    if (arr[j].id === fp.pinnedTaskId) fp.pinnedTaskId = "";
            } else {
                next.push(lst);
            }
        }
        fp.taskLists = next;
        if (fp.activeListId === listId) fp.activeListId = next.length > 0 ? next[0].id : "";
        saveTasks();
    }

    function selectList(listId) {
        if (fp.activeListId === listId) return;
        fp.activeListId = listId;
        fp.creatingList = false;
        fp.renamingListId = "";
        fp.editingTaskId = "";
        saveTasks();
    }

    function pad2(n) { return (n < 10 ? "0" : "") + n; }

    function dateToIso(d) {
        return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate());
    }

    function parseTaskInput(rawText) {
        var now = new Date();
        var due = "";
        var time = "";
        var tokens = (rawText || "").trim().split(/\s+/);
        var kept = [];
        var wdays = { sun: 0, mon: 1, tue: 2, wed: 3, thu: 4, fri: 5, sat: 6 };

        for (var i = 0; i < tokens.length; i++) {
            var tok = tokens[i];
            if (!tok || tok.charAt(0) !== "@" || tok.length < 2) {
                kept.push(tok);
                continue;
            }
            var low = tok.slice(1).toLowerCase();
            if (low === "today" || low === "tod") {
                due = dateToIso(now);
                continue;
            }
            if (low === "tmrw" || low === "tomorrow" || low === "tom") {
                var tm = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
                due = dateToIso(tm);
                continue;
            }
            if (wdays.hasOwnProperty(low)) {
                var targetDow = wdays[low];
                var diff = (targetDow - now.getDay() + 7) % 7;
                if (diff === 0) diff = 7;
                var wd = new Date(now.getFullYear(), now.getMonth(), now.getDate() + diff);
                due = dateToIso(wd);
                continue;
            }
            var isoM = low.match(/^(\d{4})-(\d{1,2})-(\d{1,2})$/);
            if (isoM) {
                var y = parseInt(isoM[1], 10);
                var mo = parseInt(isoM[2], 10);
                var da = parseInt(isoM[3], 10);
                if (mo >= 1 && mo <= 12 && da >= 1 && da <= 31) {
                    due = y + "-" + pad2(mo) + "-" + pad2(da);
                    continue;
                }
            }
            var mdM = low.match(/^(\d{1,2})-(\d{1,2})$/);
            if (mdM) {
                var m2 = parseInt(mdM[1], 10);
                var d2 = parseInt(mdM[2], 10);
                if (m2 >= 1 && m2 <= 12 && d2 >= 1 && d2 <= 31) {
                    var cand = new Date(now.getFullYear(), m2 - 1, d2);
                    if ((now - cand) > 30 * 86400000) cand = new Date(now.getFullYear() + 1, m2 - 1, d2);
                    due = dateToIso(cand);
                    continue;
                }
            }
            var t24 = low.match(/^(\d{1,2}):(\d{2})$/);
            if (t24) {
                var hh = parseInt(t24[1], 10);
                var mm = parseInt(t24[2], 10);
                if (hh >= 0 && hh <= 23 && mm >= 0 && mm <= 59) {
                    time = pad2(hh) + ":" + pad2(mm);
                    continue;
                }
            }
            var t12 = low.match(/^(\d{1,2})(?::(\d{2}))?(am|pm)$/);
            if (t12) {
                var h12 = parseInt(t12[1], 10);
                var m12 = t12[2] ? parseInt(t12[2], 10) : 0;
                if (h12 >= 1 && h12 <= 12 && m12 >= 0 && m12 <= 59) {
                    if (t12[3] === "pm" && h12 !== 12) h12 += 12;
                    if (t12[3] === "am" && h12 === 12) h12 = 0;
                    time = pad2(h12) + ":" + pad2(m12);
                    continue;
                }
            }
            kept.push(tok);
        }

        if (time !== "" && due === "") due = dateToIso(now);
        return { text: kept.join(" ").trim(), due: due, time: time };
    }

    function formatTaskForEdit(item) {
        if (!item) return "";
        var s = item.text || "";
        if (item.due) s += " @" + item.due;
        if (item.time) s += " @" + item.time;
        return s;
    }

    function formatDueLabel(due, time) {
        if (!due) return "";
        var now = new Date();
        var todayIso = dateToIso(now);
        var tmrwIso = dateToIso(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1));
        var dLabel = "";
        if (due === todayIso) dLabel = time ? time : "Today";
        else if (due === tmrwIso) dLabel = time ? ("Tmrw " + time) : "Tmrw";
        else {
            var p = due.split("-");
            var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
            var mIdx = p.length === 3 ? (parseInt(p[1], 10) - 1) : -1;
            var dayNum = p.length === 3 ? parseInt(p[2], 10) : 0;
            dLabel = (mIdx >= 0 && mIdx < 12) ? (months[mIdx] + " " + dayNum) : due;
            if (time) dLabel += " " + time;
        }
        return dLabel;
    }

    function isDueOverdue(due, done) {
        if (!due || done) return false;
        return due < dateToIso(new Date());
    }

    function isDueToday(due) {
        if (!due) return false;
        return due === dateToIso(new Date());
    }

    function addTask(rawText) {
        var parsed = parseTaskInput(rawText);
        if (!parsed.text) return;
        var isUrg = fp.newTaskUrgent;
        fp.newTaskUrgent = false;
        updateActiveListTasks(function(arr) {
            var next = arr.slice();
            next.unshift({
                id: String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
                text: parsed.text,
                done: false,
                urgent: isUrg,
                due: parsed.due,
                time: parsed.time
            });
            return sortTasks(next);
        });
    }

    function editTask(id, rawText) {
        var parsed = parseTaskInput(rawText);
        fp.editingTaskId = "";
        if (!parsed.text) return;
        updateActiveListTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++) {
                var item = arr[i];
                next.push(item.id === id ? {
                    id: item.id,
                    text: parsed.text,
                    done: item.done,
                    urgent: item.urgent,
                    due: parsed.due,
                    time: parsed.time
                } : item);
            }
            return next;
        });
    }

    function toggleTaskDone(id) {
        updateActiveListTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++) {
                var item = arr[i];
                if (item.id === id) {
                    next.push({
                        id: item.id,
                        text: item.text,
                        done: !item.done,
                        urgent: item.urgent,
                        due: item.due || "",
                        time: item.time || ""
                    });
                    if (!item.done && fp.pinnedTaskId === id) fp.pinnedTaskId = "";
                } else {
                    next.push(item);
                }
            }
            return sortTasks(next);
        });
    }

    function toggleTaskById(id) {
        if (!id) return;
        var changed = false;
        var updatedLists = [];
        for (var i = 0; i < fp.taskLists.length; i++) {
            var lst = fp.taskLists[i];
            var arr = lst.tasks || [];
            var next = [];
            var listHit = false;
            for (var j = 0; j < arr.length; j++) {
                var item = arr[j];
                if (item.id === id) {
                    listHit = true;
                    changed = true;
                    next.push({
                        id: item.id,
                        text: item.text,
                        done: !item.done,
                        urgent: item.urgent,
                        due: item.due || "",
                        time: item.time || ""
                    });
                    if (!item.done && fp.pinnedTaskId === id) fp.pinnedTaskId = "";
                } else {
                    next.push(item);
                }
            }
            updatedLists.push(listHit ? { id: lst.id, title: lst.title, tasks: sortTasks(next) } : lst);
        }
        if (changed) {
            fp.taskLists = updatedLists;
            saveTasks();
        }
    }

    function startFocusForTask(taskId, minutesOverride) {
        if (taskId) fp.pinnedTaskId = taskId;
        var mins = (minutesOverride && minutesOverride >= 5 && minutesOverride <= 90) ? minutesOverride : fp.focusMins;
        fp.running = false;
        fp.phase = "focus";
        fp.focusMins = mins;
        fp.totalSeconds = mins * 60;
        fp.remainingSeconds = fp.totalSeconds;
        fp.running = true;
        if (fp.autoDnd) fp.requestDnd(true);
        if (!fp.open) {
            if (!fp.tasksLoaded) loadTasks();
            fp.open = true;
        }
    }

    function toggleTaskUrgent(id) {
        updateActiveListTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++) {
                var item = arr[i];
                next.push(item.id === id ? {
                    id: item.id,
                    text: item.text,
                    done: item.done,
                    urgent: !item.urgent,
                    due: item.due || "",
                    time: item.time || ""
                } : item);
            }
            return sortTasks(next);
        });
    }

    function deleteTask(id) {
        if (fp.pinnedTaskId === id) fp.pinnedTaskId = "";
        if (fp.editingTaskId === id) fp.editingTaskId = "";
        updateActiveListTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++)
                if (arr[i].id !== id) next.push(arr[i]);
            return next;
        });
    }

    function clearDoneTasks() {
        updateActiveListTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++)
                if (!arr[i].done) next.push(arr[i]);
            return next;
        });
    }

    function listOpenCount(lst) {
        var arr = (lst && lst.tasks) ? lst.tasks : [];
        var c = 0;
        for (var i = 0; i < arr.length; i++) if (!arr[i].done) c++;
        return c;
    }

    function openCount() { return listOpenCount(fp.activeListObj); }
    function doneCount() { return fp.activeTasks.length - openCount(); }

    Timer {
        id: tickTimer
        interval: 1000
        running: fp.running
        repeat: true
        onTriggered: {
            if (fp.remainingSeconds > 1) {
                fp.remainingSeconds = fp.remainingSeconds - 1;
            } else {
                fp.remainingSeconds = 0;
                fp.advancePhase(true);
            }
        }
    }

    property string loadBuf: ""
    Process {
        id: loadTasksProc
        running: false
        command: ["sh", "-c", "cat \"$HOME/.config/hypr-themes/tasks.json\" 2>/dev/null || echo ''"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: function(chunk) { fp.loadBuf += chunk; }
        }
        onExited: {
            var raw = fp.loadBuf.trim();
            if (raw !== "") {
                try {
                    var parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        fp.taskLists = [{ id: "today", title: "Today", tasks: parsed }];
                        fp.activeListId = "today";
                    } else if (parsed && Array.isArray(parsed.lists)) {
                        // An empty array is a valid state (every list deleted), keep it.
                        fp.taskLists = parsed.lists;
                        fp.activeListId = parsed.activeListId || (parsed.lists.length > 0 ? parsed.lists[0].id : "");
                    }
                } catch (e) {
                    fp.taskLists = [{ id: "today", title: "Today", tasks: [] }];
                    fp.activeListId = "today";
                }
            }
            fp.tasksLoaded = true;
        }
    }

    Process {
        id: saveTasksProc
        running: false
        onExited: fp.tasksChanged()
    }
    Process { id: notifyProc; running: false }

    // =====================================================================
    // FOCUS OVERLAY (Minimal, flat, zero-bloat — LazyLoaded = 0 KB idle)
    // =====================================================================
    LazyLoader {
        active: fp.open

        PanelWindow {
            id: focusWin

            property bool _focusReleased: false
            WlrLayershell.namespace: "quickshell-focus"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: focusWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: focusWin._focusReleased = true
            }

            anchors { top: true; bottom: true; left: true; right: true }

            Item {
                id: focusStage
                anchors.fill: parent
                focus: true

                Component.onCompleted: {
                    focusCard.scale = 1.0;
                    focusStage.forceActiveFocus();
                }

                // Restore keyboard focus to focusStage after Repeater rebuilds/hides inline editors
                Connections {
                    target: fp
                    function onEditingTaskIdChanged() {
                        if (fp.editingTaskId === "")
                            Qt.callLater(function() { if (fp.open) focusStage.forceActiveFocus(); });
                    }
                }

                // Window-scoped Escape so Esc ALWAYS works even after a focused Repeater delegate is destroyed
                Shortcut {
                    sequence: "Escape"
                    context: Qt.WindowShortcut
                    onActivated: {
                        if (fp.editingTaskId !== "") {
                            fp.editingTaskId = "";
                        } else if (fp.creatingList || fp.renamingListId !== "") {
                            fp.creatingList = false;
                            fp.renamingListId = "";
                            Qt.callLater(function() { if (fp.open) focusStage.forceActiveFocus(); });
                        } else if (taskInput.activeFocus && taskInput.text !== "") {
                            taskInput.text = "";
                        } else {
                            fp.close();
                        }
                    }
                }

                Keys.onEscapePressed: {
                    if (fp.editingTaskId !== "") {
                        fp.editingTaskId = "";
                    } else if (fp.creatingList || fp.renamingListId !== "") {
                        fp.creatingList = false;
                        fp.renamingListId = "";
                        Qt.callLater(function() { if (fp.open) focusStage.forceActiveFocus(); });
                    } else {
                        fp.close();
                    }
                }

                property string selectedTaskId: ""

                function orderedTasks() {
                    return (fp.pendingTasks || []).concat(fp.finishedTasks || []);
                }

                function stepTask(delta) {
                    var list = focusStage.orderedTasks();
                    if (list.length === 0) {
                        focusStage.selectedTaskId = "";
                        return;
                    }
                    var idx = -1;
                    for (var i = 0; i < list.length; i++) {
                        if (list[i].id === focusStage.selectedTaskId) { idx = i; break; }
                    }
                    if (idx === -1) idx = (delta > 0) ? 0 : (list.length - 1);
                    else idx = (idx + delta + list.length) % list.length;
                    focusStage.selectedTaskId = list[idx].id;
                }

                function currentTask() {
                    var list = focusStage.orderedTasks();
                    if (list.length === 0) return null;
                    for (var i = 0; i < list.length; i++) {
                        if (list[i].id === focusStage.selectedTaskId) return list[i];
                    }
                    return list[0];
                }

                Keys.onPressed: function(ev) {
                    if (taskInput.activeFocus || listTitleInput.activeFocus || fp.editingTaskId !== "") return;
                    if (ev.key === Qt.Key_Q) { fp.close(); ev.accepted = true; }
                    else if (ev.key === Qt.Key_J || ev.key === Qt.Key_Down) { focusStage.stepTask(1); ev.accepted = true; }
                    else if (ev.key === Qt.Key_K || ev.key === Qt.Key_Up) { focusStage.stepTask(-1); ev.accepted = true; }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        var t = focusStage.currentTask();
                        if (t) fp.toggleTaskDone(t.id);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_X) {
                        var td = focusStage.currentTask();
                        if (td) {
                            focusStage.stepTask(1);
                            if (focusStage.selectedTaskId === td.id) focusStage.selectedTaskId = "";
                            fp.deleteTask(td.id);
                        }
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Space) { fp.toggleRun(); ev.accepted = true; }
                    else if (ev.key === Qt.Key_R) { fp.resetTimer(); ev.accepted = true; }
                    else if (ev.key === Qt.Key_S) { fp.advancePhase(false); ev.accepted = true; }
                    else if (ev.key === Qt.Key_1) { fp.setPhase("focus"); ev.accepted = true; }
                    else if (ev.key === Qt.Key_2) { fp.setPhase("short"); ev.accepted = true; }
                    else if (ev.key === Qt.Key_3) { fp.setPhase("long"); ev.accepted = true; }
                    else if (ev.key === Qt.Key_N) { taskInput.forceActiveFocus(); ev.accepted = true; }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#76040406"
                    MouseArea { anchors.fill: parent; onClicked: fp.close() }
                }

                Rectangle {
                    id: focusCard
                    anchors.centerIn: parent
                    width: Math.min(focusWin.screen.width - 120, 840)
                    height: Math.min(focusWin.screen.height - 140, 476)
                    radius: fp.cardRadius
                    color: fp.surfaceBg
                    border.width: 1
                    border.color: fp.borderColor
                    clip: true
                    scale: 0.98

                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                    MouseArea { anchors.fill: parent }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0

                        // ── LEFT RAIL: LISTS ──
                        Rectangle {
                            Layout.preferredWidth: 184
                            Layout.fillHeight: true
                            color: fp.railBg

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 6
                                    Layout.rightMargin: 2

                                    Text {
                                        text: "LISTS"
                                        color: "#63636c"
                                        font.family: fp.monoFont
                                        font.pixelSize: 10
                                        font.bold: true
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        id: addListBtn
                                        width: 22; height: 22; radius: 5
                                        color: fp.creatingList ? Qt.rgba(fp.accentColor.r, fp.accentColor.g, fp.accentColor.b, 0.20) : (addListMa.containsMouse ? "#1AFFFFFF" : "transparent")
                                        border.width: fp.creatingList ? 1 : 0
                                        border.color: Qt.rgba(fp.accentColor.r, fp.accentColor.g, fp.accentColor.b, 0.56)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "+"
                                            color: fp.creatingList ? "#f4f1ea" : "#9a9aa4"
                                            font.family: fp.monoFont
                                            font.pixelSize: 14
                                        }

                                        MouseArea {
                                            id: addListMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(addListBtn, focusStage, "New list")
                                            onExited: fp.hideTip()
                                            onClicked: {
                                                fp.hideTip();
                                                fp.renamingListId = "";
                                                fp.creatingList = !fp.creatingList;
                                                if (fp.creatingList) {
                                                    listTitleInput.text = "";
                                                    listTitleInput.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }

                                ListView {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    model: fp.taskLists
                                    spacing: 2
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    delegate: Rectangle {
                                        id: listRow
                                        width: ListView.view.width
                                        height: 30
                                        radius: fp.innerRadius
                                        readonly property bool active: modelData.id === fp.activeListId
                                        readonly property int cnt: fp.listOpenCount(modelData)
                                        color: active ? "#14FFFFFF" : (lrMa.containsMouse ? "#0BFFFFFF" : "transparent")

                                        Rectangle {
                                            visible: listRow.active
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.topMargin: 6
                                            anchors.bottomMargin: 6
                                            width: 2
                                            radius: 1
                                            color: fp.accentColor
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 8
                                            spacing: 6

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.title
                                                color: listRow.active ? "#f4f1ea" : "#8a8a93"
                                                font.family: fp.uiFont
                                                font.pixelSize: 12
                                                font.weight: listRow.active ? Font.Medium : Font.Normal
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                visible: listRow.cnt > 0
                                                text: String(listRow.cnt)
                                                color: listRow.active ? "#c4c4cc" : "#5a5a64"
                                                font.family: fp.monoFont
                                                font.pixelSize: 10
                                            }
                                        }

                                        MouseArea {
                                            id: lrMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: function(ev) {
                                                fp.selectList(modelData.id);
                                                if (ev.button === Qt.RightButton) {
                                                    fp.creatingList = false;
                                                    fp.renamingListId = modelData.id;
                                                    listTitleInput.text = modelData.title;
                                                    listTitleInput.forceActiveFocus();
                                                    listTitleInput.selectAll();
                                                }
                                            }
                                            onDoubleClicked: {
                                                fp.creatingList = false;
                                                fp.renamingListId = modelData.id;
                                                listTitleInput.text = modelData.title;
                                                listTitleInput.forceActiveFocus();
                                                listTitleInput.selectAll();
                                            }
                                        }
                                    }
                                }

                                // Inline Create / Rename List input
                                Rectangle {
                                    visible: fp.creatingList || fp.renamingListId !== ""
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    radius: fp.innerRadius
                                    color: "#14FFFFFF"
                                    border.width: 1
                                    border.color: fp.accentColor

                                    TextInput {
                                        id: listTitleInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: "#f4f1ea"
                                        selectionColor: fp.accentColor
                                        selectedTextColor: fp.fgOnAccent
                                        font.family: fp.uiFont
                                        font.pixelSize: 12
                                        clip: true
                                        selectByMouse: true

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: listTitleInput.text === ""
                                            text: fp.renamingListId !== "" ? "Rename…" : "List name…"
                                            color: "#63636c"
                                            font.family: fp.uiFont
                                            font.pixelSize: 12
                                        }

                                        Keys.onEscapePressed: {
                                            fp.creatingList = false;
                                            fp.renamingListId = "";
                                            focusStage.forceActiveFocus();
                                        }
                                        Keys.onReturnPressed: {
                                            if (fp.renamingListId !== "") fp.renameList(fp.renamingListId, listTitleInput.text);
                                            else if (fp.creatingList) fp.addList(listTitleInput.text);
                                            listTitleInput.text = "";
                                            taskInput.forceActiveFocus();
                                        }
                                    }
                                }

                                // Compact Auto-DND row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 6
                                    Layout.rightMargin: 4
                                    Layout.topMargin: 4

                                    Text {
                                        text: "Auto-DND"
                                        color: "#6c6c76"
                                        font.family: fp.uiFont
                                        font.pixelSize: 11
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        id: dndToggle
                                        Layout.preferredWidth: 30
                                        Layout.preferredHeight: 16
                                        radius: 8
                                        color: fp.autoDnd ? fp.accentColor : "#20FFFFFF"
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: fp.autoDnd ? 16 : 2
                                            width: 12; height: 12; radius: 6
                                            color: fp.autoDnd ? fp.fgOnAccent : "#9a9aa4"
                                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(dndToggle, focusStage, "Mute notifications during Focus")
                                            onExited: fp.hideTip()
                                            onClicked: fp.autoDnd = !fp.autoDnd
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                                width: 1; color: "#12FFFFFF"
                            }
                        }

                        // ── CENTER: TASKS ──
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 18
                                spacing: 10

                                // Header: Title + ratio + quiet icon controls
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        Layout.fillWidth: true
                                        text: fp.activeListObj ? fp.activeListObj.title : "Tasks"
                                        color: "#f4f1ea"
                                        font.family: fp.uiFont
                                        font.pixelSize: 15
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: fp.activeTasks.length > 0
                                        text: fp.doneCount() + "/" + fp.activeTasks.length
                                        color: "#6c6c76"
                                        font.family: fp.monoFont
                                        font.pixelSize: 11
                                    }

                                    Text {
                                        id: clrDoneLink
                                        visible: fp.doneCount() > 0
                                        text: "Clear"
                                        color: clrMa.containsMouse ? "#f4f1ea" : "#6c6c76"
                                        font.family: fp.uiFont
                                        font.pixelSize: 11
                                        MouseArea {
                                            id: clrMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(clrDoneLink, focusStage, "Clear completed tasks")
                                            onExited: fp.hideTip()
                                            onClicked: { fp.hideTip(); fp.clearDoneTasks(); }
                                        }
                                    }

                                    Text {
                                        id: renListBtn
                                        visible: fp.taskLists.length > 0
                                        text: "󰏫"
                                        color: renMa.containsMouse ? "#f4f1ea" : "#63636c"
                                        font.family: fp.iconFont
                                        font.pixelSize: 12
                                        MouseArea {
                                            id: renMa
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(renListBtn, focusStage, "Rename list")
                                            onExited: fp.hideTip()
                                            onClicked: {
                                                fp.hideTip();
                                                fp.creatingList = false;
                                                fp.renamingListId = fp.activeListId;
                                                listTitleInput.text = fp.activeListObj ? fp.activeListObj.title : "";
                                                listTitleInput.forceActiveFocus();
                                                listTitleInput.selectAll();
                                            }
                                        }
                                    }

                                    Text {
                                        id: delListBtn
                                        visible: fp.taskLists.length > 0
                                        text: "󰆴"
                                        color: delListMa.containsMouse ? "#f87171" : "#63636c"
                                        font.family: fp.iconFont
                                        font.pixelSize: 12
                                        MouseArea {
                                            id: delListMa
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(delListBtn, focusStage, "Delete list")
                                            onExited: fp.hideTip()
                                            onClicked: { fp.hideTip(); fp.deleteList(fp.activeListId); }
                                        }
                                    }
                                }

                                // Hairline progress bar (2px)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 2
                                    color: "#12FFFFFF"
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                                        width: parent.width * fp.listProgress
                                        color: fp.accentColor
                                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    }
                                }

                                // Minimal flat task input
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: fp.innerRadius
                                    color: "#0DFFFFFF"
                                    border.width: 1
                                    border.color: taskInput.activeFocus ? fp.accentColor : "#14FFFFFF"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        Text {
                                            text: "+"
                                            color: taskInput.activeFocus ? fp.accentColor : "#63636c"
                                            font.family: fp.monoFont
                                            font.pixelSize: 14
                                        }

                                        TextInput {
                                            id: taskInput
                                            Layout.fillWidth: true
                                            color: "#f4f1ea"
                                            selectionColor: fp.accentColor
                                            selectedTextColor: fp.fgOnAccent
                                            font.family: fp.uiFont
                                            font.pixelSize: 13
                                            clip: true
                                            selectByMouse: true

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: taskInput.text === ""
                                                text: "Add task… (@today @14:30)"
                                                color: "#5a5a64"
                                                font.family: fp.uiFont
                                                font.pixelSize: 13
                                            }

                                            Keys.onEscapePressed: {
                                                if (taskInput.text !== "") taskInput.text = "";
                                                else { focusStage.forceActiveFocus(); fp.close(); }
                                            }
                                            Keys.onReturnPressed: {
                                                if (taskInput.text.trim() !== "") {
                                                    fp.addTask(taskInput.text);
                                                    taskInput.text = "";
                                                }
                                            }
                                        }

                                        Text {
                                            id: newUrgBtn
                                            text: "!"
                                            color: fp.newTaskUrgent ? "#ef4444" : (nuMa.containsMouse ? "#c4c4cc" : "#52525b")
                                            font.family: fp.monoFont
                                            font.pixelSize: 13
                                            font.bold: true
                                            MouseArea {
                                                id: nuMa
                                                anchors.fill: parent
                                                anchors.margins: -4
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: fp.showTip(newUrgBtn, focusStage, "Flag new task as urgent")
                                                onExited: fp.hideTip()
                                                onClicked: fp.newTaskUrgent = !fp.newTaskUrgent
                                            }
                                        }
                                    }
                                }

                                // Flat frameless task rows
                                Flickable {
                                    id: taskFlick
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    contentWidth: width
                                    contentHeight: taskCol.implicitHeight
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    SlimScrollBar { target: taskFlick }

                                    Column {
                                        id: taskCol
                                        width: taskFlick.width - (taskFlick.contentHeight > taskFlick.height + 1 ? 10 : 0)
                                        spacing: 1

                                        Text {
                                            visible: fp.activeTasks.length === 0
                                            width: parent.width
                                            topPadding: 90
                                            horizontalAlignment: Text.AlignHCenter
                                            text: "No tasks"
                                            color: "#52525b"
                                            font.family: fp.uiFont
                                            font.pixelSize: 12
                                        }

                                        Repeater { model: fp.pendingTasks; delegate: taskDelegate }

                                        Text {
                                            visible: fp.finishedTasks.length > 0
                                            topPadding: 12
                                            bottomPadding: 4
                                            leftPadding: 6
                                            text: "DONE · " + fp.finishedTasks.length
                                            color: "#52525b"
                                            font.family: fp.monoFont
                                            font.pixelSize: 10
                                        }

                                        Repeater { model: fp.finishedTasks; delegate: taskDelegate }
                                    }
                                }
                            }
                        }

                        Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: "#12FFFFFF" }

                        // ── RIGHT DOCK: MINIMAL POMODORO ──
                        Rectangle {
                            Layout.preferredWidth: 266
                            Layout.fillHeight: true
                            color: fp.railBg

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 18
                                spacing: 14

                                // Clean underline tabs (Focus · Short · Long)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Repeater {
                                        model: [
                                            { id: "focus", label: "Focus" },
                                            { id: "short", label: "Short" },
                                            { id: "long",  label: "Long" }
                                        ]

                                        delegate: Item {
                                            readonly property bool active: fp.phase === modelData.id
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: parent.active ? "#f4f1ea" : (pmMa.containsMouse ? "#b4b4bd" : "#6c6c76")
                                                font.family: fp.uiFont
                                                font.pixelSize: 12
                                                font.weight: parent.active ? Font.Medium : Font.Normal
                                            }

                                            Rectangle {
                                                visible: parent.active
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                anchors.leftMargin: 12; anchors.rightMargin: 12
                                                height: 2; radius: 1
                                                color: fp.accentColor
                                            }

                                            MouseArea {
                                                id: pmMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: fp.setPhase(modelData.id)
                                            }
                                        }
                                    }
                                }

                                // Clean flat thin ring + monospace readout
                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 184
                                    Layout.preferredHeight: 184

                                    Canvas {
                                        id: ringCanvas
                                        anchors.fill: parent
                                        property real frac: fp.totalSeconds > 0 ? (1.0 - (fp.remainingSeconds / fp.totalSeconds)) : 0
                                        property color ringCol: fp.accentColor
                                        onFracChanged: requestPaint()
                                        onRingColChanged: requestPaint()
                                        Component.onCompleted: requestPaint()

                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            var cx = width / 2;
                                            var cy = height / 2;
                                            var r = 84;

                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                            ctx.strokeStyle = "rgba(255,255,255,0.09)";
                                            ctx.lineWidth = 3;
                                            ctx.stroke();

                                            if (frac > 0.001) {
                                                var startA = -Math.PI / 2;
                                                ctx.beginPath();
                                                ctx.arc(cx, cy, r, startA, startA + frac * Math.PI * 2);
                                                ctx.strokeStyle = ringCol;
                                                ctx.lineWidth = 3;
                                                ctx.lineCap = "round";
                                                ctx.stroke();
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 8

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: fp.formatMMSS(fp.remainingSeconds)
                                            color: "#f4f1ea"
                                            font.family: fp.monoFont
                                            font.pixelSize: 38
                                            font.bold: true
                                        }

                                        // Minimal 4-session cycle dots
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            spacing: 6
                                            Repeater {
                                                model: 4
                                                delegate: Rectangle {
                                                    width: 5; height: 5; radius: 3
                                                    color: (index < (fp.completedSessions % 4)) || (fp.completedSessions > 0 && fp.completedSessions % 4 === 0)
                                                           ? fp.accentColor : "#22FFFFFF"
                                                }
                                            }
                                        }
                                    }
                                }

                                // Minimal inline duration presets
                                Row {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 12
                                    opacity: fp.running ? 0.3 : 1.0

                                    Repeater {
                                        model: fp.phase === "focus" ? [15, 25, 45, 60]
                                               : (fp.phase === "short" ? [3, 5, 10] : [10, 15, 25])

                                        delegate: Text {
                                            readonly property int curMins: fp.phase === "focus" ? fp.focusMins : (fp.phase === "short" ? fp.shortMins : fp.longMins)
                                            readonly property bool selected: curMins === modelData
                                            text: modelData + "m"
                                            color: selected ? "#f4f1ea" : (prMa.containsMouse && !fp.running ? "#a1a1aa" : "#5a5a64")
                                            font.family: fp.monoFont
                                            font.pixelSize: 11
                                            font.bold: selected

                                            MouseArea {
                                                id: prMa
                                                anchors.fill: parent
                                                anchors.margins: -4
                                                hoverEnabled: true
                                                cursorShape: fp.running ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                onClicked: fp.setPresetMinutes(modelData)
                                            }
                                        }
                                    }
                                }

                                // Pinned task line (only shown when a task is actually pinned)
                                RowLayout {
                                    visible: fp.pinnedTaskText !== ""
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "󰐃"
                                        color: fp.accentColor
                                        font.family: fp.iconFont
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: fp.pinnedTaskText
                                        color: "#c4c4cc"
                                        font.family: fp.uiFont
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: "✕"
                                        color: unpinMa.containsMouse ? "#f4f1ea" : "#63636c"
                                        font.pixelSize: 10
                                        MouseArea {
                                            id: unpinMa
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: fp.pinnedTaskId = ""
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // Clean flat transport row: Reset · Start/Pause · Skip
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        id: rstBtn
                                        Layout.preferredWidth: 36; Layout.preferredHeight: 36
                                        radius: fp.innerRadius
                                        color: rstMa.containsMouse ? "#16FFFFFF" : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰜉"
                                            color: rstMa.containsMouse ? "#f4f1ea" : "#71717a"
                                            font.family: fp.iconFont
                                            font.pixelSize: 15
                                        }
                                        MouseArea {
                                            id: rstMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(rstBtn, focusStage, "Reset (R)")
                                            onExited: fp.hideTip()
                                            onClicked: fp.resetTimer()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 36
                                        radius: fp.innerRadius
                                        color: Qt.rgba(fp.accentColor.r, fp.accentColor.g, fp.accentColor.b, playMa.containsMouse ? 0.26 : 0.17)
                                        border.width: 1
                                        border.color: Qt.rgba(fp.accentColor.r, fp.accentColor.g, fp.accentColor.b, playMa.containsMouse ? 0.78 : 0.56)
                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: fp.running ? "Pause" : "Start"
                                            color: "#f4f1ea"
                                            font.family: fp.uiFont
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                        }

                                        MouseArea {
                                            id: playMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: fp.toggleRun()
                                        }
                                    }

                                    Rectangle {
                                        id: skipBtn
                                        Layout.preferredWidth: 36; Layout.preferredHeight: 36
                                        radius: fp.innerRadius
                                        color: skipMa.containsMouse ? "#16FFFFFF" : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒭"
                                            color: skipMa.containsMouse ? "#f4f1ea" : "#71717a"
                                            font.family: fp.iconFont
                                            font.pixelSize: 15
                                        }
                                        MouseArea {
                                            id: skipMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: fp.showTip(skipBtn, focusStage, "Skip phase (S)")
                                            onExited: fp.hideTip()
                                            onClicked: fp.advancePhase(false)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Clean Flat Task Row (zero boxes at rest)
                Component {
                    id: taskDelegate

                    Rectangle {
                        id: tRow
                        readonly property bool isPinned: fp.pinnedTaskId === modelData.id
                        readonly property bool isEditing: fp.editingTaskId === modelData.id
                        readonly property bool kbSelected: focusStage.selectedTaskId === modelData.id
                        readonly property bool hovered: tRowMa.containsMouse || urgMa.containsMouse || pinMa.containsMouse || editMa.containsMouse || delMa.containsMouse
                        width: taskCol.width
                        height: 34
                        radius: fp.innerRadius
                        color: isEditing ? "#16FFFFFF" : (kbSelected ? "#12FFFFFF" : (hovered ? "#0EFFFFFF" : "transparent"))

                        Rectangle {
                            visible: tRow.kbSelected
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.topMargin: 5
                            anchors.bottomMargin: 5
                            width: 2
                            radius: 1
                            color: fp.accentColor
                        }

                        MouseArea {
                            id: tRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 10

                            // Checkbox
                            Rectangle {
                                Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                radius: 4
                                color: modelData.done ? fp.accentColor : "transparent"
                                border.width: 1
                                border.color: modelData.done ? fp.accentColor : (modelData.urgent ? "#ef4444" : "#3AFFFFFF")

                                Text {
                                    visible: modelData.done
                                    anchors.centerIn: parent
                                    text: "✓"
                                    color: fp.fgOnAccent
                                    font.family: fp.uiFont
                                    font.pixelSize: 10
                                    font.bold: true
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: fp.toggleTaskDone(modelData.id)
                                }
                            }

                            // Inline editor
                            TextInput {
                                visible: tRow.isEditing
                                Layout.fillWidth: true
                                color: "#f4f1ea"
                                selectionColor: fp.accentColor
                                selectedTextColor: fp.fgOnAccent
                                font.family: fp.uiFont
                                font.pixelSize: 13
                                clip: true
                                selectByMouse: true
                                text: fp.formatTaskForEdit(modelData)

                                onVisibleChanged: {
                                    if (visible) { text = fp.formatTaskForEdit(modelData); forceActiveFocus(); selectAll(); }
                                }
                                Keys.onReturnPressed: {
                                    var tid = modelData.id;
                                    var val = text;
                                    fp.editTask(tid, val);
                                    Qt.callLater(function() { if (fp.open) focusStage.forceActiveFocus(); });
                                }
                                Keys.onEscapePressed: { fp.editingTaskId = ""; }
                            }

                            // Task text
                            Text {
                                visible: !tRow.isEditing
                                Layout.fillWidth: true
                                text: modelData.text
                                color: modelData.done ? "#5a5a64" : (tRow.isPinned ? "#ffffff" : "#e4e4e7")
                                font.family: fp.uiFont
                                font.pixelSize: 13
                                font.strikeout: modelData.done
                                elide: Text.ElideRight

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(ev) {
                                        if (ev.button === Qt.RightButton) fp.toggleTaskUrgent(modelData.id);
                                        else fp.toggleTaskDone(modelData.id);
                                    }
                                    onDoubleClicked: { if (!modelData.done) fp.editingTaskId = modelData.id; }
                                }
                            }

                            // Quiet inline due-date label (tabular monospace, zero pill boxes)
                            Text {
                                visible: !tRow.isEditing && !tRow.hovered && Boolean(modelData.due)
                                text: fp.formatDueLabel(modelData.due || "", modelData.time || "")
                                color: {
                                    if (modelData.done) return "#4a4a52";
                                    if (fp.isDueOverdue(modelData.due || "", modelData.done)) return "#e56b64";
                                    if (fp.isDueToday(modelData.due || "")) return fp.accentColor;
                                    return "#7d7973";
                                }
                                font.family: fp.monoFont
                                font.pixelSize: 10
                            }

                            // Quiet inline action glyphs
                            Text {
                                id: urgBtn
                                visible: !modelData.done && !tRow.isEditing && (modelData.urgent || tRow.hovered)
                                text: "!"
                                color: modelData.urgent ? "#ef4444" : (urgMa.containsMouse ? "#c4c4cc" : "#5a5a64")
                                font.family: fp.monoFont
                                font.pixelSize: 12
                                font.bold: true
                                MouseArea {
                                    id: urgMa
                                    anchors.fill: parent; anchors.margins: -4
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onEntered: fp.showTip(urgBtn, focusStage, modelData.urgent ? "Clear urgent" : "Mark urgent")
                                    onExited: fp.hideTip()
                                    onClicked: fp.toggleTaskUrgent(modelData.id)
                                }
                            }

                            Text {
                                id: pinBtn
                                visible: !modelData.done && !tRow.isEditing && (tRow.isPinned || tRow.hovered)
                                text: "󰐃"
                                color: tRow.isPinned ? fp.accentColor : (pinMa.containsMouse ? "#c4c4cc" : "#5a5a64")
                                font.family: fp.iconFont
                                font.pixelSize: 12
                                MouseArea {
                                    id: pinMa
                                    anchors.fill: parent; anchors.margins: -4
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onEntered: fp.showTip(pinBtn, focusStage, tRow.isPinned ? "Unpin" : "Pin to timer")
                                    onExited: fp.hideTip()
                                    onClicked: fp.pinnedTaskId = tRow.isPinned ? "" : modelData.id
                                }
                            }

                            Text {
                                id: editBtn
                                visible: !modelData.done && !tRow.isEditing && tRow.hovered
                                text: "󰏫"
                                color: editMa.containsMouse ? "#f4f1ea" : "#5a5a64"
                                font.family: fp.iconFont
                                font.pixelSize: 11
                                MouseArea {
                                    id: editMa
                                    anchors.fill: parent; anchors.margins: -4
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onEntered: fp.showTip(editBtn, focusStage, "Edit")
                                    onExited: fp.hideTip()
                                    onClicked: { fp.hideTip(); fp.editingTaskId = modelData.id; }
                                }
                            }

                            Text {
                                id: delBtn
                                visible: !tRow.isEditing && tRow.hovered
                                text: "×"
                                color: delMa.containsMouse ? "#f87171" : "#5a5a64"
                                font.family: fp.uiFont
                                font.pixelSize: 14
                                MouseArea {
                                    id: delMa
                                    anchors.fill: parent; anchors.margins: -4
                                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onEntered: fp.showTip(delBtn, focusStage, "Delete")
                                    onExited: fp.hideTip()
                                    onClicked: { fp.hideTip(); fp.deleteTask(modelData.id); }
                                }
                            }
                        }
                    }
                }

                // Floating tooltip
                Rectangle {
                    visible: fp.tipText !== ""
                    width: fpTipTxt.implicitWidth + 14
                    height: 22
                    x: Math.max(8, Math.min(fp.tipAnchorX - width / 2, focusStage.width - width - 8))
                    y: Math.max(8, Math.min(fp.tipAnchorY, focusStage.height - height - 8))
                    radius: 5
                    color: "#FF16161D"
                    border.width: 1
                    border.color: "#24FFFFFF"
                    z: 95

                    Text {
                        id: fpTipTxt
                        anchors.centerIn: parent
                        text: fp.tipText
                        color: "#e4e4e7"
                        font.family: fp.uiFont
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
