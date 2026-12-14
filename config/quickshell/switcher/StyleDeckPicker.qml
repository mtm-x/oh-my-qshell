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

    property int activeTab: 0 // 0=Theme, 1=Bar, 2=Launcher, 3=Lock
    property int pickerIndex: 0

    signal closeRequested()
    signal selectTheme(string themeId)
    signal selectBar(string styleId)
    signal selectLauncher(string styleId)
    signal selectLock(string styleId)

    readonly property bool isSumi: activeThemeId === "sumi-ink"
    readonly property int deckRadius: isSumi ? 8 : 20
    readonly property int cardRadius: isSumi ? 6 : 13
    readonly property int innerRadius: isSumi ? 4 : 8

    property string nowHH: "19"
    property string nowMM: "24"
    property string nowShortDate: "Mon 14"
    property string nowDayUpper: "M O N D A Y"

    function refreshClockSample() {
        var d = new Date();
        var hh = d.getHours();
        var mm = d.getMinutes();
        var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        var fullDays = ["S U N D A Y", "M O N D A Y", "T U E S D A Y", "W E D N E S D A Y", "T H U R S D A Y", "F R I D A Y", "S A T U R D A Y"];
        nowHH = (hh < 10 ? "0" : "") + hh;
        nowMM = (mm < 10 ? "0" : "") + mm;
        nowShortDate = days[d.getDay()] + " " + (d.getDate() < 10 ? "0" : "") + d.getDate();
        nowDayUpper = fullDays[d.getDay()];
    }

    function aTint(alpha) { return Qt.rgba(accentColor.r, accentColor.g, accentColor.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, alpha); }

    readonly property var deckTabs: [
        { id: "theme",    label: "Theme" },
        { id: "bar",      label: "Bar" },
        { id: "launcher", label: "Launcher" },
        { id: "lock",     label: "Lock" }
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
        { id: "yozakura",   num: "07", name: "Orb" },
        { id: "saffron",    num: "08", name: "Crown" }
    ]

    readonly property var lockCatalog: [
        { id: "poster",   num: "01", name: "Poster" },
        { id: "curtain",  num: "02", name: "Curtain" },
        { id: "folio",    num: "03", name: "Folio" },
        { id: "kanji",    num: "04", name: "Kanji" },
        { id: "brutal",   num: "05", name: "Brutal" },
        { id: "cinema",   num: "06", name: "Cinema" },
        { id: "vinyl",    num: "07", name: "Vinyl" },
        { id: "terminal", num: "08", name: "Terminal" }
    ]

    readonly property var activeCatalog: {
        if (activeTab === 1) return barCatalog;
        if (activeTab === 2) return launcherCatalog;
        if (activeTab === 3) return lockCatalog;
        return themeCatalog;
    }

    readonly property string activeStyleValue: {
        if (activeTab === 1) return barStyle;
        if (activeTab === 2) return launcherStyle;
        if (activeTab === 3) return lockStyle;
        return activeThemeId;
    }

    readonly property string effectiveCurrentId: {
        if (activeTab === 0) return activeThemeId;
        if (activeTab === 1) return (barStyle === "auto" || barStyle === "") ? activeThemeId : barStyle;
        if (activeTab === 2) return (launcherStyle === "auto" || launcherStyle === "") ? activeThemeId : launcherStyle;
        return lockStyle;
    }

    readonly property bool isTabAuto: activeTab > 0 && (activeStyleValue === "auto" || activeStyleValue === "")

    function syncIndexForTab(tabIdx) {
        var cat = (tabIdx === 1) ? barCatalog : (tabIdx === 2) ? launcherCatalog : (tabIdx === 3) ? lockCatalog : themeCatalog;
        var cur = (tabIdx === 0) ? activeThemeId
                : (tabIdx === 1) ? ((barStyle === "auto" || barStyle === "") ? activeThemeId : barStyle)
                : (tabIdx === 2) ? ((launcherStyle === "auto" || launcherStyle === "") ? activeThemeId : launcherStyle)
                : lockStyle;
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
        var clamped = ((tabIdx % 4) + 4) % 4;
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
            if (noMod && ev.key === Qt.Key_T) {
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
            } else if (noMod && ev.key === Qt.Key_R && pickerWin.activeTab > 0) {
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
            } else if (ev.key === Qt.Key_0 && pickerWin.activeTab > 0) {
                pickerWin.commitAuto();
                ev.accepted = true;
            } else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_8) {
                pickerWin.commitIndex(ev.key - Qt.Key_1);
                ev.accepted = true;
            }
        }

        // Dimmed click-outside scrim
        Rectangle {
            anchors.fill: parent
            color: "#78040406"

            MouseArea {
                anchors.fill: parent
                onClicked: pickerWin.closeRequested()
            }
        }

        // Centered Dark-Native OLED Visual Deck (pure 4x2 cards + quiet typographic deck switcher)
        Rectangle {
            id: pickerDeck
            anchors.centerIn: parent
            width: Math.min(pickerWin.width - 80, 1140)
            height: 502
            radius: pickerWin.deckRadius
            color: pickerWin.bgTint(0.95)
            border.width: 1
            border.color: "#1AFFFFFF"
            scale: 0.94

            Behavior on scale {
                NumberAnimation { duration: 180; easing.type: Easing.OutExpo }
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
                anchors.margins: 14
                spacing: 10

                // Minimal typographic deck strip (zero boxed toolbar chrome)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26

                    Item {
                        id: tabStrip
                        anchors.centerIn: parent
                        width: 320
                        height: 26

                        Row {
                            anchors.fill: parent
                            Repeater {
                                model: pickerWin.deckTabs

                                delegate: Item {
                                    id: tabItem
                                    required property var modelData
                                    required property int index

                                    width: tabStrip.width / 4
                                    height: tabStrip.height
                                    readonly property bool isAct: index === pickerWin.activeTab

                                    Text {
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: -2
                                        text: tabItem.modelData.label
                                        color: tabItem.isAct ? pickerWin.fgPrimary : (tMa.containsMouse ? pickerWin.fgMuted : pickerWin.fgDim)
                                        font.family: "Inter"
                                        font.pixelSize: 12
                                        font.weight: tabItem.isAct ? Font.DemiBold : Font.Normal
                                        Behavior on color { ColorAnimation { duration: 130 } }
                                    }

                                    MouseArea {
                                        id: tMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pickerWin.switchTab(tabItem.index)
                                    }
                                }
                            }
                        }

                        // Thin 2px sliding accent underline
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: 36
                            height: 2
                            radius: 1
                            color: pickerWin.accentColor
                            x: pickerWin.activeTab * (tabStrip.width / 4) + ((tabStrip.width / 4) - width) / 2

                            Behavior on x {
                                NumberAnimation { duration: 220; easing.type: Easing.OutExpo }
                            }
                        }
                    }

                    // Quiet reset link — ONLY shown when the current deck has a manual override
                    Text {
                        visible: pickerWin.activeTab > 0 && !pickerWin.isTabAuto
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Auto"
                        color: autoMa.containsMouse ? pickerWin.accentColor : pickerWin.fgDim
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.weight: Font.Medium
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
                                return modelData.id === pickerWin.effectiveCurrentId;
                            }
                            readonly property color cardAccent: (pickerWin.activeTab === 0 && modelData.accent) ? modelData.accent : pickerWin.accentColor

                            radius: pickerWin.cardRadius
                            color: selected ? pickerWin.tonalBg : pickerWin.bgTint(0.86)
                            border.width: selected ? 1.5 : 1
                            border.color: selected ? vCard.cardAccent : "#16FFFFFF"
                            scale: selected ? 1.015 : 0.985

                            Behavior on scale {
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 140 }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 11

                                // Miniature schematic preview frame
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
                                            sourceSize: Qt.size(480, 300)
                                            asynchronous: true
                                            cache: false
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
                                    // DECK 1: STATUS BAR SILHOUETTES
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 1

                                        readonly property string bid: vCard.modelData.id

                                        // 01 Flat Rail — flush top bar with bottom hairline
                                        Rectangle {
                                            visible: parent.bid === "sumi-ink"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            height: 22
                                            color: pickerWin.tonalBg
                                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: pickerWin.fgTint(0.14) }
                                            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 1; color: pickerWin.accentColor }
                                            Rectangle { anchors.centerIn: parent; width: 32; height: 4; radius: 1; color: pickerWin.fgPrimary }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 4; radius: 1; color: pickerWin.fgTint(0.32) }
                                        }

                                        // 02 Floating — inset unified floating glass bar
                                        Rectangle {
                                            visible: parent.bid === "monolith"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 10; anchors.leftMargin: 12; anchors.rightMargin: 12
                                            height: 22; radius: 8
                                            color: pickerWin.tonalBg
                                            border.width: 1; border.color: pickerWin.fgTint(0.16)
                                            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor }
                                            Rectangle { anchors.centerIn: parent; width: 30; height: 4; radius: 2; color: pickerWin.fgPrimary }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 14; height: 7; radius: 3; color: pickerWin.aTint(0.55) }
                                        }

                                        // 03 Velvet — 3 floating rounded pill islands
                                        RowLayout {
                                            visible: parent.bid === "kintsugi"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 10; anchors.leftMargin: 12; anchors.rightMargin: 12
                                            height: 20; spacing: 8
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 10; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.35); Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: pickerWin.accentColor } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 64; Layout.fillHeight: true; radius: 10; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45); Rectangle { anchors.centerIn: parent; width: 26; height: 4; radius: 2; color: pickerWin.fgPrimary } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 10; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.35); Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 6; radius: 3; color: pickerWin.accentColor } }
                                        }

                                        // 04 Nordic — frost ledger bar with recessed center pill
                                        Rectangle {
                                            visible: parent.bid === "nordic"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 22; radius: 5
                                            color: pickerWin.tonalBg
                                            border.width: 1; border.color: pickerWin.aTint(0.28)
                                            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 6; radius: 2; color: pickerWin.accentColor }
                                            Rectangle { anchors.centerIn: parent; width: 46; height: 12; radius: 3; color: pickerWin.aTint(0.18); Rectangle { anchors.centerIn: parent; width: 22; height: 4; radius: 1; color: pickerWin.fgPrimary } }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor }
                                        }

                                        // 05 Bento — 3 floating obsidian bento pods
                                        RowLayout {
                                            visible: parent.bid === "matcha"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 10; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 22; spacing: 8
                                            Rectangle { Layout.preferredWidth: 58; Layout.fillHeight: true; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.14); Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 3; color: pickerWin.accentColor } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 68; Layout.fillHeight: true; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45); Rectangle { anchors.centerIn: parent; width: 30; height: 4; radius: 2; color: pickerWin.fgPrimary } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 58; Layout.fillHeight: true; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.14); Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 9; radius: 3; color: pickerWin.accentColor } }
                                        }

                                        // 06 Side Rail — left vertical studio rail
                                        Rectangle {
                                            visible: parent.bid === "terracotta"
                                            anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                                            anchors.margins: 10
                                            width: 20; radius: 6
                                            color: pickerWin.tonalBg
                                            border.width: 1; border.color: pickerWin.aTint(0.40)
                                            Rectangle { anchors.top: parent.top; anchors.topMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; width: 8; height: 8; radius: 3; color: pickerWin.accentColor }
                                            Rectangle { anchors.centerIn: parent; width: 4; height: 22; radius: 2; color: pickerWin.fgPrimary }
                                            Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor }
                                        }

                                        // 07 Capsule — soft accent-tinted full pills
                                        RowLayout {
                                            visible: parent.bid === "yozakura"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 10; anchors.leftMargin: 12; anchors.rightMargin: 12
                                            height: 20; spacing: 8
                                            Rectangle { Layout.preferredWidth: 54; Layout.fillHeight: true; radius: 10; color: pickerWin.aTint(0.16); border.width: 1; border.color: pickerWin.aTint(0.42); Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: pickerWin.accentColor } }
                                            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 10; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.42); Rectangle { anchors.centerIn: parent; width: 28; height: 4; radius: 2; color: pickerWin.fgPrimary } }
                                            Rectangle { Layout.preferredWidth: 54; Layout.fillHeight: true; radius: 10; color: pickerWin.aTint(0.16); border.width: 1; border.color: pickerWin.aTint(0.42); Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 7; radius: 4; color: pickerWin.accentColor } }
                                        }

                                        // 08 Crown — flush top-edge center notch + side wings
                                        Item {
                                            visible: parent.bid === "saffron"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.leftMargin: 12; anchors.rightMargin: 12
                                            height: 24
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 52; height: 18; bottomLeftRadius: 7; bottomRightRadius: 7; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.16); Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 6; radius: 2; color: pickerWin.accentColor } }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; width: 70; height: 22; bottomLeftRadius: 8; bottomRightRadius: 8; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.50)
                                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 8; anchors.rightMargin: 8; height: 2; color: pickerWin.accentColor }
                                                Rectangle { anchors.centerIn: parent; width: 28; height: 4; radius: 2; color: pickerWin.fgPrimary }
                                            }
                                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 52; height: 18; bottomLeftRadius: 7; bottomRightRadius: 7; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.16); Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 6; radius: 2; color: pickerWin.accentColor } }
                                        }
                                    }

                                    // =================================================
                                    // DECK 2: LAUNCHER ARCHITECTURAL SILHOUETTES
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 2

                                        readonly property string lid: vCard.modelData.id

                                        // 01 Editorial — sharp left-poster split
                                        Rectangle {
                                            visible: parent.lid === "sumi-ink"
                                            anchors.centerIn: parent; width: 146; height: 82; radius: 3
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18)
                                            clip: true
                                            RowLayout {
                                                anchors.fill: parent; spacing: 0
                                                Rectangle { Layout.preferredWidth: 46; Layout.fillHeight: true; color: pickerWin.aTint(0.20); Rectangle { anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 7; width: 16; height: 3; color: pickerWin.accentColor } }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 8; spacing: 6
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 2; color: "#060608"; border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 2; color: pickerWin.aTint(0.26) }
                                                    Item { Layout.fillHeight: true }
                                                }
                                            }
                                        }

                                        // 02 Spotlight — detached top pill + smoked sheet
                                        ColumnLayout {
                                            visible: parent.lid === "monolith"
                                            anchors.centerIn: parent; width: 136; spacing: 7
                                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 9; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 56; radius: 10; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.14)
                                                Rectangle { x: 8; y: 8; width: parent.width - 16; height: 14; radius: 6; color: pickerWin.accentColor }
                                            }
                                        }

                                        // 03 Gallery — left command column + right rounded art card
                                        Rectangle {
                                            visible: parent.lid === "kintsugi"
                                            anchors.centerIn: parent; width: 146; height: 82; radius: 11
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.32)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 8
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 6; color: "#060608"; border.width: 1; border.color: pickerWin.aTint(0.48) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 5; color: pickerWin.accentColor }
                                                    Item { Layout.fillHeight: true }
                                                }
                                                Rectangle { Layout.preferredWidth: 44; Layout.fillHeight: true; radius: 7; color: pickerWin.aTint(0.22); border.width: 1; border.color: pickerWin.aTint(0.40) }
                                            }
                                        }

                                        // 04 Minimal — narrow centered frosted spotlight
                                        Rectangle {
                                            visible: parent.lid === "nordic"
                                            anchors.centerIn: parent; width: 118; height: 82; radius: 9
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.30)
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 15; radius: 5; color: "#060608"; border.width: 1; border.color: pickerWin.accentColor }
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 4; color: pickerWin.accentColor }
                                                Item { Layout.fillHeight: true }
                                            }
                                        }

                                        // 05 Zen Bento — left list + right elevated icon card
                                        Rectangle {
                                            visible: parent.lid === "matcha"
                                            anchors.centerIn: parent; width: 146; height: 82; radius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.32)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 8
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 5; color: "#060608"; border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 4; color: pickerWin.aTint(0.24) }
                                                    Item { Layout.fillHeight: true }
                                                }
                                                Rectangle {
                                                    Layout.preferredWidth: 48; Layout.fillHeight: true; radius: 7; color: "#060608"; border.width: 1; border.color: pickerWin.aTint(0.28)
                                                    Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 5; color: pickerWin.accentColor }
                                                }
                                            }
                                        }

                                        // 06 Folio — left-rail drawer + 2x2 tile grid
                                        Rectangle {
                                            visible: parent.lid === "terracotta"
                                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 10
                                            width: 104; radius: 8
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.40)
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 7; spacing: 6
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 13; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.accentColor }
                                                GridLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 2; columnSpacing: 5; rowSpacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.aTint(0.32); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.10) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.10) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.10) }
                                                }
                                            }
                                        }

                                        // 07 Orb — centered circular emblem + search pill
                                        Rectangle {
                                            visible: parent.lid === "yozakura"
                                            anchors.centerIn: parent; width: 134; height: 82; radius: 13
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.38)
                                            Column {
                                                anchors.centerIn: parent; width: 108; spacing: 7
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 26; height: 26; radius: 13; color: pickerWin.aTint(0.28); border.width: 1; border.color: pickerWin.accentColor }
                                                Rectangle { width: parent.width; height: 13; radius: 7; color: "#060608"; border.width: 1; border.color: pickerWin.aTint(0.50) }
                                                Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                                                    Rectangle { width: 28; height: 12; radius: 6; color: pickerWin.accentColor }
                                                    Rectangle { width: 28; height: 12; radius: 6; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.12) }
                                                    Rectangle { width: 28; height: 12; radius: 6; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.12) }
                                                }
                                            }
                                        }

                                        // 08 Crown — top-docked command crown + 2-col grid
                                        Rectangle {
                                            visible: parent.lid === "saffron"
                                            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                                            width: 148; height: 80; bottomLeftRadius: 10; bottomRightRadius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.42)
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 16; anchors.rightMargin: 16; height: 2; color: pickerWin.accentColor }
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 14; radius: 5; color: "#060608"; border.width: 1; border.color: pickerWin.accentColor }
                                                GridLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 2; columnSpacing: 5; rowSpacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.aTint(0.32); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.10) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.10) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.fgTint(0.10) }
                                                }
                                            }
                                        }
                                    }

                                    // =================================================
                                    // DECK 3: HYPRLOCK TYPOGRAPHIC PREVIEWS
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 3

                                        readonly property string kid: vCard.modelData.id

                                        // 01 Poster — Live wallpaper + Anurati wide day + bottom obsidian band
                                        Item {
                                            visible: parent.kid === "poster"
                                            anchors.fill: parent

                                            Image {
                                                anchors.fill: parent
                                                visible: pickerWin.currentWallSrc !== ""
                                                source: pickerWin.currentWallSrc
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(400, 260)
                                                asynchronous: true
                                                cache: false
                                                opacity: 0.72
                                            }
                                            Column {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.top: parent.top; anchors.topMargin: 24; spacing: 5
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowDayUpper; color: pickerWin.fgPrimary; font.family: "Anurati"; font.pixelSize: 12 }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 32; height: 2; radius: 1; color: pickerWin.accentColor }
                                            }
                                            Rectangle {
                                                anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                                height: 30; color: pickerWin.bgTint(0.84)
                                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: pickerWin.fgTint(0.10) }
                                                Row {
                                                    anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                                    Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "IBM Plex Sans Light"; font.pixelSize: 14 }
                                                    Text { text: ":"; color: pickerWin.accentColor; font.family: "IBM Plex Sans Light"; font.pixelSize: 14 }
                                                    Text { text: pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "IBM Plex Sans Light"; font.pixelSize: 14 }
                                                }
                                                Rectangle {
                                                    anchors.centerIn: parent; width: 64; height: 12; radius: 6
                                                    color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.65)
                                                }
                                            }
                                        }

                                        // 02 Curtain — 50/50 split: live wallpaper left + obsidian studio curtain right
                                        Item {
                                            visible: parent.kid === "curtain"
                                            anchors.fill: parent

                                            Image {
                                                anchors.fill: parent
                                                visible: pickerWin.currentWallSrc !== ""
                                                source: pickerWin.currentWallSrc
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(400, 260)
                                                asynchronous: true
                                                cache: false
                                                opacity: 0.88
                                            }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right
                                                width: Math.round(parent.width * 0.48)
                                                color: pickerWin.bgTint(0.96)
                                                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left; width: 1; color: pickerWin.aTint(0.38) }
                                                Text {
                                                    anchors.right: parent.right; anchors.rightMargin: 6; anchors.top: parent.top; anchors.topMargin: 4
                                                    text: pickerWin.themeMark; color: pickerWin.aTint(0.14)
                                                    font.family: "Noto Sans CJK JP"; font.pixelSize: 44
                                                }
                                                Column {
                                                    anchors.centerIn: parent; spacing: 2
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "Fira Sans ExtraBold"; font.pixelSize: 22 }
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowMM; color: pickerWin.accentColor; font.family: "Fira Sans ExtraBold"; font.pixelSize: 22 }
                                                    Item { width: 1; height: 4 }
                                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 11; radius: 4; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.60) }
                                                }
                                            }
                                        }

                                        // 03 Folio — Centered obsidian gallery card + framed live wallpaper art left + serif right
                                        Rectangle {
                                            visible: parent.kid === "folio"
                                            anchors.centerIn: parent; width: 158; height: 86; radius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.36)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 8
                                                ClippingRectangle {
                                                    Layout.preferredWidth: 62; Layout.fillHeight: true
                                                    radius: 6; color: pickerWin.bgTint(0.95)
                                                    border.width: 1; border.color: pickerWin.aTint(0.45)
                                                    Image {
                                                        anchors.fill: parent
                                                        visible: pickerWin.currentWallSrc !== ""
                                                        source: pickerWin.currentWallSrc
                                                        fillMode: Image.PreserveAspectCrop
                                                        sourceSize: Qt.size(200, 200)
                                                        asynchronous: true
                                                        cache: false
                                                    }
                                                }
                                                Column {
                                                    Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; spacing: 5
                                                    Row {
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "Georgia"; font.pixelSize: 19 }
                                                        Text { text: ":"; color: pickerWin.accentColor; font.family: "Georgia"; font.pixelSize: 19 }
                                                        Text { text: pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "Georgia"; font.pixelSize: 19 }
                                                    }
                                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 11; radius: 4; color: "#060608"; border.width: 1; border.color: pickerWin.aTint(0.55) }
                                                }
                                            }
                                        }

                                        // 04 Kanji — Monumental kanji watermark + vertical left spine
                                        Item {
                                            visible: parent.kid === "kanji"
                                            anchors.fill: parent
                                            Text {
                                                anchors.centerIn: parent
                                                text: pickerWin.themeMark
                                                color: pickerWin.aTint(0.20)
                                                font.family: "Noto Sans CJK JP"
                                                font.pixelSize: 78
                                            }
                                            Rectangle {
                                                anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                                width: 2; height: 64; radius: 1; color: pickerWin.accentColor
                                            }
                                            Column {
                                                anchors.centerIn: parent; spacing: 6
                                                Row {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 23; font.bold: true }
                                                    Text { text: ":"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 23; font.bold: true }
                                                    Text { text: pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 23; font.bold: true }
                                                }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 68; height: 12; radius: 4; color: pickerWin.bgTint(0.92); border.width: 1; border.color: pickerWin.aTint(0.65) }
                                            }
                                        }

                                        // 05 Brutal — Alfa Slab One Swiss poster left + sharp diagonal bottom-right input
                                        Item {
                                            visible: parent.kid === "brutal"
                                            anchors.fill: parent; anchors.margins: 11
                                            Column {
                                                anchors.top: parent.top; anchors.left: parent.left; spacing: -4
                                                Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "Alfa Slab One"; font.pixelSize: 28 }
                                                Text { text: pickerWin.nowMM; color: pickerWin.accentColor; font.family: "Alfa Slab One"; font.pixelSize: 28 }
                                                Item { width: 1; height: 6 }
                                                Rectangle { width: 42; height: 3; color: pickerWin.accentColor }
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom; anchors.right: parent.right
                                                width: 76; height: 14; radius: 2
                                                color: pickerWin.tonalBg; border.width: 1.5; border.color: pickerWin.accentColor
                                            }
                                        }

                                        // 06 Cinema — Unobstructed widescreen wallpaper + top/bottom obsidian letterbox
                                        Item {
                                            visible: parent.kid === "cinema"
                                            anchors.fill: parent
                                            Image {
                                                anchors.fill: parent
                                                visible: pickerWin.currentWallSrc !== ""
                                                source: pickerWin.currentWallSrc
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(400, 260)
                                                asynchronous: true
                                                cache: false
                                                opacity: 0.90
                                            }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                                height: 20; color: pickerWin.bgTint(0.98)
                                                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: pickerWin.fgTint(0.10) }
                                                Text { anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; text: pickerWin.themeMark; color: pickerWin.accentColor; font.family: "Noto Sans CJK JP"; font.pixelSize: 9 }
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                                                height: 24; color: pickerWin.bgTint(0.98)
                                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: pickerWin.fgTint(0.10) }
                                                Row {
                                                    anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter
                                                    Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                                    Text { text: ":"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                                    Text { text: pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 10; font.bold: true }
                                                }
                                                Rectangle { anchors.centerIn: parent; width: 58; height: 10; radius: 5; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.60) }
                                            }
                                        }

                                        // 07 Vinyl — Circular live wallpaper orb + light editorial clock & glass pill
                                        Column {
                                            visible: parent.kid === "vinyl"
                                            anchors.centerIn: parent; spacing: 5
                                            ClippingRectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 40; height: 40; radius: 20
                                                color: pickerWin.tonalBg
                                                border.width: 1.5; border.color: pickerWin.accentColor
                                                Image {
                                                    anchors.fill: parent
                                                    visible: pickerWin.currentWallSrc !== ""
                                                    source: pickerWin.currentWallSrc
                                                    fillMode: Image.PreserveAspectCrop
                                                    sourceSize: Qt.size(160, 160)
                                                    asynchronous: true
                                                    cache: false
                                                }
                                            }
                                            Row {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "IBM Plex Sans Light"; font.pixelSize: 18 }
                                                Text { text: ":"; color: pickerWin.accentColor; font.family: "IBM Plex Sans Light"; font.pixelSize: 18 }
                                                Text { text: pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "IBM Plex Sans Light"; font.pixelSize: 18 }
                                            }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 66; height: 11; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.55) }
                                        }

                                        // 08 Terminal — Sharp OLED auth console with top accent bar
                                        Rectangle {
                                            visible: parent.kid === "terminal"
                                            anchors.centerIn: parent; width: 132; height: 78; radius: 4
                                            color: pickerWin.bgTint(0.98); border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 2; color: pickerWin.accentColor }
                                            Column {
                                                anchors.centerIn: parent; anchors.verticalCenterOffset: 2; spacing: 5
                                                Row {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18; font.bold: true }
                                                    Text { text: ":"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18; font.bold: true }
                                                    Text { text: pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18; font.bold: true }
                                                }
                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter; width: 102; height: 15; radius: 3
                                                    color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.60)
                                                    Text { x: 6; anchors.verticalCenter: parent.verticalCenter; text: "> _"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 9 }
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
                                        font.family: "Inter"
                                        font.pixelSize: 13
                                        font.bold: true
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
