import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: fp

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color bgColor: "#E80A0A0D"
    property color borderColor: "#16FFFFFF"
    property int panelRadius: 10

    signal requestDnd(bool enable)
    signal tasksChanged()

    Component.onCompleted: loadTasks()

    property bool open: false

    // Pomodoro state (persists while closed)
    property string phase: "focus" // focus | short | long
    property int focusMins: 25
    property int shortMins: 5
    property int longMins: 15
    property int totalSeconds: 25 * 60
    property int remainingSeconds: 25 * 60
    property bool running: false
    property int completedSessions: 0
    property bool autoDnd: true

    // Compatible with ~/.config/hypr-themes/tasks.json
    property var taskLists: [{ id: "today", title: "Today", tasks: [] }]
    property string activeListId: "today"
    property bool tasksLoaded: false

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)
    readonly property color surfaceBg: tokens ? tokens.surfaceModal : "#E0050507"
    readonly property color scrimBg: tokens ? tokens.scrimBg : "#A2040406"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color fgPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color fgSecondary: tokens ? tokens.fgSecondary : "#b4aea4"
    readonly property color fgMuted: tokens ? tokens.fgMuted : "#7c766d"
    readonly property color dangerColor: tokens ? tokens.danger : "#dc2626"

    readonly property string barLabel: {
        if (!running && remainingSeconds === totalSeconds) return "";
        return formatMMSS(remainingSeconds);
    }

    readonly property var activeListObj: {
        for (var i = 0; i < taskLists.length; i++) {
            if (taskLists[i].id === activeListId) return taskLists[i];
        }
        return taskLists.length > 0 ? taskLists[0] : null;
    }

    readonly property var activeTasks: activeListObj ? (activeListObj.tasks || []) : []
    readonly property real progress: totalSeconds > 0 ? Math.max(0.0, Math.min(1.0, 1.0 - (remainingSeconds / totalSeconds))) : 0.0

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

    function adjustDuration(deltaMins) {
        if (fp.running) return;
        if (fp.phase === "focus") fp.focusMins = Math.max(5, Math.min(90, fp.focusMins + deltaMins));
        else if (fp.phase === "short") fp.shortMins = Math.max(1, Math.min(30, fp.shortMins + deltaMins));
        else fp.longMins = Math.max(5, Math.min(45, fp.longMins + deltaMins));
        fp.totalSeconds = phaseDuration(fp.phase);
        fp.remainingSeconds = fp.totalSeconds;
    }

    function toggleRun() {
        if (fp.running) {
            fp.running = false;
            if (fp.autoDnd && fp.phase === "focus") fp.requestDnd(false);
        } else {
            if (fp.remainingSeconds <= 0) {
                fp.totalSeconds = phaseDuration(fp.phase);
                fp.remainingSeconds = fp.totalSeconds;
            }
            fp.running = true;
            if (fp.autoDnd && fp.phase === "focus") fp.requestDnd(true);
        }
    }

    function resetTimer() {
        fp.running = false;
        fp.totalSeconds = phaseDuration(fp.phase);
        fp.remainingSeconds = fp.totalSeconds;
        if (fp.autoDnd) fp.requestDnd(false);
    }

    function advancePhase(finishedNaturally) {
        fp.running = false;
        if (fp.phase === "focus") {
            if (finishedNaturally) {
                fp.completedSessions = fp.completedSessions + 1;
                notifyDone("Focus complete", "Session #" + fp.completedSessions + " finished.");
            }
            if (fp.autoDnd) fp.requestDnd(false);
            fp.phase = (fp.completedSessions > 0 && fp.completedSessions % 4 === 0) ? "long" : "short";
        } else {
            if (finishedNaturally) notifyDone("Break over", "Ready for next focus session.");
            fp.phase = "focus";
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
        fp.open = !fp.open;
    }

    function close() {
        fp.open = false;
    }

    function startFocusForTask(taskId, minutesOverride) {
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
            return 0;
        });
        return copy;
    }

    function updateActiveTasks(fn) {
        if (!fp.activeListObj) {
            fp.taskLists = [{ id: "today", title: "Today", tasks: fn([]) }];
            fp.activeListId = "today";
            saveTasks();
            return;
        }
        var updated = [];
        for (var i = 0; i < fp.taskLists.length; i++) {
            var lst = fp.taskLists[i];
            if (lst.id === fp.activeListObj.id)
                updated.push({ id: lst.id, title: lst.title, tasks: fn(lst.tasks || []) });
            else
                updated.push(lst);
        }
        fp.taskLists = updated;
        saveTasks();
    }

    function addTask(rawText) {
        var txt = (rawText || "").trim();
        if (!txt) return;
        updateActiveTasks(function(arr) {
            var next = arr.slice();
            next.unshift({
                id: String(Date.now()) + "_" + Math.floor(Math.random() * 1000),
                text: txt,
                done: false
            });
            return sortTasks(next);
        });
    }

    function toggleTaskDone(id) {
        updateActiveTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++) {
                var t = arr[i];
                next.push(t.id === id ? { id: t.id, text: t.text, done: !t.done } : t);
            }
            return sortTasks(next);
        });
    }

    function toggleTaskById(id) {
        if (!id) return;
        toggleTaskDone(id);
    }

    function deleteTask(id) {
        updateActiveTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++) {
                if (arr[i].id !== id) next.push(arr[i]);
            }
            return next;
        });
    }

    function clearDoneTasks() {
        updateActiveTasks(function(arr) {
            var next = [];
            for (var i = 0; i < arr.length; i++) {
                if (!arr[i].done) next.push(arr[i]);
            }
            return next;
        });
    }

    function doneCount() {
        var c = 0;
        for (var i = 0; i < fp.activeTasks.length; i++) {
            if (fp.activeTasks[i].done) c++;
        }
        return c;
    }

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
                    } else if (parsed && Array.isArray(parsed.lists) && parsed.lists.length > 0) {
                        fp.taskLists = parsed.lists;
                        fp.activeListId = parsed.activeListId || parsed.lists[0].id;
                    }
                } catch (e) {}
            }
            fp.tasksLoaded = true;
        }
    }

    Process { id: saveTasksProc; running: false; onExited: fp.tasksChanged() }
    Process { id: notifyProc; running: false }

    LazyLoader {
        active: fp.open

        PanelWindow {
            id: focusWin

            WlrLayershell.namespace: "quickshell-focus"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors { top: true; bottom: true; left: true; right: true }

            Item {
                id: focusStage
                anchors.fill: parent
                focus: true
                opacity: 0

                Component.onCompleted: {
                    opacity = 1;
                    focusCard.scale = 1.0;
                    focusStage.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }

                Keys.onEscapePressed: fp.close()
                Keys.onPressed: function(ev) {
                    if (taskInput.activeFocus) return;
                    if (ev.key === Qt.Key_Space) { fp.toggleRun(); ev.accepted = true; }
                    else if (ev.key === Qt.Key_R) { fp.resetTimer(); ev.accepted = true; }
                    else if (ev.key === Qt.Key_Q) { fp.close(); ev.accepted = true; }
                }

                // Frosted scrim
                Rectangle {
                    anchors.fill: parent
                    color: fp.scrimBg
                    MouseArea { anchors.fill: parent; onClicked: fp.close() }
                }

                // Calm single-surface Focus studio
                Rectangle {
                    id: focusCard
                    anchors.centerIn: parent
                    width: Math.min(460, focusWin.width - 48)
                    height: Math.min(focusWin.height - 64, Math.max(360, mainCol.implicitHeight + 40))
                    radius: fp.cardRadius
                    color: fp.surfaceBg
                    border.width: 1
                    border.color: fp.hairline
                    clip: true
                    scale: 0.97

                    Behavior on scale { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo } }
                    MouseArea { anchors.fill: parent; z: -1 }

                    ColumnLayout {
                        id: mainCol
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 16

                        // ── PHASE UNDERLINE TABS + DURATION STEPPER ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Row {
                                spacing: 14
                                Repeater {
                                    model: [
                                        { id: "focus", label: "Focus" },
                                        { id: "short", label: "Short" },
                                        { id: "long",  label: "Long" }
                                    ]
                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool active: fp.phase === modelData.id
                                        width: phLbl.implicitWidth + 4
                                        height: 26

                                        Text {
                                            id: phLbl
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: parent.active ? fp.fgPrimary : (phMa.containsMouse ? fp.fgSecondary : fp.fgMuted)
                                            font.family: fp.uiFont
                                            font.pixelSize: 12
                                            font.weight: parent.active ? Font.DemiBold : Font.Normal
                                        }

                                        Rectangle {
                                            visible: parent.active
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 2
                                            radius: 1
                                            color: fp.accentColor
                                        }

                                        MouseArea {
                                            id: phMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: fp.setPhase(modelData.id)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Quiet +/- duration stepper (active when paused)
                            Row {
                                visible: !fp.running
                                spacing: 4

                                Rectangle {
                                    width: 24; height: 24; radius: fp.innerRadius
                                    color: minusMa.containsMouse ? "#14FFFFFF" : "transparent"
                                    Text { anchors.centerIn: parent; text: "−"; color: minusMa.containsMouse ? fp.fgPrimary : fp.fgMuted; font.family: fp.monoFont; font.pixelSize: 14 }
                                    MouseArea { id: minusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fp.adjustDuration(-5) }
                                }

                                Rectangle {
                                    width: 24; height: 24; radius: fp.innerRadius
                                    color: plusMa.containsMouse ? "#14FFFFFF" : "transparent"
                                    Text { anchors.centerIn: parent; text: "+"; color: plusMa.containsMouse ? fp.fgPrimary : fp.fgMuted; font.family: fp.monoFont; font.pixelSize: 14 }
                                    MouseArea { id: plusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fp.adjustDuration(5) }
                                }
                            }
                        }

                        // ── EDITORIAL TIMER DISPLAY ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            Layout.bottomMargin: 4
                            spacing: 12

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: fp.formatMMSS(fp.remainingSeconds)
                                color: fp.running ? fp.fgPrimary : Qt.rgba(fp.fgPrimary.r, fp.fgPrimary.g, fp.fgPrimary.b, 0.90)
                                font.family: fp.monoFont
                                font.pixelSize: 56
                                font.weight: Font.Bold
                                font.letterSpacing: 2
                            }

                            // The session as a line: one tick per minute, marker at now
                            Item {
                                id: track
                                Layout.fillWidth: true
                                Layout.preferredHeight: 48
                                readonly property int mins: Math.round(fp.totalSeconds / 60)
                                readonly property int nowX: Math.round(width * fp.progress)
                                readonly property int lineY: 20

                                Repeater {
                                    model: track.mins + 1
                                    delegate: Rectangle {
                                        required property int index
                                        readonly property bool major: index % 5 === 0
                                        visible: major || track.mins <= 45
                                        x: Math.min(track.width - 1, Math.round(track.width * index / track.mins))
                                        y: track.lineY - height
                                        width: 1
                                        height: major ? 10 : 5
                                        color: fp.progress > 0 && x <= track.nowX ? fp.accentColor : "#44FFFFFF"
                                    }
                                }

                                Rectangle { y: track.lineY; width: track.width; height: 2; color: "#26FFFFFF" }
                                Rectangle { y: track.lineY; width: track.nowX; height: 2; color: fp.accentColor }
                                Rectangle {
                                    visible: fp.progress > 0
                                    x: Math.max(0, track.nowX - 1); y: 0
                                    width: 2; height: track.lineY + 2
                                    color: fp.fgPrimary
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    text: fp.progress > 0 ? Math.floor((fp.totalSeconds - fp.remainingSeconds) / 60) + " of " + track.mins + " min" : track.mins + " min"
                                    color: fp.fgMuted
                                    font.family: fp.uiFont
                                    font.pixelSize: 12
                                }
                                Text {
                                    visible: fp.running
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    text: "Ends " + Qt.formatTime(new Date(Date.now() + fp.remainingSeconds * 1000), "HH:mm")
                                    color: fp.fgMuted
                                    font.family: fp.uiFont
                                    font.pixelSize: 12
                                }
                            }

                            // Tactile transport row
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 10

                                // DND toggle
                                Rectangle {
                                    width: 32; height: 32; radius: fp.innerRadius
                                    color: fp.autoDnd
                                        ? Qt.rgba(fp.accentColor.r, fp.accentColor.g, fp.accentColor.b, 0.14)
                                        : (dndMa.containsMouse ? "#14FFFFFF" : "transparent")
                                    Text {
                                        anchors.centerIn: parent
                                        text: fp.autoDnd ? "󰂛" : "󰂚"
                                        color: fp.autoDnd ? fp.accentColor : fp.fgMuted
                                        font.family: fp.monoFont
                                        font.pixelSize: 14
                                    }
                                    MouseArea { id: dndMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fp.autoDnd = !fp.autoDnd }
                                }

                                // Primary Start / Pause
                                Rectangle {
                                    Layout.preferredWidth: 108
                                    Layout.preferredHeight: 34
                                    radius: fp.innerRadius
                                    color: fp.running
                                        ? Qt.rgba(fp.accentColor.r, fp.accentColor.g, fp.accentColor.b, playMa.containsMouse ? 0.28 : 0.20)
                                        : fp.accentColor
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: fp.running ? "Pause" : "Start"
                                        color: fp.running ? fp.accentColor : fp.fgOnAccent
                                        font.family: fp.uiFont
                                        font.pixelSize: 14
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

                                // Reset
                                Rectangle {
                                    width: 32; height: 32; radius: fp.innerRadius
                                    color: resetMa.containsMouse ? "#14FFFFFF" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰑓"
                                        color: resetMa.containsMouse ? fp.fgPrimary : fp.fgMuted
                                        font.family: fp.monoFont
                                        font.pixelSize: 14
                                    }
                                    MouseArea { id: resetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fp.resetTimer() }
                                }

                                // Skip phase
                                Rectangle {
                                    width: 32; height: 32; radius: fp.innerRadius
                                    color: skipMa.containsMouse ? "#14FFFFFF" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒭"
                                        color: skipMa.containsMouse ? fp.fgPrimary : fp.fgMuted
                                        font.family: fp.monoFont
                                        font.pixelSize: 14
                                    }
                                    MouseArea { id: skipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fp.advancePhase(false) }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: fp.hairline
                        }

                        // ── QUIET TODAY CHECKLIST ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                radius: fp.innerRadius
                                color: "#10FFFFFF"

                                TextInput {
                                    id: taskInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: fp.fgPrimary
                                    selectionColor: fp.accentColor
                                    selectedTextColor: fp.fgOnAccent
                                    font.family: fp.uiFont
                                    font.pixelSize: 14
                                    clip: true
                                    Keys.onReturnPressed: {
                                        fp.addTask(text);
                                        text = "";
                                    }
                                    Keys.onEnterPressed: {
                                        fp.addTask(text);
                                        text = "";
                                    }
                                    Keys.onEscapePressed: {
                                        if (text !== "") text = "";
                                        else focusStage.forceActiveFocus();
                                    }

                                    Text {
                                        visible: taskInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Add a task…"
                                        color: fp.fgMuted
                                        font.family: fp.uiFont
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            Text {
                                visible: fp.doneCount() > 0
                                text: "Clear done"
                                color: clrMa.containsMouse ? fp.fgPrimary : fp.fgMuted
                                font.family: fp.uiFont
                                font.pixelSize: 12

                                MouseArea {
                                    id: clrMa
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: fp.clearDoneTasks()
                                }
                            }
                        }

                        ListView {
                            id: taskList
                            visible: fp.activeTasks.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(220, contentHeight)
                            model: fp.activeTasks
                            spacing: 2
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            SlimScrollBar { target: taskList }

                            delegate: Rectangle {
                                id: tRow
                                required property var modelData
                                readonly property bool isDone: Boolean(modelData.done)
                                readonly property bool rowHov: tRowMa.containsMouse || tDelMa.containsMouse

                                width: taskList.width - (taskList.contentHeight > taskList.height + 1 ? 10 : 0)
                                height: 34
                                radius: fp.innerRadius
                                color: rowHov ? "#0AFFFFFF" : "transparent"

                                MouseArea {
                                    id: tRowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: fp.toggleTaskDone(tRow.modelData.id)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 6
                                    spacing: 10

                                    Text {
                                        text: tRow.isDone ? "󰄬" : "󰄰"
                                        color: tRow.isDone ? fp.accentColor : fp.fgMuted
                                        font.family: fp.monoFont
                                        font.pixelSize: 14
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: tRow.modelData.text || ""
                                        color: tRow.isDone ? fp.fgMuted : fp.fgPrimary
                                        font.family: fp.uiFont
                                        font.pixelSize: 12
                                        font.strikeout: tRow.isDone
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: tRow.rowHov
                                        width: 24; height: 24; radius: fp.innerRadius
                                        color: tDelMa.containsMouse ? "#20dc2626" : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "×"
                                            color: tDelMa.containsMouse ? fp.dangerColor : fp.fgMuted
                                            font.family: fp.uiFont
                                            font.pixelSize: 14
                                        }
                                        MouseArea {
                                            id: tDelMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: fp.deleteTask(tRow.modelData.id)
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
