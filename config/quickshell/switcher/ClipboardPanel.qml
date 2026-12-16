import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: cb

    property string themeId: "sumi-ink"
    property color panelBg: "#EE0B0B0E"
    property color surfaceBg: "#09090c"
    property color tonalBg: "#131318"
    property color fgPrimary: "#f4f1ea"
    property color fgMuted: "#7d7973"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color borderColor: "#1AFFFFFF"
    property int panelRadius: 14

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: isSumi ? 6 : 22
    readonly property int trayRadius: isSumi ? 4 : 14
    readonly property int innerRadius: isSumi ? 3 : 10
    readonly property color surfaceBase: Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, 0.95)
    readonly property color tonalHover: Qt.lighter(tonalBg, 1.18)
    readonly property color accentSoft: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
    readonly property color dangerColor: "#e56b64"

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    property bool open: false
    property string query: ""
    property string activeFilter: "all" // all | images | pinned
    property int selectedIdx: 0
    property var allItems: []

    readonly property var filterTabs: [
        { id: "all",    label: "All" },
        { id: "images", label: "Images" },
        { id: "pinned", label: "Pinned" }
    ]

    readonly property int activeFilterIndex: {
        if (activeFilter === "images") return 1;
        if (activeFilter === "pinned") return 2;
        return 0;
    }

    readonly property var filteredItems: {
        var q = cb.query.trim().toLowerCase();
        var list = [];
        for (var i = 0; i < cb.allItems.length; i++) {
            var it = cb.allItems[i];
            if (cb.activeFilter === "images" && !it.isImage) continue;
            if (cb.activeFilter === "pinned" && !it.pinned) continue;
            if (q === "" || it.preview.toLowerCase().indexOf(q) !== -1 || (it.isImage && "image".indexOf(q) !== -1) || (it.colorHex !== "" && "color".indexOf(q) !== -1)) {
                list.push(it);
            }
        }
        return list;
    }

    readonly property var currentItem: (cb.filteredItems.length > 0 && cb.selectedIdx >= 0 && cb.selectedIdx < cb.filteredItems.length)
        ? cb.filteredItems[cb.selectedIdx]
        : null

    function toFileUrl(path) {
        if (!path || path === "" || path === "null") return "";
        return "file://" + path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function detectColor(raw) {
        var s = String(raw || "").trim();
        if (/^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(s)) return s;
        var m = s.match(/^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$/i);
        if (m) {
            var r = Math.min(255, parseInt(m[1], 10));
            var g = Math.min(255, parseInt(m[2], 10));
            var b = Math.min(255, parseInt(m[3], 10));
            var hex = function(n) { var h = n.toString(16); return h.length < 2 ? "0" + h : h; };
            return "#" + hex(r) + hex(g) + hex(b);
        }
        return "";
    }

    function formatRecorded(rec) {
        if (!rec || rec.length < 19) return "";
        var iso = rec.substring(0, 10) + "T" + rec.substring(11, 19);
        var ts = Date.parse(iso);
        if (isNaN(ts)) return "";
        var diff = Math.max(0, Math.floor((Date.now() - ts) / 1000));
        if (diff < 60) return "now";
        if (diff < 3600) return Math.floor(diff / 60) + "m";
        if (diff < 86400) return Math.floor(diff / 3600) + "h";
        return Math.floor(diff / 86400) + "d";
    }

    function parseHistory(raw) {
        if (!raw || raw.trim() === "") {
            cb.allItems = [];
            return;
        }
        try {
            var data = JSON.parse(raw);
            var arr = (data && data.clipboardHistory) ? data.clipboardHistory : [];
            var pinned = [];
            var regular = [];
            for (var i = 0; i < arr.length; i++) {
                var e = arr[i];
                if (!e) continue;
                var fp = (e.filePath && e.filePath !== "null") ? String(e.filePath) : "";
                var val = String(e.value || "");
                var oneLine = val.replace(/\s+/g, " ").trim();
                var lineCount = val === "" ? 0 : val.split("\n").length;
                var item = {
                    recorded: String(e.recorded || ""),
                    value: val,
                    preview: fp !== "" ? (oneLine !== "" ? oneLine : fp.split("/").pop()) : oneLine,
                    filePath: fp,
                    imageUrl: fp !== "" ? cb.toFileUrl(fp) : "",
                    isImage: fp !== "",
                    colorHex: fp === "" ? cb.detectColor(val) : "",
                    lineCount: lineCount,
                    pinned: !!e.pinned,
                    age: cb.formatRecorded(String(e.recorded || ""))
                };
                if (item.pinned) pinned.push(item);
                else regular.push(item);
            }
            cb.allItems = pinned.concat(regular);
            if (cb.selectedIdx >= cb.filteredItems.length)
                cb.selectedIdx = Math.max(0, cb.filteredItems.length - 1);
        } catch (err) {
            cb.allItems = [];
        }
    }

    function loadHistory() {
        readProc.running = false;
        readProc.running = true;
    }

    function cycleFilter(delta) {
        var next = (cb.activeFilterIndex + delta + cb.filterTabs.length) % cb.filterTabs.length;
        cb.activeFilter = cb.filterTabs[next].id;
        cb.selectedIdx = 0;
    }

    function toggle() {
        if (cb.open) {
            cb.open = false;
            return;
        }
        cb.query = "";
        cb.activeFilter = "all";
        cb.selectedIdx = 0;
        cb.loadHistory();
        cb.open = true;
    }

    function close() {
        cb.open = false;
    }

    function copyItem(item) {
        if (!item) return;
        cb.open = false;
        copyProc.running = false;
        if (item.isImage) {
            var ext = item.filePath.toLowerCase();
            var mime = "image/png";
            if (ext.endsWith(".jpg") || ext.endsWith(".jpeg")) mime = "image/jpeg";
            else if (ext.endsWith(".webp")) mime = "image/webp";
            else if (ext.endsWith(".gif")) mime = "image/gif";
            copyProc.command = ["sh", "-c", "wl-copy --type \"$1\" < \"$2\"", "sh", mime, item.filePath];
        } else {
            copyProc.command = ["wl-copy", "--", item.value];
        }
        copyProc.running = true;
    }

    function mutateHistory(action, recorded) {
        mutProc.running = false;
        mutProc.command = [
            "python3", "-c",
            "import json, os, sys; p = os.path.expanduser('~/.config/clipse/clipboard_history.json'); " +
            "d = json.load(open(p)); h = d.get('clipboardHistory', []); act, rec = sys.argv[1], sys.argv[2]; " +
            "h = ([dict(x, pinned=not x.get('pinned', False)) if x.get('recorded') == rec else x for x in h] if act == 'pin' " +
            "else [x for x in h if x.get('recorded') != rec] if act == 'del' " +
            "else [x for x in h if x.get('pinned', False)]); " +
            "d['clipboardHistory'] = h; tmp = p + '.tmp'; json.dump(d, open(tmp, 'w')); os.replace(tmp, p)",
            action, recorded || ""
        ];
        mutProc.running = true;
    }

    Process {
        id: readProc
        running: false
        command: ["cat", Quickshell.env("HOME") + "/.config/clipse/clipboard_history.json"]
        stdout: StdioCollector {
            onStreamFinished: cb.parseHistory(this.text)
        }
    }

    Process {
        id: copyProc
        running: false
    }

    Process {
        id: mutProc
        running: false
        onExited: cb.loadHistory()
    }

    // Studio Split-Pane Clipboard Palette (LazyLoaded = 0 KB idle RAM)
    LazyLoader {
        active: cb.open

        PanelWindow {
            id: cbWin

            property bool _focusReleased: false
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-clipboard"
            WlrLayershell.keyboardFocus: cbWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            Timer {
                interval: 60
                running: true
                onTriggered: cbWin._focusReleased = true
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                id: cbStage
                anchors.fill: parent
                opacity: 0

                Component.onCompleted: {
                    opacity = 1;
                    paletteCard.scale = 1.0;
                    searchInput.forceActiveFocus();
                }

                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    color: "#74040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: cb.close()
                    }
                }

                Rectangle {
                    id: paletteCard
                    anchors.centerIn: parent
                    width: Math.min(cbWin.width - 72, 864)
                    height: 544
                    radius: cb.cardRadius
                    color: cb.surfaceBase
                    border.width: 1
                    border.color: "#1AFFFFFF"
                    scale: 0.96

                    Behavior on scale { NumberAnimation { duration: 175; easing.type: Easing.OutExpo } }

                    // 1px top catchlight
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: cb.cardRadius
                        anchors.rightMargin: cb.cardRadius
                        height: 1
                        color: "#18FFFFFF"
                        z: 2
                    }

                    MouseArea { anchors.fill: parent }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        // ── TOP BAR: SEARCH + SEGMENTED FILTERS + CLEAR ──
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: cb.trayRadius
                                color: cb.tonalBg
                                border.width: 1
                                border.color: searchInput.activeFocus ? Qt.rgba(cb.accentColor.r, cb.accentColor.g, cb.accentColor.b, 0.65) : "transparent"
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 13
                                    anchors.rightMargin: 13
                                    spacing: 10

                                    Text {
                                        text: "󰍉"
                                        color: cb.fgMuted
                                        font.family: cb.iconFont
                                        font.pixelSize: 15
                                    }

                                    TextInput {
                                        id: searchInput
                                        Layout.fillWidth: true
                                        color: cb.fgPrimary
                                        selectionColor: cb.accentColor
                                        selectedTextColor: cb.fgOnAccent
                                        font.family: cb.uiFont
                                        font.pixelSize: 13
                                        clip: true
                                        selectByMouse: true
                                        Component.onCompleted: text = cb.query
                                        onTextChanged: {
                                            cb.query = text;
                                            cb.selectedIdx = 0;
                                        }

                                        Keys.onEscapePressed: {
                                            if (text !== "") text = "";
                                            else cb.close();
                                        }
                                        Keys.onDownPressed: {
                                            if (cb.filteredItems.length > 0)
                                                cb.selectedIdx = (cb.selectedIdx + 1) % cb.filteredItems.length;
                                        }
                                        Keys.onUpPressed: {
                                            if (cb.filteredItems.length > 0)
                                                cb.selectedIdx = (cb.selectedIdx + cb.filteredItems.length - 1) % cb.filteredItems.length;
                                        }
                                        Keys.onTabPressed: function(ev) {
                                            cb.cycleFilter((ev.modifiers & Qt.ShiftModifier) ? -1 : 1);
                                            ev.accepted = true;
                                        }
                                        Keys.onBacktabPressed: function(ev) {
                                            cb.cycleFilter(-1);
                                            ev.accepted = true;
                                        }
                                        Keys.onReturnPressed: {
                                            if (cb.currentItem) cb.copyItem(cb.currentItem);
                                        }
                                        Keys.onEnterPressed: {
                                            if (cb.currentItem) cb.copyItem(cb.currentItem);
                                        }
                                        Keys.onPressed: function(ev) {
                                            if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_P) {
                                                if (cb.currentItem)
                                                    cb.mutateHistory("pin", cb.currentItem.recorded);
                                                ev.accepted = true;
                                            } else if (((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_D) || (ev.key === Qt.Key_Delete && searchInput.text === "")) {
                                                if (cb.currentItem)
                                                    cb.mutateHistory("del", cb.currentItem.recorded);
                                                ev.accepted = true;
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: searchInput.text === ""
                                            text: "Search clipboard…"
                                            color: cb.fgMuted
                                            font.family: cb.uiFont
                                            font.pixelSize: 13
                                        }
                                    }
                                }
                            }

                            // Segmented Filter Tray with Spring-Sliding Accent Pill
                            Rectangle {
                                id: segTray
                                Layout.preferredWidth: 198
                                Layout.preferredHeight: 40
                                radius: cb.trayRadius
                                color: cb.tonalBg

                                Rectangle {
                                    x: 4 + cb.activeFilterIndex * ((segTray.width - 8) / 3)
                                    y: 4
                                    width: Math.round((segTray.width - 8) / 3)
                                    height: segTray.height - 8
                                    radius: cb.innerRadius
                                    color: cb.accentColor
                                    Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutExpo } }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    spacing: 0

                                    Repeater {
                                        model: cb.filterTabs
                                        delegate: Item {
                                            required property var modelData
                                            required property int index
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            readonly property bool isAct: cb.activeFilter === modelData.id

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: parent.isAct ? cb.fgOnAccent : (fMa.containsMouse ? cb.fgPrimary : cb.fgMuted)
                                                font.family: cb.uiFont
                                                font.pixelSize: 11
                                                font.weight: parent.isAct ? Font.DemiBold : Font.Medium
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                            }

                                            MouseArea {
                                                id: fMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    cb.activeFilter = modelData.id;
                                                    cb.selectedIdx = 0;
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Clear unpinned
                            Rectangle {
                                visible: cb.allItems.length > 0
                                Layout.preferredWidth: clearLbl.implicitWidth + 22
                                Layout.preferredHeight: 40
                                radius: cb.trayRadius
                                color: clearMa.containsMouse ? cb.tonalHover : cb.tonalBg
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    id: clearLbl
                                    anchors.centerIn: parent
                                    text: "Clear"
                                    color: clearMa.containsMouse ? cb.fgPrimary : cb.fgMuted
                                    font.family: cb.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: clearMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: cb.mutateHistory("clear", "")
                                }
                            }
                        }

                        // ── EMPTY STATE ──
                        Item {
                            visible: cb.filteredItems.length === 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Column {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "󰅍"
                                    color: "#2CFFFFFF"
                                    font.family: cb.iconFont
                                    font.pixelSize: 30
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: cb.query !== "" ? "No matches" : (cb.activeFilter === "images" ? "No images" : (cb.activeFilter === "pinned" ? "No pinned items" : "Clipboard is empty"))
                                    color: cb.fgMuted
                                    font.family: cb.uiFont
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // ── SPLIT BODY: LIST + LIVE PREVIEW PANE ──
                        RowLayout {
                            visible: cb.filteredItems.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 14

                            // Left: Scrollable Item List
                            ListView {
                                id: clipList
                                Layout.preferredWidth: 446
                                Layout.fillHeight: true
                                model: cb.filteredItems
                                currentIndex: cb.selectedIdx
                                spacing: 6
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                SlimScrollBar { target: clipList }

                                delegate: Rectangle {
                                    id: clipRow
                                    required property var modelData
                                    required property int index
                                    width: clipList.width - (clipList.contentHeight > clipList.height + 1 ? 10 : 0)
                                    height: modelData.isImage ? 68 : 56
                                    radius: cb.trayRadius

                                    readonly property bool isSel: index === cb.selectedIdx
                                    readonly property bool isHov: rowHover.containsMouse

                                    color: isSel ? cb.accentSoft : (isHov ? cb.tonalHover : cb.tonalBg)
                                    border.width: 1
                                    border.color: isSel ? Qt.rgba(cb.accentColor.r, cb.accentColor.g, cb.accentColor.b, 0.50) : "transparent"

                                    Behavior on color { ColorAnimation { duration: 110 } }
                                    Behavior on border.color { ColorAnimation { duration: 110 } }

                                    MouseArea {
                                        id: rowHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: cb.selectedIdx = clipRow.index
                                        onClicked: cb.copyItem(clipRow.modelData)
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 11

                                        // Image thumbnail
                                        ClippingRectangle {
                                            visible: clipRow.modelData.isImage
                                            Layout.preferredWidth: 68
                                            Layout.preferredHeight: 48
                                            radius: cb.innerRadius
                                            color: cb.surfaceBase

                                            Image {
                                                anchors.fill: parent
                                                source: clipRow.modelData.imageUrl
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: false
                                                smooth: true
                                                sourceSize.width: 136
                                                sourceSize.height: 96
                                            }
                                        }

                                        // Color swatch or text/pin squircle
                                        Rectangle {
                                            visible: !clipRow.modelData.isImage
                                            Layout.preferredWidth: 34
                                            Layout.preferredHeight: 34
                                            radius: cb.innerRadius
                                            color: clipRow.modelData.colorHex !== ""
                                                ? clipRow.modelData.colorHex
                                                : (clipRow.modelData.pinned ? cb.accentColor : cb.surfaceBase)
                                            border.width: clipRow.modelData.colorHex !== "" ? 1 : 0
                                            border.color: "#38FFFFFF"

                                            Text {
                                                visible: clipRow.modelData.colorHex === ""
                                                anchors.centerIn: parent
                                                text: clipRow.modelData.pinned ? "󰐃" : "󰅍"
                                                color: clipRow.modelData.pinned ? cb.fgOnAccent : cb.fgMuted
                                                font.family: cb.iconFont
                                                font.pixelSize: 13
                                            }
                                        }

                                        // Preview line + metadata
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            Text {
                                                Layout.fillWidth: true
                                                text: clipRow.modelData.preview
                                                color: clipRow.isSel ? cb.fgPrimary : Qt.rgba(cb.fgPrimary.r, cb.fgPrimary.g, cb.fgPrimary.b, 0.84)
                                                font.family: clipRow.modelData.colorHex !== "" ? cb.monoFont : cb.uiFont
                                                font.pixelSize: 13
                                                font.weight: clipRow.isSel ? Font.Medium : Font.Normal
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                            }

                                            Text {
                                                text: (clipRow.modelData.isImage
                                                    ? "Image"
                                                    : (clipRow.modelData.colorHex !== "" ? "Color" : (clipRow.modelData.value.length + " chars")))
                                                    + (clipRow.modelData.age !== "" ? (" · " + clipRow.modelData.age) : "")
                                                color: cb.fgMuted
                                                font.family: cb.uiFont
                                                font.pixelSize: 11
                                            }
                                        }

                                        // Pin toggle
                                        Rectangle {
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            radius: cb.innerRadius
                                            opacity: (clipRow.isSel || clipRow.isHov || pinMa.containsMouse || clipRow.modelData.pinned) ? 1.0 : 0.25
                                            color: pinMa.containsMouse ? cb.tonalHover : "transparent"
                                            Behavior on opacity { NumberAnimation { duration: 110 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰐃"
                                                color: clipRow.modelData.pinned ? cb.accentColor : (pinMa.containsMouse ? cb.fgPrimary : cb.fgMuted)
                                                font.family: cb.iconFont
                                                font.pixelSize: 12
                                            }

                                            MouseArea {
                                                id: pinMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: cb.mutateHistory("pin", clipRow.modelData.recorded)
                                            }
                                        }

                                        // Delete button
                                        Rectangle {
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            radius: cb.innerRadius
                                            opacity: (clipRow.isSel || clipRow.isHov || delMa.containsMouse) ? 1.0 : 0.25
                                            color: delMa.containsMouse ? "#2AE56B64" : "transparent"
                                            Behavior on opacity { NumberAnimation { duration: 110 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰆴"
                                                color: delMa.containsMouse ? cb.dangerColor : cb.fgMuted
                                                font.family: cb.iconFont
                                                font.pixelSize: 12
                                            }

                                            MouseArea {
                                                id: delMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: cb.mutateHistory("del", clipRow.modelData.recorded)
                                            }
                                        }
                                    }
                                }
                            }

                            // Vertical hairline divider
                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                Layout.topMargin: 6
                                Layout.bottomMargin: 6
                                color: "#14FFFFFF"
                            }

                            // Right: Live Preview Pane
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: cb.trayRadius
                                color: cb.tonalBg

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 12
                                    visible: cb.currentItem !== null

                                    // 1. Image Preview
                                    ClippingRectangle {
                                        visible: cb.currentItem !== null && cb.currentItem.isImage
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: cb.innerRadius
                                        color: cb.surfaceBase

                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            source: (cb.currentItem && cb.currentItem.isImage) ? cb.currentItem.imageUrl : ""
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            cache: false
                                            smooth: true
                                            sourceSize.width: 560
                                            sourceSize.height: 560
                                        }
                                    }

                                    // 2. Color Swatch Preview
                                    ColumnLayout {
                                        visible: cb.currentItem !== null && !cb.currentItem.isImage && cb.currentItem.colorHex !== ""
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: 14

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 164
                                            radius: cb.innerRadius
                                            color: (cb.currentItem && cb.currentItem.colorHex !== "") ? cb.currentItem.colorHex : "transparent"
                                            border.width: 1
                                            border.color: "#28FFFFFF"
                                        }

                                        Text {
                                            text: cb.currentItem ? cb.currentItem.value.trim() : ""
                                            color: cb.fgPrimary
                                            font.family: cb.monoFont
                                            font.pixelSize: 22
                                            font.bold: true
                                        }

                                        Item { Layout.fillHeight: true }
                                    }

                                    // 3. Full Multi-Line Text Preview
                                    Flickable {
                                        id: textPreviewFlick
                                        visible: cb.currentItem !== null && !cb.currentItem.isImage && cb.currentItem.colorHex === ""
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        contentWidth: width
                                        contentHeight: previewBodyText.implicitHeight
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        Text {
                                            id: previewBodyText
                                            width: textPreviewFlick.width
                                            text: cb.currentItem ? cb.currentItem.value : ""
                                            color: cb.fgPrimary
                                            font.family: cb.monoFont
                                            font.pixelSize: 12
                                            wrapMode: Text.WrapAnywhere
                                            lineHeight: 1.4
                                        }
                                    }

                                    // Quiet metadata + primary copy trigger
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: "#12FFFFFF"
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (!cb.currentItem) return "";
                                                if (cb.currentItem.isImage) return cb.currentItem.preview;
                                                return cb.currentItem.lineCount + (cb.currentItem.lineCount === 1 ? " line · " : " lines · ")
                                                    + cb.currentItem.value.length + " chars"
                                                    + (cb.currentItem.age !== "" ? (" · " + cb.currentItem.age) : "");
                                            }
                                            color: cb.fgMuted
                                            font.family: cb.uiFont
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: copyCta.implicitWidth + 20
                                            Layout.preferredHeight: 28
                                            radius: cb.innerRadius
                                            color: copyBtnMa.containsMouse ? cb.accentColor : cb.accentSoft
                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            Text {
                                                id: copyCta
                                                anchors.centerIn: parent
                                                text: "Copy"
                                                color: copyBtnMa.containsMouse ? cb.fgOnAccent : cb.accentColor
                                                font.family: cb.uiFont
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                            }

                                            MouseArea {
                                                id: copyBtnMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: cb.copyItem(cb.currentItem)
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
