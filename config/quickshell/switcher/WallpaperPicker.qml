import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: wp

    property string themeId: "sumi-ink"
    property var tokens: null
    property var themeCatalog: []
    property color accentColor: "#d4b16a"
    property color accentAlt: "#8a6a32"
    property color accentAura: "#38d4b16a"
    property color fgOnAccent: "#0b0a08"
    property color bgColor: "#E60B0A08"
    property color borderColor: "#2Ed4b16a"
    property int panelRadius: 14

    property bool open: false
    property bool applying: false
    property int currentIndex: 0
    property string activePath: ""
    property var allItems: []
    property var items: []          // what the carousel shows (allItems, or the filtered part)
    property string filter: ""
    property bool filtering: false
    property var themePins: ({})

    property var _buf: []
    property string _curBuf: ""
    property var _pinBuf: ({})

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int innerRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)

    readonly property var pinsByPath: {
        var map = {};
        if (!wp.themePins) return map;
        var keys = Object.keys(wp.themePins);
        for (var i = 0; i < keys.length; i++) {
            var k = keys[i];
            var p = wp.themePins[k];
            if (!p) continue;
            if (!map[p]) map[p] = [];
            map[p].push(wp.themeInfo(k));
        }
        return map;
    }

    function themeInfo(tid) {
        if (wp.themeCatalog && wp.themeCatalog.length > 0) {
            for (var i = 0; i < wp.themeCatalog.length; i++) {
                var t = wp.themeCatalog[i];
                if (t && t.id === tid) return t;
            }
        }
        return { id: tid, name: tid, jp: "", accent: wp.accentColor };
    }

    readonly property var activeThemeInfo: wp.themeInfo(wp.themeId)
    readonly property var currentItem: (wp.currentIndex >= 0 && wp.currentIndex < wp.items.length) ? wp.items[wp.currentIndex] : null
    readonly property string currentItemPath: wp.currentItem ? wp.currentItem.path : ""
    readonly property string activeThemePinPath: (wp.themePins && wp.themePins[wp.themeId]) ? wp.themePins[wp.themeId] : ""
    readonly property bool currentItemPinnedHere: wp.currentItemPath !== "" && wp.activeThemePinPath === wp.currentItemPath

    function pinsForPath(path) {
        if (!path) return [];
        return wp.pinsByPath[path] || [];
    }

    function toFileUrl(path) {
        if (!path || path === "") return "";
        return "file://" + path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function prettyName(path) {
        if (!path) return "";
        var base = path.split("/").pop() || "";
        var dot = base.lastIndexOf(".");
        if (dot > 0) base = base.substring(0, dot);
        // Drop the resolution and download ids that wallpaper sites put in file names
        var clean = base.replace(/[_-]+/g, " ").replace(/\b\d{3,5}\s?[x×]\s?\d{3,5}\b/gi, " ").replace(/\b\d{4,}\b/g, " ").replace(/\s+/g, " ").trim();
        if (clean === "") clean = base;
        return clean.charAt(0).toUpperCase() + clean.slice(1);
    }

    function applyFilter() {
        var q = wp.filter.trim().toLowerCase();
        var keep = wp.currentItemPath;
        var out = (q === "") ? wp.allItems : wp.allItems.filter(function(it) {
            return it.name.toLowerCase().indexOf(q) !== -1;
        });
        var idx = 0;
        for (var i = 0; i < out.length; i++) {
            if (out[i].path === keep) { idx = i; break; }
        }
        wp.currentIndex = 0;
        wp.items = out;
        wp.currentIndex = idx;
    }

    function endFilter() {
        wp.filtering = false;
        wp.filter = "";
    }

    onFilterChanged: wp.applyFilter()

    function close() {
        wp.open = false;
        wp.applying = false;
    }

    function toggle() {
        if (wp.open) {
            wp.close();
            return;
        }
        wp.applying = false;
        wp.endFilter();
        if (wp.items.length > 0) {
            wp.open = true;
        }
        wp._buf = [];
        wp._curBuf = "";
        wp._pinBuf = ({});
        listProc.running = false;
        listProc.running = true;
    }

    function step(delta) {
        var n = wp.items.length;
        if (n === 0) return;
        wp.currentIndex = (wp.currentIndex + delta + n) % n;
    }

    function jumpRandom() {
        var n = wp.items.length;
        if (n <= 1) return;
        var next = wp.currentIndex;
        for (var tries = 0; tries < 6 && next === wp.currentIndex; tries++) {
            next = Math.floor(Math.random() * n);
        }
        wp.currentIndex = next;
    }

    function applyCurrent() {
        if (wp.applying || wp.items.length === 0) return;
        var item = wp.items[wp.currentIndex];
        if (!item || !item.path) return;

        wp.activePath = item.path;
        wp.applying = true;

        applyProc.running = false;
        applyProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/wall-apply.sh\" \"$1\"",
            "sh", item.path
        ];
        applyProc.running = true;
        closeAfterApplyTimer.restart();
    }

    function togglePinCurrentToTheme() {
        if (wp.applying || wp.items.length === 0) return;
        var item = wp.items[wp.currentIndex];
        if (!item || !item.path) return;

        if (wp.activeThemePinPath === item.path) {
            unpinActiveTheme();
            return;
        }

        var nextPins = Object.assign({}, wp.themePins);
        nextPins[wp.themeId] = item.path;
        wp.themePins = nextPins;
        wp.activePath = item.path;
        wp.applying = true;

        applyProc.running = false;
        applyProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/wall-apply.sh\" --pin \"$1\" \"$2\"",
            "sh", wp.themeId, item.path
        ];
        applyProc.running = true;
        closeAfterApplyTimer.restart();
    }

    function unpinActiveTheme() {
        if (!wp.activeThemePinPath) return;

        var nextPins = Object.assign({}, wp.themePins);
        delete nextPins[wp.themeId];
        wp.themePins = nextPins;

        pinProc.running = false;
        pinProc.command = [
            "sh", "-c",
            "\"$HOME/.config/personal_scripts/wall-apply.sh\" --unpin \"$1\"",
            "sh", wp.themeId
        ];
        pinProc.running = true;
    }

    Timer {
        id: closeAfterApplyTimer
        interval: 230
        repeat: false
        onTriggered: {
            wp.open = false;
            wp.applying = false;
        }
    }

    Process {
        id: applyProc
        running: false
    }

    Process {
        id: pinProc
        running: false
    }

    Process {
        id: listProc
        running: false
        command: ["sh", "-c", "\"$HOME/.config/personal_scripts/wall-list.sh\""]
        stdout: SplitParser {
            onRead: function(line) {
                var parts = line.split("\t");
                if (parts.length < 2) return;
                if (parts[0] === "CUR") {
                    wp._curBuf = parts[1];
                } else if (parts[0] === "PIN" && parts.length >= 3) {
                    wp._pinBuf[parts[1]] = parts[2];
                } else {
                    wp._buf.push({
                        path: parts[0],
                        thumbUrl: wp.toFileUrl(parts[1]),
                        name: wp.prettyName(parts[0])
                    });
                }
            }
        }
        onExited: function() {
            wp.themePins = Object.assign({}, wp._pinBuf);
            if (wp._buf.length === 0) return;
            var wasOpen = wp.open;
            var changed = (wp._buf.length !== wp.allItems.length) || (wp._curBuf !== wp.activePath);
            if (!wasOpen || changed) {
                wp.allItems = wp._buf;
                wp.applyFilter();
                wp.activePath = wp._curBuf;
                if (!wasOpen) {
                    var startIdx = 0;
                    for (var i = 0; i < wp.items.length; i++) {
                        if (wp.items[i].path === wp.activePath) {
                            startIdx = i;
                            break;
                        }
                    }
                    wp.currentIndex = startIdx;
                    wp.open = true;
                }
            }
        }
    }

    // =====================================================================
    // COVERFLOW WALLPAPER CAROUSEL (LAZYLOADED = 0 KB IDLE RAM)
    // =====================================================================
    LazyLoader {
        active: wp.open

        PanelWindow {
            id: wpWin

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-wallpicker"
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
                id: wpStage
                anchors.fill: parent
                focus: true
                opacity: wp.applying ? 0 : 1

                Component.onCompleted: {
                    deckShell.scale = 1.0;
                    wpStage.opacity = 1;
                }

                Behavior on opacity {
                    NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic }
                }

                Keys.onLeftPressed: wp.step(-1)
                Keys.onRightPressed: wp.step(1)
                Keys.onTabPressed: wp.step(1)
                Keys.onBacktabPressed: wp.step(-1)
                Keys.onReturnPressed: wp.applyCurrent()
                Keys.onEnterPressed: wp.applyCurrent()
                Keys.onEscapePressed: wp.open = false
                Keys.onPressed: function(ev) {
                    if (ev.key === Qt.Key_Slash) {
                        wp.filtering = true;
                        filterInput.forceActiveFocus();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Q) {
                        wp.close();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_H) {
                        wp.step(-1);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_L) {
                        wp.step(1);
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Space) {
                        wp.applyCurrent();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_T) {
                        wp.togglePinCurrentToTheme();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_U) {
                        wp.unpinActiveTheme();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_R) {
                        wp.jumpRandom();
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_Home) {
                        wp.currentIndex = 0;
                        ev.accepted = true;
                    } else if (ev.key === Qt.Key_End) {
                        wp.currentIndex = Math.max(0, wp.items.length - 1);
                        ev.accepted = true;
                    }
                }

                // Full-bleed ambient backdrop tinted by the currently focused wallpaper
                Image {
                    anchors.fill: parent
                    source: wp.currentItem ? wp.currentItem.thumbUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    opacity: 0.22
                    Behavior on opacity { NumberAnimation { duration: Motion.mid } }
                }

                // Frosted dark cinema scrim (unboxed full-screen gallery)
                Rectangle {
                    anchors.fill: parent
                    color: "#B4040406"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: wp.open = false
                        onWheel: function(w) {
                            wp.step(w.angleDelta.y > 0 ? -1 : 1);
                        }
                    }
                }

                // Unboxed Floating Cinema Coverflow
                Item {
                    id: deckShell
                    anchors.centerIn: parent
                    width: Math.min(wpWin.screen.width - 48, 1320)
                    height: 500
                    scale: wp.applying ? 1.04 : 0.96

                    Behavior on scale {
                        NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo }
                    }

                    // Support mouse wheel scrubbing anywhere across the filmstrip
                    MouseArea {
                        anchors.fill: parent
                        onWheel: function(w) {
                            wp.step(w.angleDelta.y > 0 ? -1 : 1);
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 16

                        // ── FULL-BLEED UNBOXED COVERFLOW FILMSTRIP ──
                        ListView {
                            id: carousel
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            orientation: ListView.Horizontal
                            spacing: -22
                            clip: false
                            interactive: false
                            model: wp.items
                            highlightMoveDuration: positioned ? Motion.mid : 0
                            highlightMoveVelocity: -1
                            highlightRangeMode: ListView.StrictlyEnforceRange
                            preferredHighlightBegin: (width - 486) / 2
                            preferredHighlightEnd: (width + 486) / 2
                            cacheBuffer: 960

                            property bool positioned: false

                            // Jump without animation when the list itself changes
                            function resync() {
                                positioned = false;
                                carousel.currentIndex = wp.currentIndex;
                                carousel.positionViewAtIndex(wp.currentIndex, ListView.Center);
                                positioned = true;
                                strip.currentIndex = wp.currentIndex;
                                strip.positionViewAtIndex(wp.currentIndex, ListView.Center);
                            }

                            Connections {
                                target: wp
                                function onCurrentIndexChanged() { carousel.currentIndex = wp.currentIndex; strip.currentIndex = wp.currentIndex; }
                                function onItemsChanged() { Qt.callLater(carousel.resync); }
                            }

                            function syncInitialPosition() {
                                if (!positioned && width > 0 && count > 0) Qt.callLater(carousel.resync);
                            }

                            onWidthChanged: syncInitialPosition()
                            onCountChanged: syncInitialPosition()
                            Component.onCompleted: Qt.callLater(syncInitialPosition)

                            delegate: Item {
                                id: slot
                                required property var modelData
                                required property int index
                                width: 486
                                height: carousel.height

                                readonly property int dist: Math.abs(index - wp.currentIndex)
                                readonly property bool selected: dist === 0

                                z: selected ? 30 : Math.max(1, 20 - dist)

                                Item {
                                    anchors.centerIn: parent
                                    width: 468
                                    height: 288
                                    scale: slot.selected ? 1.05 : (slot.dist === 1 ? 0.83 : 0.68)
                                    opacity: slot.selected ? 1.0 : (slot.dist === 1 ? 0.56 : 0.22)

                                    Behavior on scale {
                                        NumberAnimation { duration: Motion.mid; easing.type: Easing.OutExpo }
                                    }
                                    Behavior on opacity {
                                        NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic }
                                    }

                                    // Card frame + clipped wallpaper thumbnail
                                    ClippingRectangle {
                                        anchors.fill: parent
                                        radius: wp.cardRadius
                                        color: "#FF070709"
                                        border.width: slot.selected ? 2 : 1
                                        border.color: slot.selected ? wp.accentColor : "#1EFFFFFF"

                                        Image {
                                            anchors.fill: parent
                                            source: slot.modelData.thumbUrl
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: true
                                            smooth: true
                                            sourceSize.width: 560
                                            sourceSize.height: 350
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (slot.selected)
                                                wp.applyCurrent();
                                            else
                                                wp.currentIndex = slot.index;
                                        }
                                        onWheel: function(w) {
                                            wp.step(w.angleDelta.y > 0 ? -1 : 1);
                                        }
                                    }
                                }
                            }
                        }

                        // ── CAPTION: same place and style as the theme picker ──
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredHeight: 28
                            spacing: 10

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, 480)
                                text: wp.currentItem ? wp.currentItem.name : "No match"
                                color: "#f4f1ea"
                                font.family: "Inter"
                                font.pixelSize: 17
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: wp.currentItemPath !== "" && wp.currentItemPath === wp.activePath
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Active"
                                color: wp.accentColor
                                font.family: "Inter"
                                font.pixelSize: 12
                            }

                            // Other themes that use this wallpaper
                            Text {
                                visible: text !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: wp.pinsForPath(wp.currentItemPath).filter(function(t) { return t.id !== wp.themeId; }).map(function(t) { return t.name || t.id; }).join(", ")
                                color: "#989186"
                                font.family: "Inter"
                                font.pixelSize: 12
                            }

                            Rectangle {
                                visible: wp.currentItemPath !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                width: pinTxt.implicitWidth + 20
                                height: 26
                                radius: wp.innerRadius
                                color: wp.currentItemPinnedHere ? Qt.rgba(wp.accentColor.r, wp.accentColor.g, wp.accentColor.b, 0.20) : (pinMa.containsMouse ? "#24FFFFFF" : "#14FFFFFF")

                                Text {
                                    id: pinTxt
                                    anchors.centerIn: parent
                                    text: (wp.currentItemPinnedHere ? "Pinned to " : "Pin to ") + (wp.activeThemeInfo.name || wp.themeId)
                                    color: wp.currentItemPinnedHere ? wp.accentColor : "#f4f1ea"
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: pinMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wp.togglePinCurrentToTheme()
                                }
                            }

                            Rectangle {
                                visible: wp.activeThemePinPath !== "" && !wp.currentItemPinnedHere
                                anchors.verticalCenter: parent.verticalCenter
                                width: unpinTxt.implicitWidth + 20
                                height: 26
                                radius: wp.innerRadius
                                color: unpinMa.containsMouse ? "#24FFFFFF" : "#14FFFFFF"

                                Text {
                                    id: unpinTxt
                                    anchors.centerIn: parent
                                    text: "Unpin"
                                    color: "#f4f1ea"
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: unpinMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wp.unpinActiveTheme()
                                }
                            }
                        }

                        // ── STRIP: every wallpaper, small; click to jump ──
                        ListView {
                            id: strip
                            Layout.fillWidth: true
                            Layout.preferredHeight: 56
                            orientation: ListView.Horizontal
                            spacing: 6
                            clip: true
                            interactive: false
                            model: wp.items
                            highlightMoveDuration: carousel.positioned ? Motion.mid : 0
                            highlightMoveVelocity: -1
                            highlightRangeMode: ListView.ApplyRange
                            preferredHighlightBegin: (width - 84) / 2
                            preferredHighlightEnd: (width + 84) / 2

                            delegate: Rectangle {
                                id: mini
                                required property var modelData
                                required property int index
                                readonly property bool sel: index === wp.currentIndex
                                width: 84
                                height: 54
                                radius: 2
                                color: sel ? wp.accentColor : "transparent"

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    source: mini.modelData.thumbUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    sourceSize: Qt.size(160, 100)
                                    opacity: mini.sel || miniMa.containsMouse ? 1.0 : 0.5
                                }
                                MouseArea {
                                    id: miniMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wp.currentIndex = mini.index
                                    onWheel: function(w) { wp.step(w.angleDelta.y > 0 ? -1 : 1); }
                                }
                            }
                        }

                        // ── FOOTER: position, filter, shuffle ──
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredHeight: 28
                            spacing: 10

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: (wp.items.length > 0 ? wp.currentIndex + 1 : 0) + " / " + wp.items.length
                                color: "#989186"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 12
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 220
                                height: 28
                                radius: wp.innerRadius
                                color: wp.filtering ? "#1CFFFFFF" : "#10FFFFFF"

                                TextInput {
                                    id: filterInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: "#f4f1ea"
                                    selectionColor: wp.accentColor
                                    selectedTextColor: wp.fgOnAccent
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    clip: true
                                    onTextEdited: wp.filter = text
                                    onActiveFocusChanged: if (activeFocus) wp.filtering = true
                                    Keys.onReturnPressed: wp.applyCurrent()
                                    Keys.onEnterPressed: wp.applyCurrent()
                                    Keys.onLeftPressed: wp.step(-1)
                                    Keys.onRightPressed: wp.step(1)
                                    Keys.onTabPressed: wp.step(1)
                                    Keys.onBacktabPressed: wp.step(-1)
                                    Keys.onEscapePressed: {
                                        text = "";
                                        wp.endFilter();
                                        wpStage.forceActiveFocus();
                                    }

                                    Text {
                                        visible: filterInput.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: wp.filtering ? "Name" : "/  Filter by name"
                                        color: "#989186"
                                        font: filterInput.font
                                    }
                                }
                            }

                            Rectangle {
                                visible: true
                                anchors.verticalCenter: parent.verticalCenter
                                width: shufTxt.implicitWidth + 20
                                height: 26
                                radius: wp.innerRadius
                                color: shufMa.containsMouse ? "#24FFFFFF" : "#14FFFFFF"

                                Text {
                                    id: shufTxt
                                    anchors.centerIn: parent
                                    text: "Shuffle"
                                    color: "#f4f1ea"
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: shufMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wp.jumpRandom()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
