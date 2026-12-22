import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: pickerWin

    property string activeThemeId: "sumi-ink"
    property string barStyle: "auto"
    property string launcherStyle: "auto"
    property string lockStyle: "auto"
    property string clockStyle: "minimal"
    property string powerStyle: "capsule"

    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#07070a"
    property color tonalBg: "#121216"
    property color fgPrimary: "#ece7df"
    property color fgMuted: "#9e9a93"
    property color fgDim: "#68655f"
    property string themeMark: "墨"

    property var themeCatalog: []
    property var themeWallpapers: ({})
    property int themeWallRev: 0

    readonly property string currentWallSrc: {
        var _r = themeWallRev;
        return (themeWallpapers && themeWallpapers["_current"]) ? themeWallpapers["_current"] : "";
    }

    property int activeTab: 0 // 0=Theme, 1=Bar, 2=Launcher, 3=Lock, 4=Clock, 5=Power
    onActiveTabChanged: pickerWin.syncIndexForTab(pickerWin.activeTab)
    property int pickerIndex: 0

    signal closeRequested()
    signal selectTheme(string themeId)
    signal selectBar(string styleId)
    signal selectLauncher(string styleId)
    signal selectLock(string styleId)
    signal selectClock(string styleId)
    signal selectPower(string styleId)

    readonly property bool isSumi: activeThemeId === "sumi-ink"
    readonly property int deckRadius: isSumi ? 8 : 22
    readonly property int cardRadius: isSumi ? 6 : 14
    readonly property int innerRadius: isSumi ? 4 : 10

    readonly property color cardIdleBg: Qt.rgba(tonalBg.r, tonalBg.g, tonalBg.b, 0.72)
    readonly property color cardHoverBg: Qt.lighter(tonalBg, 1.18)

    property string nowHH: "22"
    property string nowMM: "35"
    property string nowDayNum: "16"
    property string nowMonthShort: "DEC"
    property string nowShortDate: "Monday, 14 Dec"

    function refreshClockSample() {
        var d = new Date();
        var hh = d.getHours();
        var mm = d.getMinutes();
        var dd = d.getDate();
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        nowHH = (hh < 10 ? "0" : "") + hh;
        nowMM = (mm < 10 ? "0" : "") + mm;
        nowDayNum = (dd < 10 ? "0" : "") + dd;
        nowMonthShort = months[d.getMonth()].toUpperCase();
        nowShortDate = days[d.getDay()] + ", " + dd + " " + months[d.getMonth()];
    }

    function aTint(alpha) { return Qt.rgba(accentColor.r, accentColor.g, accentColor.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, alpha); }
    function tonalTint(alpha) { return Qt.rgba(tonalBg.r, tonalBg.g, tonalBg.b, alpha); }

    readonly property var deckTabs: [
        { id: "theme",    label: "Theme",    key: "T", sep: false },
        { id: "bar",      label: "Bar",      key: "B", sep: false },
        { id: "launcher", label: "Launcher", key: "A", sep: false },
        { id: "lock",     label: "Lock",     key: "L", sep: false },
        { id: "clock",    label: "Clock",    key: "C", sep: true  },
        { id: "power",    label: "Power",    key: "P", sep: false }
    ]

    readonly property var barCatalog: [
        { id: "sumi-ink",   num: "01", name: "Flat Rail" },
        { id: "monolith",   num: "02", name: "Floating" },
        { id: "kintsugi",   num: "03", name: "Velvet" },
        { id: "nordic",     num: "04", name: "Nordic" },
        { id: "matcha",     num: "05", name: "Bento" },
        { id: "terracotta", num: "06", name: "Side Rail" },
        { id: "yozakura",   num: "07", name: "Capsule" },
        { id: "saffron",    num: "08", name: "Crown" }
    ]

    readonly property var launcherCatalog: [
        { id: "sumi-ink",   num: "01", name: "Editorial" },
        { id: "monolith",   num: "02", name: "Spotlight" },
        { id: "kintsugi",   num: "03", name: "Gallery" },
        { id: "nordic",     num: "04", name: "Minimal" },
        { id: "matcha",     num: "05", name: "Zen Bento" },
        { id: "terracotta", num: "06", name: "Folio" },
        { id: "yozakura",   num: "07", name: "Grid" },
        { id: "saffron",    num: "08", name: "Crown" }
    ]

    readonly property var lockCatalog: [
        { id: "horizon",   num: "01", name: "Horizon" },
        { id: "atelier",   num: "02", name: "Atelier" },
        { id: "gallery",   num: "03", name: "Gallery" },
        { id: "monument",  num: "04", name: "Monument" },
        { id: "editorial", num: "05", name: "Editorial" },
        { id: "medallion", num: "06", name: "Medallion" },
        { id: "sumi",      num: "07", name: "Sumi" },
        { id: "monolith",  num: "08", name: "Monolith" }
    ]

    readonly property var clockCatalog: [
        { id: "minimal",   num: "01", name: "Minimal" },
        { id: "stacked",   num: "02", name: "Stacked" },
        { id: "flip",      num: "03", name: "Flip" },
        { id: "analog",    num: "04", name: "Analog" },
        { id: "editorial", num: "05", name: "Editorial" },
        { id: "orbit",     num: "06", name: "Orbit" },
        { id: "word",      num: "07", name: "Word" },
        { id: "folio",     num: "08", name: "Folio" }
    ]

    readonly property var powerCatalog: [
        { id: "classic", num: "01", name: "Classic" },
        { id: "capsule", num: "02", name: "Capsule" },
        { id: "bento",   num: "03", name: "Bento" },
        { id: "rail",    num: "04", name: "Rail" },
        { id: "radial",  num: "05", name: "Radial" },
        { id: "split",   num: "06", name: "Split" },
        { id: "strip",   num: "07", name: "Strip" },
        { id: "palette", num: "08", name: "Palette" }
    ]

    readonly property var activeCatalog: {
        if (activeTab === 1) return barCatalog;
        if (activeTab === 2) return launcherCatalog;
        if (activeTab === 3) return lockCatalog;
        if (activeTab === 4) return clockCatalog;
        if (activeTab === 5) return powerCatalog;
        return themeCatalog;
    }

    readonly property string activeStyleValue: {
        if (activeTab === 1) return barStyle;
        if (activeTab === 2) return launcherStyle;
        if (activeTab === 3) return lockStyle;
        if (activeTab === 4) return clockStyle;
        if (activeTab === 5) return powerStyle;
        return activeThemeId;
    }

    readonly property string effectiveCurrentId: {
        if (activeTab === 0) return activeThemeId;
        if (activeTab === 1) return (barStyle === "auto" || barStyle === "") ? activeThemeId : barStyle;
        if (activeTab === 2) return (launcherStyle === "auto" || launcherStyle === "") ? activeThemeId : launcherStyle;
        if (activeTab === 3) return lockStyle;
        if (activeTab === 4) return clockStyle;
        return powerStyle;
    }

    readonly property bool supportsAuto: activeTab >= 1 && activeTab <= 3
    readonly property bool isTabAuto: supportsAuto && (activeStyleValue === "auto" || activeStyleValue === "")

    function syncIndexForTab(tabIdx) {
        var cat = (tabIdx === 1) ? barCatalog
                : (tabIdx === 2) ? launcherCatalog
                : (tabIdx === 3) ? lockCatalog
                : (tabIdx === 4) ? clockCatalog
                : (tabIdx === 5) ? powerCatalog
                : themeCatalog;
        var cur = (tabIdx === 0) ? activeThemeId
                : (tabIdx === 1) ? ((barStyle === "auto" || barStyle === "") ? activeThemeId : barStyle)
                : (tabIdx === 2) ? ((launcherStyle === "auto" || launcherStyle === "") ? activeThemeId : launcherStyle)
                : (tabIdx === 3) ? lockStyle
                : (tabIdx === 4) ? clockStyle
                : powerStyle;
        var idx = 0;
        for (let i = 0; i < cat.length; i++) {
            if (cat[i].id === cur) {
                idx = i;
                break;
            }
        }
        pickerWin.pickerIndex = idx;
    }

    function switchTab(tabIdx) {
        var clamped = ((tabIdx % 6) + 6) % 6;
        pickerWin.activeTab = clamped;
        pickerWin.syncIndexForTab(clamped);
    }

    function commitIndex(idx) {
        var cat = pickerWin.activeCatalog;
        if (!cat || idx < 0 || idx >= cat.length) return;
        var chosenId = cat[idx].id;
        if (pickerWin.activeTab === 0) pickerWin.selectTheme(chosenId);
        else if (pickerWin.activeTab === 1) pickerWin.selectBar(chosenId);
        else if (pickerWin.activeTab === 2) pickerWin.selectLauncher(chosenId);
        else if (pickerWin.activeTab === 3) pickerWin.selectLock(chosenId);
        else if (pickerWin.activeTab === 4) pickerWin.selectClock(chosenId);
        else if (pickerWin.activeTab === 5) pickerWin.selectPower(chosenId);
    }

    function commitAuto() {
        if (pickerWin.activeTab === 1) pickerWin.selectBar("auto");
        else if (pickerWin.activeTab === 2) pickerWin.selectLauncher("auto");
        else if (pickerWin.activeTab === 3) pickerWin.selectLock("auto");
    }

    property bool _focusReleased: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-themepicker"
    WlrLayershell.keyboardFocus: pickerWin._focusReleased ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    Timer {
        interval: 60
        running: true
        onTriggered: pickerWin._focusReleased = true
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Item {
        id: pickerRoot
        anchors.fill: parent
        focus: true
        opacity: 0

        Component.onCompleted: {
            pickerWin.refreshClockSample();
            pickerWin.syncIndexForTab(pickerWin.activeTab);
            opacity = 1;
            pickerDeck.scale = 1.0;
        }

        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Keys.onLeftPressed: {
            var len = pickerWin.activeCatalog.length;
            if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - 1 + len) % len;
        }
        Keys.onRightPressed: {
            var len = pickerWin.activeCatalog.length;
            if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + 1) % len;
        }
        Keys.onUpPressed: {
            var len = pickerWin.activeCatalog.length;
            if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - 4 + len) % len;
        }
        Keys.onDownPressed: {
            var len = pickerWin.activeCatalog.length;
            if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + 4) % len;
        }
        Keys.onTabPressed: function(ev) {
            pickerWin.switchTab(pickerWin.activeTab + ((ev.modifiers & Qt.ShiftModifier) ? -1 : 1));
            ev.accepted = true;
        }
        Keys.onBacktabPressed: function(ev) {
            pickerWin.switchTab(pickerWin.activeTab - 1);
            ev.accepted = true;
        }
        Keys.onReturnPressed: pickerWin.commitIndex(pickerWin.pickerIndex)
        Keys.onEnterPressed: pickerWin.commitIndex(pickerWin.pickerIndex)
        Keys.onEscapePressed: pickerWin.closeRequested()
        Keys.onPressed: function(ev) {
            var noMod = !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier));
            if (noMod && ev.key === Qt.Key_Q) {
                pickerWin.closeRequested();
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_T) {
                pickerWin.switchTab(0);
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_B) {
                pickerWin.switchTab(1);
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_A) {
                pickerWin.switchTab(2);
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_L) {
                pickerWin.switchTab(3);
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_C) {
                pickerWin.switchTab(4);
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_P) {
                pickerWin.switchTab(5);
                ev.accepted = true;
            } else if (noMod && ev.key === Qt.Key_R && pickerWin.supportsAuto) {
                pickerWin.commitAuto();
                ev.accepted = true;
            } else if (ev.key === Qt.Key_BracketLeft) {
                pickerWin.switchTab(pickerWin.activeTab - 1);
                ev.accepted = true;
            } else if (ev.key === Qt.Key_BracketRight) {
                pickerWin.switchTab(pickerWin.activeTab + 1);
                ev.accepted = true;
            } else if (ev.key === Qt.Key_Space) {
                pickerWin.commitIndex(pickerWin.pickerIndex);
                ev.accepted = true;
            } else if (ev.key === Qt.Key_0 && pickerWin.supportsAuto) {
                pickerWin.commitAuto();
                ev.accepted = true;
            } else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_8) {
                pickerWin.commitIndex(ev.key - Qt.Key_1);
                ev.accepted = true;
            }
        }

        // Warm Qt's pixmap cache once at a single shared size so Bar/Launcher/Lock switch with 0 decodes
        Image {
            id: wallPreload
            width: 1
            height: 1
            opacity: 0
            source: pickerWin.currentWallSrc
            sourceSize: Qt.size(360, 225)
            asynchronous: true
            cache: true
        }

        // Dimmed click-outside scrim
        Rectangle {
            anchors.fill: parent
            color: "#7C040406"

            MouseArea {
                anchors.fill: parent
                onClicked: pickerWin.closeRequested()
            }
        }

        // Centered Dark-Native OLED Visual Deck
        Rectangle {
            id: pickerDeck
            anchors.centerIn: parent
            width: Math.min(pickerWin.width - 80, 1148)
            height: 516
            radius: pickerWin.deckRadius
            color: pickerWin.bgTint(0.95)
            border.width: 1
            border.color: "#1AFFFFFF"
            scale: 0.96

            Behavior on scale {
                NumberAnimation { duration: 190; easing.type: Easing.OutExpo }
            }

            // 1px top catchlight
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: pickerWin.deckRadius
                anchors.rightMargin: pickerWin.deckRadius
                height: 1
                color: "#18FFFFFF"
                z: 2
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Left-aligned quiet editorial deck strip (no boxed toolbar chrome)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30

                    Row {
                        id: tabRow
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 24

                        Repeater {
                            model: pickerWin.deckTabs

                            delegate: Row {
                                id: tabWrap
                                required property var modelData
                                required property int index
                                spacing: 22

                                // Subtle group divider between Desktop Shells (0..3) and Overlays (4..5)
                                Rectangle {
                                    visible: tabWrap.modelData.sep === true
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 1
                                    height: 14
                                    color: "#22FFFFFF"
                                }

                                Item {
                                    id: tabItem
                                    width: tabLbl.implicitWidth + 4
                                    height: 30
                                    readonly property bool isAct: tabWrap.index === pickerWin.activeTab

                                    Text {
                                        id: tabLbl
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: -2
                                        text: tabWrap.modelData.label
                                        color: tabItem.isAct ? pickerWin.fgPrimary : (tMa.containsMouse ? pickerWin.fgMuted : pickerWin.fgDim)
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: 13
                                        font.weight: tabItem.isAct ? Font.DemiBold : Font.Normal
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }

                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: tabItem.isAct ? parent.width : 0
                                        height: 2
                                        radius: 1
                                        color: pickerWin.accentColor
                                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutExpo } }
                                    }

                                    MouseArea {
                                        id: tMa
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pickerWin.switchTab(tabWrap.index)
                                    }
                                }
                            }
                        }
                    }

                    // Quiet reset action — ONLY rendered when a theme-coupled deck has a manual override
                    Text {
                        visible: pickerWin.supportsAuto && !pickerWin.isTabAuto
                        anchors.right: parent.right
                        anchors.rightMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Follow theme"
                        color: autoMa.containsMouse ? pickerWin.accentColor : pickerWin.fgMuted
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 12
                        Behavior on color { ColorAnimation { duration: 120 } }

                        MouseArea {
                            id: autoMa
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pickerWin.commitAuto()
                        }
                    }
                }

                // 4x2 Visual Card Deck
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 4
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: pickerWin.activeCatalog

                        delegate: Rectangle {
                            id: vCard
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool selected: index === pickerWin.pickerIndex
                            readonly property bool isCurrent: {
                                if (pickerWin.activeTab === 0) return modelData.id === pickerWin.activeThemeId;
                                if (pickerWin.activeTab === 3) return !pickerWin.isTabAuto && modelData.id === pickerWin.lockStyle;
                                if (pickerWin.activeTab === 4) return modelData.id === pickerWin.clockStyle;
                                if (pickerWin.activeTab === 5) return modelData.id === pickerWin.powerStyle;
                                return modelData.id === pickerWin.effectiveCurrentId;
                            }
                            readonly property color cardAccent: (pickerWin.activeTab === 0 && modelData.accent) ? modelData.accent : pickerWin.accentColor

                            radius: pickerWin.cardRadius
                            color: selected ? pickerWin.cardHoverBg : pickerWin.cardIdleBg
                            border.width: selected ? 2 : 1
                            border.color: selected ? vCard.cardAccent : "#14FFFFFF"
                            scale: selected ? 1.012 : 1.0

                            Behavior on scale {
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 140 }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 9

                                // Miniature preview viewport
                                Rectangle {
                                    id: previewFrame
                                    readonly property string cardWallSrc: {
                                        if (pickerWin.activeTab !== 0) return "";
                                        var _r = pickerWin.themeWallRev;
                                        var w = pickerWin.themeWallpapers ? pickerWin.themeWallpapers[vCard.modelData.id] : "";
                                        if (w && w !== "") return w;
                                        if (vCard.modelData.style === "terracotta") return "file:///home/mtm/.config/hypr-themes/terracotta/banner.jpg";
                                        if (vCard.modelData.style === "yozakura") return "file:///home/mtm/.config/hypr-themes/yozakura/banner.jpg";
                                        return "";
                                    }

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: pickerWin.innerRadius
                                    color: "#060608"
                                    border.width: 1
                                    border.color: "#14FFFFFF"
                                    clip: true

                                    // =================================================
                                    // DECK 0: ORIGINAL BESPOKE 8 THEME PREVIEWS
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 0

                                        Image {
                                            anchors.fill: parent
                                            visible: previewFrame.cardWallSrc !== ""
                                            source: previewFrame.cardWallSrc
                                            fillMode: Image.PreserveAspectCrop
                                            sourceSize: Qt.size(360, 225)
                                            asynchronous: true
                                            cache: true
                                            smooth: true
                                            mipmap: true
                                            opacity: vCard.selected ? 0.92 : 0.76
                                            Behavior on opacity { NumberAnimation { duration: 160 } }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            visible: previewFrame.cardWallSrc !== ""
                                            gradient: Gradient {
                                                orientation: Gradient.Vertical
                                                GradientStop { position: 0.0; color: "#36050507" }
                                                GradientStop { position: 0.45; color: "#14050507" }
                                                GradientStop { position: 1.0; color: "#3A050507" }
                                            }
                                        }

                                            // Theme 1 (Flat matte bar + sharp 2px windows)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "flat"

                                                // Full-width flat black bar
                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    height: 15
                                                    color: "#E8000000"
                                                    border.width: 0

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: 1
                                                        color: "#1AFFFFFF"
                                                    }

                                                    // Left crimson crest + tiny app ticks
                                                    Rectangle {
                                                        x: 7; y: 5; width: 5; height: 5; radius: 1
                                                        color: "#dc2626"
                                                    }
                                                    Rectangle {
                                                        x: 18; y: 5; width: 10; height: 5; radius: 1
                                                        color: "#33FFFFFF"
                                                    }
                                                    // Center clock
                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 28; height: 4; radius: 1
                                                        color: "#ece7df"
                                                    }
                                                    // Right status + bell
                                                    Rectangle {
                                                        anchors.right: parent.right
                                                        anchors.rightMargin: 8
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 24; height: 4; radius: 1
                                                        color: "#55FFFFFF"
                                                    }
                                                }

                                                // Sharp 2px tiled windows
                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.topMargin: 22
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 5

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 130
                                                        radius: 2
                                                        color: "#B4111115"
                                                        border.width: 1
                                                        border.color: "#66ece7df"

                                                        Rectangle {
                                                            x: 10; y: 12; width: 46; height: 4; radius: 1; color: "#dc2626"
                                                        }
                                                        Rectangle {
                                                            x: 10; y: 22; width: 78; height: 3; radius: 1; color: "#35FFFFFF"
                                                        }
                                                        Rectangle {
                                                            x: 10; y: 30; width: 62; height: 3; radius: 1; color: "#22FFFFFF"
                                                        }
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 90
                                                        spacing: 5

                                                        Rectangle {
                                                            Layout.fillWidth: true
                                                            Layout.fillHeight: true
                                                            radius: 2
                                                            color: "#800D0D10"
                                                            border.width: 1
                                                            border.color: "#24FFFFFF"
                                                        }
                                                        Rectangle {
                                                            Layout.fillWidth: true
                                                            Layout.fillHeight: true
                                                            radius: 2
                                                            color: "#800D0D10"
                                                            border.width: 1
                                                            border.color: "#24FFFFFF"
                                                        }
                                                    }
                                                }
                                            }

                                            // Theme 2 (Unified floating top glass bar + rounded windows + right calendar/notify drawer)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "floating"

                                                // Floating unified top bar
                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.topMargin: 6
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    height: 14
                                                    radius: 6
                                                    color: "#E0141419"
                                                    border.width: 1
                                                    border.color: "#28FFFFFF"

                                                    Row {
                                                        anchors.left: parent.left
                                                        anchors.leftMargin: 6
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        spacing: 4
                                                        Rectangle { width: 6; height: 6; radius: 3; color: "#f4f1ea" }
                                                        Rectangle { width: 14; height: 5; radius: 2; color: "#38FFFFFF" }
                                                    }

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 24; height: 4; radius: 2; color: "#f4f1ea"
                                                    }

                                                    Rectangle {
                                                        anchors.right: parent.right
                                                        anchors.rightMargin: 6
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 10; height: 6; radius: 3; color: "#f4f1ea"
                                                    }
                                                }

                                                // Rounded smoked-glass window + sleek right calendar/notification drawer
                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.topMargin: 25
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 7

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 130
                                                        radius: 8
                                                        color: "#B4141419"
                                                        border.width: 1
                                                        border.color: "#88f4f1ea"

                                                        Rectangle {
                                                            x: 10; y: 12; width: 48; height: 4; radius: 2; color: "#f4f1ea"
                                                        }
                                                        Rectangle {
                                                            x: 10; y: 22; width: 68; height: 3; radius: 2; color: "#33FFFFFF"
                                                        }
                                                    }

                                                    // Mini calendar + notification drawer preview
                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 90
                                                        radius: 8
                                                        color: "#80101014"
                                                        border.width: 1
                                                        border.color: "#28FFFFFF"

                                                        ColumnLayout {
                                                            anchors.fill: parent
                                                            anchors.margins: 6
                                                            spacing: 4

                                                            Rectangle {
                                                                Layout.fillWidth: true
                                                                Layout.preferredHeight: 22
                                                                radius: 4
                                                                color: "#881A1A20"
                                                            }
                                                            Rectangle {
                                                                Layout.fillWidth: true
                                                                Layout.preferredHeight: 14
                                                                radius: 4
                                                                color: "#881A1A20"
                                                            }
                                                            Item { Layout.fillHeight: true }
                                                        }
                                                    }
                                                }
                                            }

                                            // Theme 3 (Velvet Indigo: midnight indigo + electric lavender floating islands + sculpted 14px windows)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "kintsugi"

                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: previewFrame.cardWallSrc === ""
                                                    gradient: Gradient {
                                                        orientation: Gradient.Vertical
                                                        GradientStop { position: 0.0; color: "#14131c" }
                                                        GradientStop { position: 1.0; color: "#0b0b0f" }
                                                    }
                                                }

                                                // Floating 3-island calm obsidian bar
                                                Row {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.topMargin: 6
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    spacing: 6

                                                    Rectangle {
                                                        width: 58; height: 12; radius: 6
                                                        color: "#E80B0B0F"; border.width: 1; border.color: "#339A8EC2"
                                                        Row {
                                                            anchors.centerIn: parent; spacing: 4
                                                            Rectangle { width: 5; height: 5; radius: 2.5; color: "#9a8ec2" }
                                                            Rectangle { width: 12; height: 3; radius: 1.5; color: "#9a8ec2"; anchors.verticalCenter: parent.verticalCenter }
                                                            Rectangle { width: 6; height: 3; radius: 1.5; color: "#44ebe9f2"; anchors.verticalCenter: parent.verticalCenter }
                                                        }
                                                    }
                                                    Rectangle {
                                                        width: 48; height: 12; radius: 6
                                                        color: "#E80B0B0F"; border.width: 1; border.color: "#339A8EC2"
                                                        Rectangle { anchors.centerIn: parent; width: 22; height: 3; radius: 1.5; color: "#ebe9f2" }
                                                    }
                                                    Rectangle {
                                                        width: 52; height: 12; radius: 6
                                                        color: "#E80B0B0F"; border.width: 1; border.color: "#339A8EC2"
                                                        Row {
                                                            anchors.centerIn: parent; spacing: 4
                                                            Rectangle { width: 10; height: 3; radius: 1.5; color: "#c0b8d8" }
                                                            Rectangle { width: 10; height: 3; radius: 1.5; color: "#9a8ec2" }
                                                        }
                                                    }
                                                }

                                                // Sculpted rounded Velvet preview window
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    anchors.topMargin: 24
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 10
                                                    anchors.bottomMargin: 10
                                                    radius: 10
                                                    color: "#A414141C"
                                                    border.width: 1
                                                    border.color: "#779A8EC2"

                                                    Rectangle {
                                                        x: 11; y: 12; width: 46; height: 4; radius: 2; color: "#9a8ec2"
                                                    }
                                                    Rectangle {
                                                        x: 11; y: 22; width: 84; height: 3; radius: 1.5; color: "#44ebe9f2"
                                                    }
                                                    Rectangle {
                                                        x: 11; y: 30; width: 60; height: 3; radius: 1.5; color: "#34c0b8d8"
                                                    }
                                                }
                                            }

                                            // Theme 4 (Nordic Frost: edge-to-edge slate bar + workspace pills + cool slate windows)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "nordic"

                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: previewFrame.cardWallSrc === ""
                                                    color: "#0c1016"
                                                }

                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    height: 15
                                                    color: "#E2121822"

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: 1
                                                        color: "#28A8C7E0"
                                                    }

                                                    Row {
                                                        x: 8; anchors.verticalCenter: parent.verticalCenter
                                                        spacing: 3
                                                        Rectangle { width: 12; height: 4; radius: 2; color: "#7aa2c4" }
                                                        Rectangle { width: 4; height: 4; radius: 2; color: "#5e758d" }
                                                        Rectangle { width: 4; height: 4; radius: 2; color: "#344456" }
                                                    }

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 34; height: 8; radius: 3
                                                        color: "#1CA8C7E0"
                                                    }

                                                    Rectangle {
                                                        anchors.right: parent.right
                                                        anchors.rightMargin: 8
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 12; height: 6; radius: 3; color: "#7aa2c4"
                                                    }
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.topMargin: 22
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 6

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 110
                                                        radius: 6
                                                        color: "#B4141B25"
                                                        border.width: 1
                                                        border.color: "#887aa2c4"

                                                        Rectangle { x: 10; y: 12; width: 44; height: 4; radius: 2; color: "#7aa2c4" }
                                                        Rectangle { x: 10; y: 22; width: 68; height: 3; radius: 1; color: "#38e5ecf4" }
                                                        Rectangle { x: 10; y: 30; width: 50; height: 3; radius: 1; color: "#22e5ecf4" }
                                                    }

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 68
                                                        radius: 6
                                                        color: "#8011161F"
                                                        border.width: 1
                                                        border.color: "#28E5ECF4"
                                                    }
                                                }
                                            }

                                            // Theme 5 (Matcha: sumi-pine obsidian + 3-pod ceremonial jade bento bar)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "matcha"

                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: previewFrame.cardWallSrc === ""
                                                    color: "#090c0a"
                                                }

                                                // Subtle diagonal ceremonial matcha ambient wash
                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: previewFrame.cardWallSrc === ""
                                                    gradient: Gradient {
                                                        orientation: Gradient.Vertical
                                                        GradientStop { position: 0.0; color: "#14A3C962" }
                                                        GradientStop { position: 0.45; color: "#00090C0A" }
                                                        GradientStop { position: 1.0; color: "#10090C0A" }
                                                    }
                                                }

                                                // 3-Pod Zen Bento Top Bar
                                                Item {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.topMargin: 6
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    height: 15

                                                    // Left Pod
                                                    Rectangle {
                                                        anchors.left: parent.left
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 52; height: 15; radius: 5
                                                        color: "#111613"
                                                        border.width: 1; border.color: "#22F1EFE6"

                                                        Row {
                                                            anchors.centerIn: parent; spacing: 3
                                                            Rectangle { width: 8; height: 6; radius: 2; color: "#a3c962" }
                                                            Rectangle { width: 6; height: 6; radius: 2; color: "#28A3C962" }
                                                            Rectangle { width: 6; height: 6; radius: 2; color: "#1AF1EFE6" }
                                                        }
                                                    }

                                                    // Center Dock Pod
                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 50; height: 15; radius: 5
                                                        color: "#111613"
                                                        border.width: 1; border.color: "#38A3C962"

                                                        Row {
                                                            anchors.centerIn: parent; spacing: 4
                                                            Rectangle { width: 7; height: 7; radius: 2; color: "#a3c962" }
                                                            Rectangle { width: 7; height: 7; radius: 2; color: "#36F1EFE6" }
                                                            Rectangle { width: 12; height: 5; radius: 2; color: "#2CA3C962"; anchors.verticalCenter: parent.verticalCenter }
                                                        }
                                                    }

                                                    // Right Telemetry Pod
                                                    Rectangle {
                                                        anchors.right: parent.right
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 44; height: 15; radius: 5
                                                        color: "#111613"
                                                        border.width: 1; border.color: "#22F1EFE6"

                                                        Row {
                                                            anchors.centerIn: parent; spacing: 4
                                                            Rectangle { width: 14; height: 4; radius: 2; color: "#78F1EFE6"; anchors.verticalCenter: parent.verticalCenter }
                                                            Rectangle { width: 8; height: 6; radius: 2; color: "#a3c962" }
                                                        }
                                                    }
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.topMargin: 27
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 6

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 108
                                                        radius: 7
                                                        color: "#B4111613"
                                                        border.width: 1
                                                        border.color: "#99a3c962"

                                                        Rectangle { x: 8; y: 11; width: 3; height: 14; radius: 1.5; color: "#a3c962" }
                                                        Rectangle { x: 16; y: 12; width: 42; height: 4; radius: 2; color: "#f1efe6" }
                                                        Rectangle { x: 16; y: 21; width: 62; height: 3; radius: 1; color: "#44cde0a0" }
                                                        Rectangle { x: 16; y: 29; width: 46; height: 3; radius: 1; color: "#22f1efe6" }
                                                    }

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 70
                                                        radius: 7
                                                        color: "#7E0E1310"
                                                        border.width: 1
                                                        border.color: "#24F1EFE6"
                                                    }
                                                }
                                            }

                                            // Theme 6 (Terracotta: volcanic obsidian left vertical studio rail)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "terracotta"

                                                // Left Vertical Volcanic Obsidian Studio Rail
                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.top: parent.top
                                                    anchors.bottom: parent.bottom
                                                    anchors.leftMargin: 7
                                                    anchors.topMargin: 7
                                                    anchors.bottomMargin: 7
                                                    width: 15
                                                    radius: 4
                                                    color: "#F00A0807"
                                                    border.width: 1
                                                    border.color: "#22F5EDE4"

                                                    // Top molten seal
                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.topMargin: 4
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 9; height: 9; radius: 2
                                                        color: "#e05a33"
                                                    }

                                                    // Vertical Roman workspace indicators
                                                    Column {
                                                        anchors.top: parent.top
                                                        anchors.topMargin: 18
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        spacing: 3
                                                        Rectangle { width: 9; height: 7; radius: 2; color: "#36E05A33"; border.width: 1; border.color: "#e05a33" }
                                                        Rectangle { width: 7; height: 5; radius: 1; color: "#55E6C296"; anchors.horizontalCenter: parent.horizontalCenter }
                                                        Rectangle { width: 7; height: 5; radius: 1; color: "#22F5EDE4"; anchors.horizontalCenter: parent.horizontalCenter }
                                                    }

                                                    // Stacked HH/MM clock ticks in center
                                                    Column {
                                                        anchors.centerIn: parent
                                                        anchors.verticalCenterOffset: 8
                                                        spacing: 2
                                                        Rectangle { width: 8; height: 3; radius: 1; color: "#ccf5ede4" }
                                                        Rectangle { width: 6; height: 1; color: "#e05a33"; anchors.horizontalCenter: parent.horizontalCenter }
                                                        Rectangle { width: 8; height: 3; radius: 1; color: "#cce6c296" }
                                                    }

                                                    // Bottom bell dot
                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        anchors.bottomMargin: 4
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 8; height: 8; radius: 2
                                                        color: "#e05a33"
                                                    }
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 28
                                                    anchors.topMargin: 7
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 7
                                                    spacing: 6

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 102
                                                        radius: 5
                                                        color: "#B40A0807"
                                                        border.width: 1
                                                        border.color: "#e05a33"

                                                        Rectangle { x: 8; y: 12; width: 40; height: 4; radius: 1; color: "#f5ede4" }
                                                        Rectangle { x: 8; y: 20; width: 22; height: 2; color: "#e05a33" }
                                                        Rectangle { x: 8; y: 28; width: 56; height: 3; radius: 1; color: "#44e6c296" }
                                                        Rectangle { x: 8; y: 36; width: 42; height: 3; radius: 1; color: "#22f5ede4" }
                                                    }

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 56
                                                        radius: 5
                                                        color: "#7E0A0807"
                                                        border.width: 1
                                                        border.color: "#28F5EDE4"
                                                    }
                                                }
                                            }

                                            // Theme 7 (Yozakura: night cherry blossom pill-capsule top bar)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "yozakura"

                                                Rectangle {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.topMargin: 6
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    height: 14
                                                    radius: 7
                                                    color: "#E40E0B10"
                                                    border.width: 1
                                                    border.color: "#44DFA3B7"

                                                    Row {
                                                        x: 5; anchors.verticalCenter: parent.verticalCenter
                                                        spacing: 3
                                                        Rectangle { width: 8; height: 8; radius: 4; color: "#dfa3b7" }
                                                        Rectangle { width: 10; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: "#2ADFA3B7" }
                                                    }
                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 32; height: 7; radius: 4
                                                        color: "#28DFA3B7"
                                                    }
                                                    Rectangle {
                                                        anchors.right: parent.right
                                                        anchors.rightMargin: 5
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 10; height: 6; radius: 3; color: "#dfa3b7"
                                                    }
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.topMargin: 26
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 6

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 108
                                                        radius: 8
                                                        color: "#B4141018"
                                                        border.width: 1
                                                        border.color: "#88dfa3b7"

                                                        Rectangle { x: 9; y: 11; width: 42; height: 4; radius: 2; color: "#dfa3b7" }
                                                        Rectangle { x: 9; y: 21; width: 62; height: 3; radius: 1; color: "#38f5eef2" }
                                                        Rectangle { x: 9; y: 29; width: 46; height: 3; radius: 1; color: "#28dfa3b7" }
                                                    }

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 64
                                                        radius: 8
                                                        color: "#7E0E0B10"
                                                        border.width: 1
                                                        border.color: "#28DFA3B7"
                                                    }
                                                }
                                            }

                                            // Theme 8 (Saffron: charcoal obsidian + flush top-edge crown & recessed wings)
                                            Item {
                                                anchors.fill: parent
                                                visible: vCard.modelData.style === "saffron"

                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: previewFrame.cardWallSrc === ""
                                                    color: "#0b0a07"
                                                }

                                                // Subtle sunlit saffron top ambient wash
                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: previewFrame.cardWallSrc === ""
                                                    gradient: Gradient {
                                                        orientation: Gradient.Vertical
                                                        GradientStop { position: 0.0; color: "#1AF4C430" }
                                                        GradientStop { position: 0.42; color: "#000B0A07" }
                                                        GradientStop { position: 1.0; color: "#140B0A07" }
                                                    }
                                                }

                                                // Flush Top-Edge Recessed Crown + Wings
                                                Item {
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    height: 17

                                                    // Left Wing
                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.left: parent.left
                                                        width: 52; height: 14
                                                        topLeftRadius: 0; topRightRadius: 0
                                                        bottomLeftRadius: 6; bottomRightRadius: 6
                                                        color: "#14120c"
                                                        border.width: 1; border.color: "#22F7F3E6"

                                                        Row {
                                                            anchors.centerIn: parent; spacing: 3
                                                            Rectangle { width: 8; height: 6; radius: 2; color: "#f4c430" }
                                                            Rectangle { width: 6; height: 6; radius: 2; color: "#30F4C430" }
                                                            Rectangle { width: 6; height: 6; radius: 2; color: "#1EF7F3E6" }
                                                        }
                                                    }

                                                    // Center Crown Notch with 2px saffron top crest
                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 56; height: 17
                                                        topLeftRadius: 0; topRightRadius: 0
                                                        bottomLeftRadius: 7; bottomRightRadius: 7
                                                        color: "#14120c"
                                                        border.width: 1; border.color: "#44F4C430"

                                                        Rectangle {
                                                            anchors.top: parent.top
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.leftMargin: 6
                                                            anchors.rightMargin: 6
                                                            height: 2
                                                            color: "#f4c430"
                                                        }

                                                        Row {
                                                            anchors.centerIn: parent
                                                            anchors.verticalCenterOffset: 1
                                                            spacing: 4
                                                            Rectangle { width: 14; height: 4; radius: 2; color: "#f7f3e6"; anchors.verticalCenter: parent.verticalCenter }
                                                            Rectangle { width: 16; height: 6; radius: 3; color: "#28F4C430"; anchors.verticalCenter: parent.verticalCenter }
                                                        }
                                                    }

                                                    // Right Telemetry Wing
                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.right: parent.right
                                                        width: 46; height: 14
                                                        topLeftRadius: 0; topRightRadius: 0
                                                        bottomLeftRadius: 6; bottomRightRadius: 6
                                                        color: "#14120c"
                                                        border.width: 1; border.color: "#22F7F3E6"

                                                        Row {
                                                            anchors.centerIn: parent; spacing: 4
                                                            Rectangle { width: 16; height: 6; radius: 3; color: "#17150f"; border.width: 1; border.color: "#22F7F3E6" }
                                                            Rectangle { width: 8; height: 6; radius: 2; color: "#f4c430" }
                                                        }
                                                    }
                                                }

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.topMargin: 25
                                                    anchors.leftMargin: 8
                                                    anchors.rightMargin: 8
                                                    anchors.bottomMargin: 8
                                                    spacing: 6

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 108
                                                        radius: 7
                                                        color: "#B414120C"
                                                        border.width: 1
                                                        border.color: "#99f4c430"

                                                        Rectangle { x: 8; y: 10; width: 22; height: 2; radius: 1; color: "#f4c430" }
                                                        Rectangle { x: 8; y: 17; width: 46; height: 4; radius: 2; color: "#f7f3e6" }
                                                        Rectangle { x: 8; y: 26; width: 64; height: 3; radius: 1; color: "#44fde68a" }
                                                        Rectangle { x: 8; y: 34; width: 44; height: 3; radius: 1; color: "#24f7f3e6" }
                                                    }

                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        Layout.preferredWidth: 70
                                                        radius: 7
                                                        color: "#7E110F0A"
                                                        border.width: 1
                                                        border.color: "#24F7F3E6"
                                                    }
                                                }
                                            }
                                    }

                                    // =================================================
                                    // DECK 1: STATUS BAR PREVIEWS (LIVE DESKTOP CONTEXT)
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 1

                                        readonly property string bid: vCard.modelData.id

                                        // Live wallpaper backdrop so bar geometry reads in real desktop context
                                        Image {
                                            anchors.fill: parent
                                            visible: pickerWin.currentWallSrc !== ""
                                            source: pickerWin.activeTab === 1 ? pickerWin.currentWallSrc : ""
                                            fillMode: Image.PreserveAspectCrop
                                            sourceSize: Qt.size(360, 225)
                                            asynchronous: true
                                            cache: true
                                            smooth: true
                                            opacity: vCard.selected ? 0.56 : 0.42
                                            Behavior on opacity { NumberAnimation { duration: 150 } }
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            gradient: Gradient {
                                                orientation: Gradient.Vertical
                                                GradientStop { position: 0.0; color: pickerWin.bgTint(0.45) }
                                                GradientStop { position: 1.0; color: pickerWin.bgTint(0.75) }
                                            }
                                        }

                                        // Subtle tiled desktop window panes showing bar exclusion geometry
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.topMargin: parent.bid === "terracotta" ? 10 : 38
                                            anchors.leftMargin: parent.bid === "terracotta" ? 36 : 10
                                            anchors.rightMargin: 10
                                            anchors.bottomMargin: 10
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 120
                                                radius: pickerWin.isSumi ? 2 : 7
                                                color: pickerWin.bgTint(0.58)
                                                border.width: 1; border.color: pickerWin.fgTint(0.10)
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 72
                                                radius: pickerWin.isSumi ? 2 : 7
                                                color: pickerWin.bgTint(0.44)
                                                border.width: 1; border.color: pickerWin.fgTint(0.08)
                                            }
                                        }

                                        // 01 Flat Rail — full-width matte top bar
                                        Rectangle {
                                            visible: parent.bid === "sumi-ink"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            height: 24; color: pickerWin.bgTint(0.96)
                                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: pickerWin.fgTint(0.14) }
                                            Rectangle { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 1; color: pickerWin.accentColor }
                                            Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 5; radius: 1; color: pickerWin.fgTint(0.35) }
                                        }

                                        // 02 Floating — inset unified floating smoked-glass bar
                                        Rectangle {
                                            visible: parent.bid === "monolith"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 24; radius: 9; color: pickerWin.bgTint(0.92)
                                            border.width: 1; border.color: pickerWin.fgTint(0.18)
                                            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 5; color: pickerWin.accentColor }
                                            Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 8; radius: 4; color: pickerWin.accentColor }
                                        }

                                        // 03 Velvet — 3 floating rounded pill islands
                                        RowLayout {
                                            visible: parent.bid === "kintsugi"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 22; spacing: 8
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 11; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.aTint(0.42); Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: pickerWin.accentColor } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 66; Layout.fillHeight: true; radius: 11; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.aTint(0.50); Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 11; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.aTint(0.42); Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 7; radius: 4; color: pickerWin.accentColor } }
                                        }

                                        // 04 Nordic — frost ledger bar with center recessed capsule
                                        Rectangle {
                                            visible: parent.bid === "nordic"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 7; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 24; radius: 6; color: pickerWin.bgTint(0.93)
                                            border.width: 1; border.color: pickerWin.aTint(0.32)
                                            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 7; radius: 2; color: pickerWin.accentColor }
                                            Rectangle { anchors.centerIn: parent; width: 52; height: 15; radius: 4; color: pickerWin.aTint(0.18); Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true } }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor }
                                        }

                                        // 05 Bento — 3 floating obsidian bento pods
                                        RowLayout {
                                            visible: parent.bid === "matcha"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 24; spacing: 8
                                            Rectangle { Layout.preferredWidth: 58; Layout.fillHeight: true; radius: 7; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.fgTint(0.16); Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 3; color: pickerWin.accentColor } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 70; Layout.fillHeight: true; radius: 7; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.aTint(0.45); Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 56; Layout.fillHeight: true; radius: 7; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.fgTint(0.16); Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 3; color: pickerWin.accentColor } }
                                        }

                                        // 06 Side Rail — left vertical studio rail
                                        Rectangle {
                                            visible: parent.bid === "terracotta"
                                            anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                                            anchors.margins: 8; width: 22; radius: 7; color: pickerWin.bgTint(0.95)
                                            border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Rectangle { anchors.top: parent.top; anchors.topMargin: 7; anchors.horizontalCenter: parent.horizontalCenter; width: 9; height: 9; radius: 3; color: pickerWin.accentColor }
                                            Column {
                                                anchors.centerIn: parent; spacing: 1
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true }
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowMM; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; font.bold: true }
                                            }
                                            Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 7; anchors.horizontalCenter: parent.horizontalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor }
                                        }

                                        // 07 Capsule — soft accent-tinted full pills
                                        RowLayout {
                                            visible: parent.bid === "yozakura"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 22; spacing: 8
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 11; color: pickerWin.aTint(0.20); border.width: 1; border.color: pickerWin.aTint(0.48); Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor } }
                                            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 11; color: pickerWin.bgTint(0.94); border.width: 1; border.color: pickerWin.aTint(0.48); Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true } }
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 11; color: pickerWin.aTint(0.20); border.width: 1; border.color: pickerWin.aTint(0.48); Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 8; radius: 4; color: pickerWin.accentColor } }
                                        }

                                        // 08 Crown — flush top-edge recessed center crown notch + wings
                                        Item {
                                            visible: parent.bid === "saffron"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 26
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 54; height: 20; bottomLeftRadius: 7; bottomRightRadius: 7; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.fgTint(0.18); Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 7; radius: 2; color: pickerWin.accentColor } }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; width: 72; height: 25; bottomLeftRadius: 8; bottomRightRadius: 8; color: pickerWin.bgTint(0.96); border.width: 1; border.color: pickerWin.aTint(0.55)
                                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 8; anchors.rightMargin: 8; height: 2; color: pickerWin.accentColor }
                                                Text { anchors.centerIn: parent; anchors.verticalCenterOffset: 1; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9; font.bold: true }
                                            }
                                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 54; height: 20; bottomLeftRadius: 7; bottomRightRadius: 7; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.fgTint(0.18); Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 7; radius: 2; color: pickerWin.accentColor } }
                                        }
                                    }

                                    // =================================================
                                    // DECK 2: LAUNCHER PREVIEWS (REAL WALLPAPER SCRIM + ART)
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 2

                                        readonly property string lid: vCard.modelData.id

                                        Image {
                                            anchors.fill: parent
                                            visible: pickerWin.currentWallSrc !== ""
                                            source: pickerWin.activeTab === 2 ? pickerWin.currentWallSrc : ""
                                            fillMode: Image.PreserveAspectCrop
                                            sourceSize: Qt.size(360, 225)
                                            asynchronous: true
                                            cache: true
                                            smooth: true
                                            opacity: 0.34
                                        }
                                        Rectangle { anchors.fill: parent; color: pickerWin.bgTint(0.55) }

                                        // 01 Editorial — pitch-black sharp split deck (top command bar, left list + right wallpaper inspector)
                                        Rectangle {
                                            visible: parent.lid === "sumi-ink"
                                            anchors.centerIn: parent; width: 162; height: 92; radius: 3
                                            color: "#F4040406"; border.width: 1; border.color: "#22FFFFFF"
                                            clip: true
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 32; height: 2; color: pickerWin.accentColor; z: 2 }
                                            ColumnLayout {
                                                anchors.fill: parent; spacing: 0
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 18; color: "#08080B"
                                                    Text { x: 7; anchors.verticalCenter: parent.verticalCenter; text: pickerWin.themeMark; color: pickerWin.accentColor; font.family: "Noto Sans CJK JP"; font.pixelSize: 9; font.bold: true }
                                                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.bottom: parent.bottom; width: 16; height: 2; color: pickerWin.accentColor }
                                                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#18FFFFFF" }
                                                }
                                                RowLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0
                                                    ColumnLayout {
                                                        Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 6; spacing: 4
                                                        Rectangle {
                                                            Layout.fillWidth: true; Layout.preferredHeight: 13; radius: 1; color: "#14FFFFFF"
                                                            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 2; color: pickerWin.accentColor }
                                                        }
                                                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 1; color: "#0AFFFFFF" }
                                                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 1; color: "#07FFFFFF" }
                                                        Item { Layout.fillHeight: true }
                                                    }
                                                    Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: "#16FFFFFF" }
                                                    ColumnLayout {
                                                        Layout.preferredWidth: 56; Layout.fillHeight: true; Layout.margins: 6; spacing: 5
                                                        Rectangle {
                                                            Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 2; color: "#0B0B0F"; border.width: 1; border.color: "#1AFFFFFF"; clip: true
                                                            Image { anchors.fill: parent; visible: pickerWin.currentWallSrc !== ""; source: (pickerWin.activeTab === 2 && vCard.modelData.id === "sumi-ink") ? pickerWin.currentWallSrc : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(360, 225); asynchronous: true; cache: true }
                                                        }
                                                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 6; radius: 1; color: "#24FFFFFF" }
                                                        Rectangle { Layout.preferredWidth: 32; Layout.preferredHeight: 4; radius: 1; color: "#12FFFFFF" }
                                                        Item { Layout.fillHeight: true }
                                                    }
                                                }
                                            }
                                        }

                                        // 02 Spotlight — pitch-black detached command blade + precision list sheet
                                        ColumnLayout {
                                            visible: parent.lid === "monolith"
                                            anchors.centerIn: parent; width: 152; spacing: 5
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 4
                                                color: "#F4040406"; border.width: 1; border.color: pickerWin.accentColor
                                                Text { x: 7; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8 }
                                                Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.bottom: parent.bottom; width: 14; height: 2; color: pickerWin.accentColor }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 66; radius: 4
                                                color: "#F2040406"; border.width: 1; border.color: "#1EFFFFFF"; clip: true
                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: 6; spacing: 4
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 13; radius: 2; color: "#14FFFFFF"
                                                        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 2; color: pickerWin.accentColor }
                                                    }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 2; color: "#09FFFFFF" }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 2; color: "#06FFFFFF" }
                                                    Item { Layout.fillHeight: true }
                                                }
                                            }
                                        }

                                        // 03 Gallery — left command column + right rounded live art
                                        Rectangle {
                                            visible: parent.lid === "kintsugi"
                                            anchors.centerIn: parent; width: 162; height: 92; radius: 12
                                            color: pickerWin.bgTint(0.96); border.width: 1; border.color: pickerWin.aTint(0.36)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 8
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 16; radius: 7
                                                        color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.50)
                                                        Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8 }
                                                    }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 6; color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 5; color: pickerWin.tonalBg }
                                                    Item { Layout.fillHeight: true }
                                                }
                                                ClippingRectangle {
                                                    Layout.preferredWidth: 50; Layout.fillHeight: true; radius: 8
                                                    color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.40)
                                                    Image { anchors.fill: parent; visible: pickerWin.currentWallSrc !== ""; source: (pickerWin.activeTab === 2 && vCard.modelData.id === "kintsugi") ? pickerWin.currentWallSrc : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(360, 225); asynchronous: true; cache: true }
                                                }
                                            }
                                        }

                                        // 04 Minimal — narrow centered frosted spotlight
                                        Rectangle {
                                            visible: parent.lid === "nordic"
                                            anchors.centerIn: parent; width: 126; height: 92; radius: 10
                                            color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.aTint(0.32)
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 9; spacing: 6
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 17; radius: 6
                                                    color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor
                                                    Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8 }
                                                }
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 5; color: pickerWin.accentColor }
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 4; color: pickerWin.tonalBg }
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 4; color: pickerWin.tonalBg }
                                                Item { Layout.fillHeight: true }
                                            }
                                        }

                                        // 05 Zen Bento — left list + right elevated icon card
                                        Rectangle {
                                            visible: parent.lid === "matcha"
                                            anchors.centerIn: parent; width: 162; height: 92; radius: 12
                                            color: pickerWin.bgTint(0.96); border.width: 1; border.color: pickerWin.aTint(0.36)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 8
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 16; radius: 6
                                                        color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor
                                                        Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8 }
                                                    }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 5; color: pickerWin.aTint(0.28) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 4; color: pickerWin.tonalBg }
                                                    Item { Layout.fillHeight: true }
                                                }
                                                Rectangle {
                                                    Layout.preferredWidth: 54; Layout.fillHeight: true; radius: 8
                                                    color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.30)
                                                    Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 6; color: pickerWin.accentColor }
                                                }
                                            }
                                        }

                                        // 06 Folio — left-docked pitch-black vertical studio drawer
                                        Rectangle {
                                            visible: parent.lid === "terracotta"
                                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 9
                                            width: 96; radius: 5; color: "#F4040406"
                                            border.width: 1; border.color: "#1EFFFFFF"; clip: true
                                            Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 2; color: pickerWin.accentColor; z: 2 }
                                            ColumnLayout {
                                                anchors.fill: parent; spacing: 0
                                                Item {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 26; clip: true
                                                    Image { anchors.fill: parent; visible: pickerWin.currentWallSrc !== ""; source: (pickerWin.activeTab === 2 && vCard.modelData.id === "terracotta") ? pickerWin.currentWallSrc : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(360, 225); asynchronous: true; cache: true }
                                                    Rectangle { anchors.fill: parent; color: "#88040406" }
                                                    Text { anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 5; text: pickerWin.themeMark; color: pickerWin.accentColor; font.family: "Noto Sans CJK JP"; font.pixelSize: 9; font.bold: true }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 6; spacing: 4
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 3
                                                        color: "#070709"; border.width: 1; border.color: pickerWin.accentColor
                                                        Text { x: 5; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 7 }
                                                    }
                                                    Rectangle {
                                                        Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 2; color: "#14FFFFFF"
                                                        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 2; color: pickerWin.accentColor }
                                                    }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 10; radius: 2; color: "#08FFFFFF" }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 10; radius: 2; color: "#06FFFFFF" }
                                                    Item { Layout.fillHeight: true }
                                                }
                                            }
                                        }

                                        // 07 Grid — centered pitch-black 3-column architectural matrix
                                        Rectangle {
                                            visible: parent.lid === "yozakura"
                                            anchors.centerIn: parent; width: 162; height: 92; radius: 6
                                            color: "#F4040406"; border.width: 1; border.color: "#1EFFFFFF"; clip: true
                                            ColumnLayout {
                                                anchors.fill: parent; spacing: 0
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 18; color: "#08080B"
                                                    Text { x: 7; anchors.verticalCenter: parent.verticalCenter; text: pickerWin.themeMark; color: pickerWin.accentColor; font.family: "Noto Sans CJK JP"; font.pixelSize: 9; font.bold: true }
                                                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.bottom: parent.bottom; width: 14; height: 2; color: pickerWin.accentColor }
                                                    Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: "#16FFFFFF" }
                                                }
                                                GridLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 7; columns: 3; columnSpacing: 5; rowSpacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: "#14FFFFFF"; border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: "#08FFFFFF" }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: "#08FFFFFF" }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: "#08FFFFFF" }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: "#08FFFFFF" }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 3; color: "#08FFFFFF" }
                                                }
                                            }
                                        }

                                        // 08 Crown — top-docked command crown + 2-col grid
                                        Rectangle {
                                            visible: parent.lid === "saffron"
                                            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                                            width: 162; height: 88; bottomLeftRadius: 11; bottomRightRadius: 11
                                            color: pickerWin.bgTint(0.96); border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 18; anchors.rightMargin: 18; height: 2; color: pickerWin.accentColor }
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 9; spacing: 6
                                                Rectangle {
                                                    Layout.fillWidth: true; Layout.preferredHeight: 16; radius: 6
                                                    color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor
                                                    Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8 }
                                                }
                                                GridLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 2; columnSpacing: 5; rowSpacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 5; color: pickerWin.aTint(0.32); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 5; color: pickerWin.tonalBg }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 5; color: pickerWin.tonalBg }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 5; color: pickerWin.tonalBg }
                                                }
                                            }
                                        }
                                    }

                                    // =================================================
                                    // DECK 3: 8 DISCIPLINED HYPRLOCK PREVIEWS
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 3

                                        readonly property string kid: vCard.modelData.id
                                        readonly property real backdropAlpha: {
                                            if (kid === "atelier") return 0.86;
                                            if (kid === "horizon") return 0.78;
                                            if (kid === "monument") return 0.44;
                                            if (kid === "editorial" || kid === "sumi") return 0.24;
                                            if (kid === "gallery" || kid === "medallion") return 0.22;
                                            return 0.16;
                                        }

                                        // Single shared cached backdrop per card (eliminates 80x duplicate uncached decodes)
                                        Image {
                                            anchors.fill: parent
                                            visible: pickerWin.currentWallSrc !== ""
                                            source: pickerWin.activeTab === 3 ? pickerWin.currentWallSrc : ""
                                            fillMode: Image.PreserveAspectCrop
                                            sourceSize: Qt.size(360, 225)
                                            asynchronous: true
                                            cache: true
                                            smooth: true
                                            opacity: parent.backdropAlpha
                                        }

                                        // 01 Horizon — Full live wallpaper + quiet bottom-left stack
                                        Item {
                                            visible: parent.kid === "horizon"
                                            anchors.fill: parent
                                            Rectangle {
                                                anchors.fill: parent
                                                gradient: Gradient {
                                                    orientation: Gradient.Vertical
                                                    GradientStop { position: 0.0; color: "#14000000" }
                                                    GradientStop { position: 1.0; color: "#78000000" }
                                                }
                                            }
                                            Column {
                                                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 12; spacing: 3
                                                Text { text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "Inter"; font.weight: Font.Medium; font.pixelSize: 22 }
                                                Rectangle { width: 68; height: 11; radius: 6; color: pickerWin.bgTint(0.84); border.width: 1; border.color: pickerWin.fgTint(0.24) }
                                            }
                                        }

                                        // 02 Atelier — 68/32 Split: live wallpaper left + right-aligned obsidian column
                                        Item {
                                            visible: parent.kid === "atelier"
                                            anchors.fill: parent
                                            Rectangle {
                                                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                                                width: Math.round(parent.width * 0.40); color: pickerWin.bgTint(0.96)
                                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: pickerWin.fgTint(0.12) }
                                                Column {
                                                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                                                    Text { anchors.right: parent.right; text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "Inter"; font.weight: Font.ExtraBold; font.pixelSize: 21 }
                                                    Text { anchors.right: parent.right; text: pickerWin.nowMM; color: pickerWin.accentColor; font.family: "Inter"; font.weight: Font.ExtraBold; font.pixelSize: 21 }
                                                    Item { width: 1; height: 4 }
                                                    Rectangle { anchors.right: parent.right; width: 58; height: 10; radius: 4; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18) }
                                                }
                                            }
                                        }

                                        // 03 Gallery — Centered obsidian folio + 4:5 portrait print left + Inter SemiBold right
                                        Item {
                                            visible: parent.kid === "gallery"
                                            anchors.fill: parent
                                            Rectangle {
                                                anchors.centerIn: parent; width: 160; height: 92; radius: 10
                                                color: pickerWin.bgTint(0.96); border.width: 1; border.color: pickerWin.fgTint(0.12)
                                                RowLayout {
                                                    anchors.fill: parent; anchors.margins: 9; spacing: 9
                                                    ClippingRectangle {
                                                        Layout.preferredWidth: 58; Layout.fillHeight: true; radius: 6
                                                        color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.12)
                                                        Image { anchors.fill: parent; visible: pickerWin.currentWallSrc !== ""; source: (pickerWin.activeTab === 3 && vCard.modelData.id === "gallery") ? pickerWin.currentWallSrc : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(360, 225); asynchronous: true; cache: true }
                                                    }
                                                    Column {
                                                        Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 6
                                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 19 }
                                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 11; radius: 4; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.52) }
                                                    }
                                                }
                                            }
                                        }

                                        // 04 Monument — Oversized bold centerpiece over dimmed wallpaper
                                        Item {
                                            visible: parent.kid === "monument"
                                            anchors.fill: parent
                                            Column {
                                                anchors.centerIn: parent; spacing: 8
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "Inter"; font.weight: Font.ExtraBold; font.pixelSize: 34 }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 66; height: 11; radius: 6; color: pickerWin.bgTint(0.82); border.width: 1; border.color: pickerWin.fgTint(0.24) }
                                            }
                                        }

                                        // 05 Editorial — Inter SemiBold top-left + diagonal bottom-right input
                                        Item {
                                            visible: parent.kid === "editorial"
                                            anchors.fill: parent
                                            Column {
                                                anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 14; spacing: 4
                                                Text { text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "Inter"; font.weight: Font.DemiBold; font.pixelSize: 24 }
                                                Rectangle { width: 36; height: 1; color: pickerWin.accentColor }
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: 14
                                                width: 72; height: 13; radius: 5; color: pickerWin.bgTint(0.92); border.width: 1; border.color: pickerWin.aTint(0.56)
                                            }
                                        }

                                        // 06 Medallion — True circular live wallpaper disc + clean stack
                                        Item {
                                            visible: parent.kid === "medallion"
                                            anchors.fill: parent
                                            Column {
                                                anchors.centerIn: parent; spacing: 5
                                                ClippingRectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 40; height: 40; radius: 20
                                                    color: pickerWin.tonalBg; border.width: 2; border.color: pickerWin.aTint(0.75)
                                                    Image { anchors.fill: parent; visible: pickerWin.currentWallSrc !== ""; source: (pickerWin.activeTab === 3 && vCard.modelData.id === "medallion") ? pickerWin.currentWallSrc : ""; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(360, 225); asynchronous: true; cache: true }
                                                }
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "Inter"; font.weight: Font.Medium; font.pixelSize: 19 }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 11; radius: 6; color: pickerWin.bgTint(0.90); border.width: 1; border.color: pickerWin.fgTint(0.20) }
                                            }
                                        }

                                        // 07 Sumi — Quiet right kanji watermark + strict left-aligned mono stack
                                        Item {
                                            visible: parent.kid === "sumi"
                                            anchors.fill: parent
                                            Text {
                                                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                                                text: pickerWin.themeMark; color: pickerWin.aTint(0.18)
                                                font.family: "Noto Sans CJK JP"; font.pixelSize: 66
                                            }
                                            Column {
                                                anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                                Text { text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 21; font.bold: true }
                                                Rectangle { width: 70; height: 12; radius: 4; color: pickerWin.bgTint(0.92); border.width: 1; border.color: pickerWin.aTint(0.56) }
                                            }
                                        }

                                        // 08 Monolith — Sculpted centered obsidian glass card on deep canvas
                                        Item {
                                            visible: parent.kid === "monolith"
                                            anchors.fill: parent
                                            Rectangle {
                                                anchors.centerIn: parent; width: 108; height: 84; radius: 10
                                                color: pickerWin.bgTint(0.96); border.width: 1; border.color: pickerWin.fgTint(0.12)
                                                Column {
                                                    anchors.centerIn: parent; spacing: 5
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.themeMark; color: pickerWin.accentColor; font.family: "Noto Sans CJK JP"; font.pixelSize: 10 }
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.weight: Font.DemiBold; font.pixelSize: 18 }
                                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 76; height: 12; radius: 5; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.50) }
                                                }
                                            }
                                        }
                                    }

                                    // =================================================
                                    // DECK 4: 8 FLOATING CLOCK PREVIEWS
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 4

                                        // 01 Minimal
                                        Column {
                                            visible: vCard.modelData.id === "minimal"
                                            anchors.centerIn: parent
                                            spacing: 6

                                            Row {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                spacing: 4
                                                Text {
                                                    text: pickerWin.nowHH + ":" + pickerWin.nowMM
                                                    color: pickerWin.fgPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 30
                                                    font.bold: true
                                                }
                                                Text {
                                                    anchors.bottom: parent.bottom
                                                    anchors.bottomMargin: 4
                                                    text: "32"
                                                    color: pickerWin.accentColor
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 12
                                                }
                                            }
                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 78; height: 3; radius: 1; color: pickerWin.fgTint(0.28)
                                            }
                                        }

                                        // 02 Stacked
                                        Column {
                                            visible: vCard.modelData.id === "stacked"
                                            anchors.centerIn: parent
                                            spacing: -6

                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: pickerWin.nowHH
                                                color: pickerWin.fgPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 38
                                                font.bold: true
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: pickerWin.nowMM
                                                color: pickerWin.accentColor
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 38
                                                font.bold: true
                                            }
                                        }

                                        // 03 Flip
                                        Row {
                                            visible: vCard.modelData.id === "flip"
                                            anchors.centerIn: parent
                                            spacing: 10

                                            Repeater {
                                                model: [pickerWin.nowHH, pickerWin.nowMM]
                                                delegate: Rectangle {
                                                    required property string modelData
                                                    required property int index
                                                    width: 62; height: 54; radius: 8
                                                    color: pickerWin.tonalBg
                                                    border.width: 1
                                                    border.color: pickerWin.fgTint(0.18)

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData
                                                        color: index === 1 ? pickerWin.accentColor : pickerWin.fgPrimary
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 26
                                                        font.bold: true
                                                    }
                                                    Rectangle {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: 2
                                                        color: "#060608"
                                                    }
                                                }
                                            }
                                        }

                                        // 04 Analog
                                        Rectangle {
                                            visible: vCard.modelData.id === "analog"
                                            anchors.centerIn: parent
                                            width: 88; height: 88; radius: 44
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.18)

                                            Repeater {
                                                model: 4
                                                delegate: Item {
                                                    required property int index
                                                    anchors.fill: parent
                                                    rotation: index * 90
                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.topMargin: 6
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        width: 2; height: 7; radius: 1; color: pickerWin.fgTint(0.45)
                                                    }
                                                }
                                            }
                                            Item {
                                                anchors.fill: parent
                                                rotation: 310
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 20; width: 3; height: 24; radius: 1; color: pickerWin.fgPrimary }
                                            }
                                            Item {
                                                anchors.fill: parent
                                                rotation: 55
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 2; height: 32; radius: 1; color: pickerWin.fgMuted }
                                            }
                                            Item {
                                                anchors.fill: parent
                                                rotation: 195
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 11; width: 1; height: 36; color: pickerWin.accentColor }
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 6; height: 6; radius: 3; color: pickerWin.accentColor
                                            }
                                        }

                                        // 05 Editorial
                                        Column {
                                            visible: vCard.modelData.id === "editorial"
                                            anchors.centerIn: parent
                                            width: parent.width - 36
                                            spacing: 8

                                            Rectangle { width: 58; height: 3; radius: 1; color: pickerWin.fgTint(0.28) }

                                            Row {
                                                spacing: 3
                                                Text {
                                                    text: pickerWin.nowHH + ":" + pickerWin.nowMM
                                                    color: pickerWin.fgPrimary
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 25
                                                    font.bold: true
                                                }
                                                Text {
                                                    anchors.bottom: parent.bottom
                                                    anchors.bottomMargin: 3
                                                    text: ":32"
                                                    color: pickerWin.accentColor
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 13
                                                }
                                            }

                                            Rectangle {
                                                width: parent.width; height: 3; radius: 1; color: pickerWin.fgTint(0.14)
                                                Rectangle { width: Math.round(parent.width * 0.62); height: 3; radius: 1; color: pickerWin.accentColor }
                                            }
                                        }

                                        // 06 Orbit
                                        Rectangle {
                                            visible: vCard.modelData.id === "orbit"
                                            anchors.centerIn: parent
                                            width: 90; height: 90; radius: 45
                                            color: pickerWin.bgTint(0.92)
                                            border.width: 3
                                            border.color: pickerWin.accentColor

                                            Text {
                                                anchors.centerIn: parent
                                                text: pickerWin.nowHH + ":" + pickerWin.nowMM
                                                color: pickerWin.fgPrimary
                                                font.family: "JetBrainsMono Nerd Font"
                                                font.pixelSize: 17
                                                font.bold: true
                                            }
                                        }

                                        // 07 Word
                                        Column {
                                            visible: vCard.modelData.id === "word"
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Text {
                                                text: "IT IS"
                                                color: pickerWin.fgDim
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: 10
                                                font.bold: true
                                                font.letterSpacing: 1
                                            }
                                            Text {
                                                text: "QUARTER"
                                                color: pickerWin.accentColor
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: 15
                                                font.bold: true
                                                font.letterSpacing: 1
                                            }
                                            Text {
                                                text: "PAST TWO"
                                                color: pickerWin.fgPrimary
                                                font.family: "IBM Plex Sans"
                                                font.pixelSize: 15
                                                font.bold: true
                                                font.letterSpacing: 1
                                            }
                                        }

                                        // 08 Folio (Asymmetric Timepiece + Day Stamp)
                                        Rectangle {
                                            visible: vCard.modelData.id === "folio"
                                            anchors.centerIn: parent
                                            width: 178
                                            height: 76
                                            radius: 10
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.margins: 10
                                                spacing: 10

                                                Column {
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignVCenter
                                                    spacing: 7

                                                    Text {
                                                        text: pickerWin.nowHH + ":" + pickerWin.nowMM
                                                        color: pickerWin.fgPrimary
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 22
                                                        font.bold: true
                                                    }

                                                    Rectangle {
                                                        width: 82; height: 3; radius: 1; color: pickerWin.fgTint(0.14)
                                                        Rectangle { width: 52; height: 3; radius: 1; color: pickerWin.accentColor }
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredWidth: 1
                                                    Layout.fillHeight: true
                                                    Layout.topMargin: 4
                                                    Layout.bottomMargin: 4
                                                    color: pickerWin.fgTint(0.16)
                                                }

                                                Column {
                                                    Layout.preferredWidth: 42
                                                    Layout.alignment: Qt.AlignVCenter
                                                    spacing: 2

                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: pickerWin.nowDayNum
                                                        color: pickerWin.accentColor
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 22
                                                        font.bold: true
                                                    }

                                                    Text {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: pickerWin.nowMonthShort
                                                        color: pickerWin.fgMuted
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 9
                                                        font.bold: true
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // =================================================
                                    // DECK 5: 8 POWER / LOGOUT MENU PREVIEWS
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 5

                                        // 01 Classic: 6-tile horizontal wlogout strip
                                        Row {
                                            visible: vCard.modelData.id === "classic"
                                            anchors.centerIn: parent
                                            spacing: 5

                                            Repeater {
                                                model: 6
                                                delegate: Rectangle {
                                                    required property int index
                                                    width: 26
                                                    height: 48
                                                    radius: 5
                                                    color: index === 0 ? pickerWin.aTint(0.22) : pickerWin.tonalBg
                                                    border.width: 1
                                                    border.color: index === 0 ? pickerWin.accentColor : pickerWin.fgTint(0.14)

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 8; height: 8; radius: 4
                                                        color: index === 5 ? "#dc2626" : (index === 0 ? pickerWin.accentColor : pickerWin.fgDim)
                                                    }
                                                }
                                            }
                                        }

                                        // 02 Capsule: kinetic accordion pill
                                        Rectangle {
                                            visible: vCard.modelData.id === "capsule"
                                            anchors.centerIn: parent
                                            width: 176
                                            height: 36
                                            radius: 18
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 5

                                                Rectangle { width: 48; height: 24; radius: 12; color: pickerWin.accentColor }
                                                Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter; color: pickerWin.fgTint(0.14) }
                                                Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter; color: pickerWin.fgTint(0.14) }
                                                Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter; color: pickerWin.fgTint(0.14) }
                                                Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter; color: pickerWin.fgTint(0.14) }
                                                Rectangle { width: 20; height: 20; radius: 10; anchors.verticalCenter: parent.verticalCenter; color: "#44dc2626" }
                                            }
                                        }

                                        // 03 Bento: 3x2 architectural glass grid
                                        Rectangle {
                                            visible: vCard.modelData.id === "bento"
                                            anchors.centerIn: parent
                                            width: 136
                                            height: 84
                                            radius: 10
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            Grid {
                                                anchors.centerIn: parent
                                                columns: 3
                                                spacing: 6

                                                Repeater {
                                                    model: 6
                                                    delegate: Rectangle {
                                                        required property int index
                                                        width: 36; height: 31; radius: 6
                                                        color: index === 0 ? pickerWin.accentColor : (index === 5 ? "#38dc2626" : pickerWin.fgTint(0.12))
                                                    }
                                                }
                                            }
                                        }

                                        // 04 Rail: right-edge vertical drawer
                                        Rectangle {
                                            visible: vCard.modelData.id === "rail"
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.rightMargin: 14
                                            width: 60
                                            height: 118
                                            radius: 9
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 4

                                                Repeater {
                                                    model: 6
                                                    delegate: Rectangle {
                                                        required property int index
                                                        width: 46; height: 14; radius: 4
                                                        color: index === 0 ? pickerWin.accentColor : (index === 5 ? "#42dc2626" : pickerWin.fgTint(0.12))
                                                    }
                                                }
                                            }
                                        }

                                        // 05 Radial: circular orbital dial
                                        Item {
                                            visible: vCard.modelData.id === "radial"
                                            anchors.centerIn: parent
                                            width: 104
                                            height: 104

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 72; height: 72; radius: 36
                                                color: "transparent"
                                                border.width: 1
                                                border.color: pickerWin.fgTint(0.16)
                                            }

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 34; height: 34; radius: 17
                                                color: pickerWin.tonalBg
                                                border.width: 1
                                                border.color: pickerWin.accentColor
                                            }

                                            Repeater {
                                                model: 6
                                                delegate: Rectangle {
                                                    required property int index
                                                    readonly property real a: (-Math.PI / 2.0) + (index * Math.PI / 3.0)
                                                    width: index === 0 ? 16 : 13
                                                    height: width
                                                    radius: width / 2
                                                    x: Math.round(52 + Math.cos(a) * 36 - width / 2)
                                                    y: Math.round(52 + Math.sin(a) * 36 - height / 2)
                                                    color: index === 0 ? pickerWin.accentColor : (index === 5 ? "#dc2626" : pickerWin.fgTint(0.22))
                                                }
                                            }
                                        }

                                        // 06 Split: 2-column session card
                                        Rectangle {
                                            visible: vCard.modelData.id === "split"
                                            anchors.centerIn: parent
                                            width: 146
                                            height: 86
                                            radius: 9
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            Row {
                                                anchors.fill: parent
                                                anchors.margins: 7
                                                spacing: 7

                                                Rectangle {
                                                    width: 50; height: parent.height; radius: 6
                                                    color: pickerWin.fgTint(0.08)
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: pickerWin.nowHH + ":" + pickerWin.nowMM
                                                        color: pickerWin.fgPrimary
                                                        font.family: "JetBrainsMono Nerd Font"
                                                        font.pixelSize: 11
                                                        font.bold: true
                                                    }
                                                }

                                                Column {
                                                    width: 74; height: parent.height
                                                    spacing: 4
                                                    Repeater {
                                                        model: 5
                                                        delegate: Rectangle {
                                                            required property int index
                                                            width: 74; height: 11; radius: 3
                                                            color: index === 0 ? pickerWin.accentColor : (index === 4 ? "#48dc2626" : pickerWin.fgTint(0.14))
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // 07 Strip: full-width letterbox command ribbon
                                        Rectangle {
                                            visible: vCard.modelData.id === "strip"
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 40
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 8
                                                Repeater {
                                                    model: 6
                                                    delegate: Column {
                                                        required property int index
                                                        spacing: 4
                                                        Rectangle {
                                                            anchors.horizontalCenter: parent.horizontalCenter
                                                            width: 16; height: 16; radius: 4
                                                            color: index === 0 ? pickerWin.accentColor : (index === 5 ? "#dc2626" : pickerWin.fgTint(0.18))
                                                        }
                                                        Rectangle {
                                                            width: 20; height: 2; radius: 1
                                                            color: index === 0 ? pickerWin.accentColor : "transparent"
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // 08 Palette: centered vertical command sheet with keycaps
                                        Rectangle {
                                            visible: vCard.modelData.id === "palette"
                                            anchors.centerIn: parent
                                            width: 118
                                            height: 112
                                            radius: 9
                                            color: pickerWin.tonalBg
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.16)

                                            Column {
                                                anchors.fill: parent
                                                anchors.margins: 7
                                                spacing: 4

                                                // Slim sheet header
                                                Row {
                                                    width: parent.width
                                                    spacing: 4
                                                    Rectangle { width: 32; height: 5; radius: 2; color: pickerWin.fgTint(0.32) }
                                                    Item { width: 46; height: 1 }
                                                    Rectangle { width: 18; height: 5; radius: 2; color: pickerWin.fgTint(0.18) }
                                                }

                                                Rectangle { width: parent.width; height: 1; color: pickerWin.fgTint(0.12) }

                                                Repeater {
                                                    model: 6
                                                    delegate: Rectangle {
                                                        required property int index
                                                        width: parent.width
                                                        height: 11
                                                        radius: 3
                                                        color: index === 0 ? pickerWin.aTint(0.28) : (index === 5 ? "#30dc2626" : "transparent")
                                                        border.width: index === 0 ? 1 : 0
                                                        border.color: pickerWin.aTint(0.55)

                                                        Row {
                                                            anchors.fill: parent
                                                            anchors.leftMargin: 4
                                                            anchors.rightMargin: 4
                                                            spacing: 5

                                                            Rectangle {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: 6; height: 6; radius: 2
                                                                color: index === 0 ? pickerWin.accentColor : (index === 5 ? "#ef4444" : pickerWin.fgTint(0.26))
                                                            }
                                                            Rectangle {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: index === 0 ? 52 : 44; height: 3; radius: 1
                                                                color: index === 0 ? pickerWin.fgPrimary : pickerWin.fgTint(0.28)
                                                            }
                                                            Item { width: index === 0 ? 22 : 30; height: 1 }
                                                            Rectangle {
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: 7; height: 7; radius: 2
                                                                color: pickerWin.fgTint(0.16)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Pure card footer: index + title + active dot (+ kanji & swatches on Theme deck)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: vCard.modelData.num
                                        color: vCard.selected ? vCard.cardAccent : pickerWin.fgDim
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }

                                    Text {
                                        text: vCard.modelData.name
                                        color: vCard.selected ? pickerWin.fgPrimary : pickerWin.fgMuted
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        visible: pickerWin.activeTab === 0 && !!(vCard.modelData.jp)
                                        text: vCard.modelData.jp || ""
                                        color: pickerWin.fgDim
                                        font.family: "Noto Sans CJK JP"
                                        font.pixelSize: 12
                                    }

                                    Rectangle {
                                        visible: vCard.isCurrent
                                        Layout.preferredWidth: 6
                                        Layout.preferredHeight: 6
                                        radius: 3
                                        color: vCard.cardAccent
                                    }

                                    Item { Layout.fillWidth: true }

                                    Row {
                                        visible: pickerWin.activeTab === 0
                                        spacing: 4
                                        Repeater {
                                            model: (pickerWin.activeTab === 0 && vCard.modelData.swatches) ? vCard.modelData.swatches : []
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 10
                                                height: 10
                                                radius: 5
                                                color: modelData
                                                border.width: 1
                                                border.color: "#30FFFFFF"
                                            }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: pickerWin.pickerIndex = vCard.index
                                onClicked: pickerWin.commitIndex(vCard.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
