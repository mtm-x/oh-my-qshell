import Quickshell
import Quickshell.Wayland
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

    property var themeCatalog: []
    property var themeWallpapers: ({})
    property int themeWallRev: 0

    property int activeTab: 0 // 0=Theme, 1=Bar, 2=Launcher, 3=Lock
    property int pickerIndex: 0

    signal closeRequested()
    signal selectTheme(string themeId)
    signal selectBar(string styleId)
    signal selectLauncher(string styleId)
    signal selectLock(string styleId)

    readonly property bool isSumi: activeThemeId === "sumi-ink"
    readonly property int deckRadius: isSumi ? 8 : 20
    readonly property int cardRadius: isSumi ? 6 : 14
    readonly property int trayRadius: isSumi ? 5 : 12
    readonly property int innerRadius: isSumi ? 4 : 9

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
        { id: "sumi-ink",   num: "01", name: "Flat Rail",  tag: "Top" },
        { id: "monolith",   num: "02", name: "Floating",   tag: "Top" },
        { id: "kintsugi",   num: "03", name: "Velvet",     tag: "Islands" },
        { id: "nordic",     num: "04", name: "Nordic",     tag: "Ledger" },
        { id: "matcha",     num: "05", name: "Bento",      tag: "3-Pod" },
        { id: "terracotta", num: "06", name: "Side Rail",  tag: "Left" },
        { id: "yozakura",   num: "07", name: "Capsule",    tag: "Pills" },
        { id: "saffron",    num: "08", name: "Crown",      tag: "Notch" }
    ]

    readonly property var launcherCatalog: [
        { id: "sumi-ink",   num: "01", name: "Editorial",  tag: "Split" },
        { id: "monolith",   num: "02", name: "Spotlight",  tag: "Float" },
        { id: "kintsugi",   num: "03", name: "Gallery",    tag: "Right Art" },
        { id: "nordic",     num: "04", name: "Minimal",    tag: "Clean" },
        { id: "matcha",     num: "05", name: "Zen Bento",  tag: "Detail" },
        { id: "terracotta", num: "06", name: "Folio",      tag: "Left Rail" },
        { id: "yozakura",   num: "07", name: "Orb",        tag: "Center" },
        { id: "saffron",    num: "08", name: "Crown",      tag: "2-Col" }
    ]

    readonly property var lockCatalog: [
        { id: "center",  num: "01", name: "Center",   tag: "Classic" },
        { id: "stacked", num: "02", name: "Stacked",  tag: "Monumental" },
        { id: "studio",  num: "03", name: "Studio",   tag: "Left Rail" },
        { id: "split",   num: "04", name: "Split",    tag: "Diagonal" },
        { id: "corner",  num: "05", name: "Corner",   tag: "Open Canvas" },
        { id: "card",    num: "06", name: "Card",     tag: "Monolith" },
        { id: "serif",   num: "07", name: "Serif",    tag: "Editorial" },
        { id: "whisper", num: "08", name: "Whisper",  tag: "Frameless" }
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
        for (var i = 0; i < cat.length; i++) {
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
        if (pickerWin.activeTab === 0) {
            pickerWin.selectTheme(chosenId);
        } else if (pickerWin.activeTab === 1) {
            pickerWin.selectBar(chosenId);
        } else if (pickerWin.activeTab === 2) {
            pickerWin.selectLauncher(chosenId);
        } else if (pickerWin.activeTab === 3) {
            pickerWin.selectLock(chosenId);
        }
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
            var len = pickerWin.activeCatalog.length;
            if (ev.key === Qt.Key_H) {
                if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - 1 + len) % len;
                ev.accepted = true;
            } else if (ev.key === Qt.Key_L) {
                if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + 1) % len;
                ev.accepted = true;
            } else if (ev.key === Qt.Key_K) {
                if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - 4 + len) % len;
                ev.accepted = true;
            } else if (ev.key === Qt.Key_J) {
                if (len > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + 4) % len;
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

        // Centered Dark-Native OLED Visual Deck (Segmented 4-Deck Pill + 4x2 Card Grid)
        Rectangle {
            id: pickerDeck
            anchors.centerIn: parent
            width: Math.min(pickerWin.width - 80, 1140)
            height: 516
            radius: pickerWin.deckRadius
            color: pickerWin.bgTint(0.95)
            border.width: 1
            border.color: "#1AFFFFFF"
            scale: 0.94
            clip: true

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
                spacing: 12

                // Top Deck Bar: Segmented 4-Tab Pill (Theme · Bar · Launcher · Lock) + Follow-Theme pill
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36

                    // Centered segmented tab tray with sliding accent pill
                    Rectangle {
                        id: segTray
                        anchors.centerIn: parent
                        width: 384
                        height: 36
                        radius: pickerWin.trayRadius
                        color: pickerWin.tonalBg
                        border.width: 1
                        border.color: "#14FFFFFF"

                        // Spring-sliding active indicator pill
                        Rectangle {
                            id: segPill
                            y: 3
                            height: parent.height - 6
                            width: (parent.width - 6) / 4
                            x: 3 + pickerWin.activeTab * width
                            radius: pickerWin.innerRadius
                            color: pickerWin.accentColor

                            Behavior on x {
                                NumberAnimation { duration: 240; easing.type: Easing.OutExpo }
                            }
                        }

                        Row {
                            anchors.fill: parent
                            anchors.margins: 3

                            Repeater {
                                model: pickerWin.deckTabs

                                delegate: Item {
                                    id: tabBtn
                                    required property var modelData
                                    required property int index

                                    width: (segTray.width - 6) / 4
                                    height: segTray.height - 6

                                    readonly property bool isAct: index === pickerWin.activeTab
                                    readonly property bool hasOverride: (index === 1 && pickerWin.barStyle !== "auto" && pickerWin.barStyle !== "")
                                                                     || (index === 2 && pickerWin.launcherStyle !== "auto" && pickerWin.launcherStyle !== "")
                                                                     || (index === 3 && pickerWin.lockStyle !== "auto" && pickerWin.lockStyle !== "")

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            text: tabBtn.modelData.label
                                            color: tabBtn.isAct ? pickerWin.fgOnAccent : (tabMa.containsMouse ? pickerWin.fgPrimary : pickerWin.fgMuted)
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.bold: true
                                            anchors.verticalCenter: parent.verticalCenter
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                        }

                                        Rectangle {
                                            visible: tabBtn.hasOverride
                                            width: 5
                                            height: 5
                                            radius: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: tabBtn.isAct ? pickerWin.fgOnAccent : pickerWin.accentColor
                                        }
                                    }

                                    MouseArea {
                                        id: tabMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: pickerWin.switchTab(tabBtn.index)
                                    }
                                }
                            }
                        }
                    }

                    // Right-aligned Follow-Theme ("Auto") toggle pill for Bar / Launcher / Lock decks
                    Rectangle {
                        id: autoPill
                        visible: pickerWin.activeTab > 0
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 30
                        width: autoRow.implicitWidth + 20
                        radius: pickerWin.innerRadius
                        color: pickerWin.isTabAuto ? pickerWin.aTint(0.18) : (autoMa.containsMouse ? pickerWin.tonalBg : "transparent")
                        border.width: 1
                        border.color: pickerWin.isTabAuto ? pickerWin.aTint(0.55) : "#1CFFFFFF"

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        Row {
                            id: autoRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: pickerWin.isTabAuto ? pickerWin.accentColor : pickerWin.fgDim
                            }

                            Text {
                                text: "Follow Theme"
                                color: pickerWin.isTabAuto ? pickerWin.fgPrimary : pickerWin.fgMuted
                                font.family: "Inter"
                                font.pixelSize: 11
                                font.bold: pickerWin.isTabAuto
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: autoMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pickerWin.commitAuto()
                        }
                    }
                }

                // 4x2 Visual Card Deck Grid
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
                            color: selected ? pickerWin.tonalBg : pickerWin.bgTint(0.84)
                            border.width: selected ? 1.5 : 1
                            border.color: selected ? vCard.cardAccent : (vCard.isCurrent ? Qt.rgba(vCard.cardAccent.r, vCard.cardAccent.g, vCard.cardAccent.b, 0.36) : "#16FFFFFF")
                            scale: selected ? 1.015 : 0.985

                            Behavior on scale {
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 140 }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 11
                                spacing: 10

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
                                    color: pickerWin.activeTab === 0 ? "#060608" : pickerWin.bgTint(0.98)
                                    border.width: 1
                                    border.color: "#16FFFFFF"
                                    clip: true

                                    // =================================================
                                    // DECK 0: THEME PREVIEWS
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

                                        // Mini theme desktop schematic driven cleanly by modelData tokens
                                        readonly property string st: (vCard.modelData && vCard.modelData.style) ? vCard.modelData.style : ""
                                        readonly property color mBar: (vCard.modelData && vCard.modelData.barBg) ? vCard.modelData.barBg : "#0b0b0f"
                                        readonly property color mWin: (vCard.modelData && vCard.modelData.winBg) ? vCard.modelData.winBg : "#14141c"
                                        readonly property color mAcc: (vCard.modelData && vCard.modelData.accent) ? vCard.modelData.accent : "#dc2626"
                                        readonly property color mFg:  (vCard.modelData && vCard.modelData.fg) ? vCard.modelData.fg : "#f4f1ea"
                                        readonly property int mRad:   (vCard.modelData && vCard.modelData.winRadius !== undefined) ? vCard.modelData.winRadius : 6

                                        // Top flat / floating / pods / crown mini-bar (non-terracotta)
                                        Rectangle {
                                            visible: parent.st !== "terracotta"
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.topMargin: parent.st === "flat" || parent.st === "saffron" ? 0 : 6
                                            anchors.leftMargin: parent.st === "flat" ? 0 : 8
                                            anchors.rightMargin: parent.st === "flat" ? 0 : 8
                                            height: parent.st === "saffron" ? 15 : 14
                                            radius: parent.st === "flat" ? 0 : (parent.st === "yozakura" ? 7 : 5)
                                            color: Qt.rgba(parent.mBar.r, parent.mBar.g, parent.mBar.b, 0.92)
                                            border.width: 1
                                            border.color: Qt.rgba(parent.mAcc.r, parent.mAcc.g, parent.mAcc.b, 0.28)

                                            Rectangle {
                                                x: 6; anchors.verticalCenter: parent.verticalCenter
                                                width: 6; height: 6; radius: 2
                                                color: parent.parent.mAcc
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 26; height: 4; radius: 2
                                                color: parent.parent.mFg
                                            }
                                            Rectangle {
                                                anchors.right: parent.right; anchors.rightMargin: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 14; height: 4; radius: 2
                                                color: Qt.rgba(parent.parent.mFg.r, parent.parent.mFg.g, parent.parent.mFg.b, 0.45)
                                            }
                                        }

                                        // Left studio rail mini-bar (terracotta)
                                        Rectangle {
                                            visible: parent.st === "terracotta"
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.margins: 6
                                            width: 14
                                            radius: 5
                                            color: Qt.rgba(parent.mBar.r, parent.mBar.g, parent.mBar.b, 0.94)
                                            border.width: 1
                                            border.color: Qt.rgba(parent.mAcc.r, parent.mAcc.g, parent.mAcc.b, 0.40)

                                            Rectangle {
                                                anchors.top: parent.top; anchors.topMargin: 5
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 6; height: 6; radius: 2
                                                color: parent.parent.mAcc
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 4; height: 18; radius: 2
                                                color: Qt.rgba(parent.parent.mFg.r, parent.parent.mFg.g, parent.parent.mFg.b, 0.55)
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 6; height: 6; radius: 3
                                                color: parent.parent.mAcc
                                            }
                                        }

                                        // Mini tiled windows
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.topMargin: parent.st === "terracotta" ? 8 : 24
                                            anchors.leftMargin: parent.st === "terracotta" ? 26 : 8
                                            anchors.rightMargin: 8
                                            anchors.bottomMargin: 8
                                            spacing: 6

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                Layout.preferredWidth: 120
                                                radius: Math.min(8, parent.parent.mRad)
                                                color: Qt.rgba(parent.parent.mWin.r, parent.parent.mWin.g, parent.parent.mWin.b, 0.78)
                                                border.width: 1
                                                border.color: Qt.rgba(parent.parent.mAcc.r, parent.parent.mAcc.g, parent.parent.mAcc.b, 0.55)

                                                Rectangle { x: 8; y: 10; width: 42; height: 4; radius: 2; color: parent.parent.parent.mAcc }
                                                Rectangle { x: 8; y: 19; width: 64; height: 3; radius: 1; color: Qt.rgba(parent.parent.parent.mFg.r, parent.parent.parent.mFg.g, parent.parent.parent.mFg.b, 0.30) }
                                                Rectangle { x: 8; y: 26; width: 48; height: 3; radius: 1; color: Qt.rgba(parent.parent.parent.mFg.r, parent.parent.parent.mFg.g, parent.parent.parent.mFg.b, 0.18) }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                Layout.preferredWidth: 70
                                                radius: Math.min(8, parent.parent.mRad)
                                                color: Qt.rgba(parent.parent.mWin.r, parent.parent.mWin.g, parent.parent.mWin.b, 0.56)
                                                border.width: 1
                                                border.color: "#22FFFFFF"
                                            }
                                        }
                                    }

                                    // =================================================
                                    // DECK 1: STATUS BAR PREVIEWS (active theme palette)
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 1

                                        readonly property string bid: vCard.modelData.id

                                        // Subtle desktop canvas hint
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.topMargin: parent.bid === "terracotta" ? 8 : 34
                                            anchors.leftMargin: parent.bid === "terracotta" ? 30 : 10
                                            anchors.rightMargin: 10
                                            anchors.bottomMargin: 10
                                            radius: pickerWin.innerRadius
                                            color: pickerWin.fgTint(0.03)
                                            border.width: 1
                                            border.color: pickerWin.fgTint(0.06)
                                        }

                                        // 01 Flat Rail (sumi-ink)
                                        Rectangle {
                                            visible: parent.bid === "sumi-ink"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            height: 22
                                            color: pickerWin.tonalBg
                                            Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: pickerWin.aTint(0.45) }
                                            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 2; color: pickerWin.accentColor }
                                            Rectangle { x: 22; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 6; radius: 2; color: pickerWin.fgTint(0.24) }
                                            Rectangle { anchors.centerIn: parent; width: 34; height: 5; radius: 2; color: pickerWin.fgPrimary }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 6; radius: 2; color: pickerWin.fgTint(0.32) }
                                        }

                                        // 02 Floating (monolith)
                                        Rectangle {
                                            visible: parent.bid === "monolith"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 20; radius: 8
                                            color: pickerWin.tonalBg
                                            border.width: 1; border.color: pickerWin.fgTint(0.20)
                                            Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: pickerWin.accentColor }
                                            Rectangle { anchors.centerIn: parent; width: 30; height: 5; radius: 2; color: pickerWin.fgPrimary }
                                            Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 8; radius: 4; color: pickerWin.aTint(0.38) }
                                        }

                                        // 03 Velvet 3-Island (kintsugi)
                                        RowLayout {
                                            visible: parent.bid === "kintsugi"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 18; spacing: 8
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 9; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.38); Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: pickerWin.accentColor } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 64; Layout.fillHeight: true; radius: 9; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45); Rectangle { anchors.centerIn: parent; width: 28; height: 4; radius: 2; color: pickerWin.fgPrimary } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 54; Layout.fillHeight: true; radius: 9; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.38); Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 6; radius: 3; color: pickerWin.accentColor } }
                                        }

                                        // 04 Nordic Ledger (nordic)
                                        Rectangle {
                                            visible: parent.bid === "nordic"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 6; anchors.leftMargin: 8; anchors.rightMargin: 8
                                            height: 20; radius: 5
                                            color: pickerWin.tonalBg
                                            border.width: 1; border.color: pickerWin.aTint(0.32)
                                            Row { x: 7; anchors.verticalCenter: parent.verticalCenter; spacing: 4; Rectangle { width: 12; height: 6; radius: 2; color: pickerWin.accentColor } Rectangle { width: 16; height: 6; radius: 2; color: pickerWin.fgTint(0.22) } }
                                            Rectangle { anchors.centerIn: parent; width: 42; height: 10; radius: 3; color: pickerWin.aTint(0.18); Rectangle { anchors.centerIn: parent; width: 22; height: 4; radius: 2; color: pickerWin.fgPrimary } }
                                            Row { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; spacing: 4; Rectangle { width: 14; height: 5; radius: 2; color: pickerWin.fgTint(0.30) } Rectangle { width: 8; height: 8; radius: 4; color: pickerWin.accentColor } }
                                        }

                                        // 05 Matcha 3-Pod Bento (matcha)
                                        RowLayout {
                                            visible: parent.bid === "matcha"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 7; anchors.leftMargin: 8; anchors.rightMargin: 8
                                            height: 20; spacing: 6
                                            Rectangle { Layout.preferredWidth: 56; Layout.fillHeight: true; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18); Row { x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 4; Rectangle { width: 8; height: 8; radius: 3; color: pickerWin.accentColor } Rectangle { width: 18; height: 6; radius: 2; color: pickerWin.fgTint(0.24) } } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 68; Layout.fillHeight: true; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45); Rectangle { anchors.centerIn: parent; width: 32; height: 5; radius: 2; color: pickerWin.fgPrimary } }
                                            Item { Layout.fillWidth: true }
                                            Rectangle { Layout.preferredWidth: 56; Layout.fillHeight: true; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18); Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 3; color: pickerWin.accentColor } }
                                        }

                                        // 06 Terracotta Left Studio Rail (terracotta)
                                        Rectangle {
                                            visible: parent.bid === "terracotta"
                                            anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
                                            anchors.margins: 7
                                            width: 18; radius: 6
                                            color: pickerWin.tonalBg
                                            border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Rectangle { anchors.top: parent.top; anchors.topMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; width: 8; height: 8; radius: 3; color: pickerWin.accentColor }
                                            Column { anchors.centerIn: parent; spacing: 5; Rectangle { width: 6; height: 6; radius: 3; color: pickerWin.fgTint(0.35) } Rectangle { width: 6; height: 16; radius: 3; color: pickerWin.fgPrimary } Rectangle { width: 6; height: 6; radius: 3; color: pickerWin.fgTint(0.35) } }
                                            Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; width: 8; height: 8; radius: 4; color: pickerWin.accentColor }
                                        }

                                        // 07 Yozakura Capsule (yozakura)
                                        RowLayout {
                                            visible: parent.bid === "yozakura"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.topMargin: 8; anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 18; spacing: 8
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 9; color: pickerWin.aTint(0.16); border.width: 1; border.color: pickerWin.aTint(0.50); Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: pickerWin.accentColor } }
                                            Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 9; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.50); Rectangle { anchors.centerIn: parent; width: 32; height: 5; radius: 2; color: pickerWin.fgPrimary } }
                                            Rectangle { Layout.preferredWidth: 52; Layout.fillHeight: true; radius: 9; color: pickerWin.aTint(0.16); border.width: 1; border.color: pickerWin.aTint(0.50); Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 7; radius: 4; color: pickerWin.accentColor } }
                                        }

                                        // 08 Saffron Recessed Crown (saffron)
                                        Item {
                                            visible: parent.bid === "saffron"
                                            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                            anchors.leftMargin: 10; anchors.rightMargin: 10
                                            height: 22
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; width: 52; height: 17; bottomLeftRadius: 7; bottomRightRadius: 7; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18); Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 6; radius: 2; color: pickerWin.accentColor } }
                                            Rectangle {
                                                anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter; width: 68; height: 21; bottomLeftRadius: 8; bottomRightRadius: 8; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.55)
                                                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 8; anchors.rightMargin: 8; height: 2; color: pickerWin.accentColor }
                                                Rectangle { anchors.centerIn: parent; width: 28; height: 5; radius: 2; color: pickerWin.fgPrimary }
                                            }
                                            Rectangle { anchors.top: parent.top; anchors.right: parent.right; width: 52; height: 17; bottomLeftRadius: 7; bottomRightRadius: 7; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18); Rectangle { anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 6; radius: 2; color: pickerWin.accentColor } }
                                        }
                                    }

                                    // =================================================
                                    // DECK 2: LAUNCHER PREVIEWS (active theme palette)
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 2

                                        readonly property string lid: vCard.modelData.id

                                        // 01 Editorial Split (sumi-ink)
                                        Rectangle {
                                            visible: parent.lid === "sumi-ink"
                                            anchors.centerIn: parent; width: 148; height: 84; radius: 4
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.22)
                                            RowLayout {
                                                anchors.fill: parent; spacing: 0
                                                Rectangle { Layout.preferredWidth: 46; Layout.fillHeight: true; color: pickerWin.aTint(0.22); Rectangle { anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 7; width: 18; height: 4; color: pickerWin.accentColor } }
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 8; spacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 2; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 10; radius: 2; color: pickerWin.aTint(0.32) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 2; color: pickerWin.fgTint(0.12) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 2; color: pickerWin.fgTint(0.08) }
                                                    Item { Layout.fillHeight: true }
                                                }
                                            }
                                        }

                                        // 02 Detached Spotlight (monolith)
                                        ColumnLayout {
                                            visible: parent.lid === "monolith"
                                            anchors.centerIn: parent; width: 136; spacing: 6
                                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 18; radius: 9; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor; Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 4; radius: 2; color: pickerWin.fgPrimary } }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 58; radius: 8; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.fgTint(0.18)
                                                Column { anchors.fill: parent; anchors.margins: 7; spacing: 5
                                                    Rectangle { width: parent.width; height: 10; radius: 4; color: pickerWin.accentColor }
                                                    Rectangle { width: parent.width * 0.8; height: 7; radius: 3; color: pickerWin.fgTint(0.18) }
                                                    Rectangle { width: parent.width * 0.65; height: 7; radius: 3; color: pickerWin.fgTint(0.12) }
                                                }
                                            }
                                        }

                                        // 03 Velvet Gallery Right Art (kintsugi)
                                        Rectangle {
                                            visible: parent.lid === "kintsugi"
                                            anchors.centerIn: parent; width: 148; height: 84; radius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.36)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 7; spacing: 7
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 5; color: pickerWin.bgTint(0.90); border.width: 1; border.color: pickerWin.aTint(0.55) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 11; radius: 5; color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 4; color: pickerWin.fgTint(0.14) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 4; color: pickerWin.fgTint(0.09) }
                                                    Item { Layout.fillHeight: true }
                                                }
                                                Rectangle { Layout.preferredWidth: 46; Layout.fillHeight: true; radius: 7; color: pickerWin.aTint(0.24); border.width: 1; border.color: pickerWin.aTint(0.45) }
                                            }
                                        }

                                        // 04 Nordic Minimal Spotlight (nordic)
                                        Rectangle {
                                            visible: parent.lid === "nordic"
                                            anchors.centerIn: parent; width: 128; height: 84; radius: 8
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.36)
                                            Column {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                                Rectangle { width: parent.width; height: 14; radius: 5; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.accentColor }
                                                Rectangle { width: parent.width; height: 10; radius: 4; color: pickerWin.accentColor }
                                                Rectangle { width: parent.width * 0.85; height: 8; radius: 3; color: pickerWin.fgTint(0.16) }
                                                Rectangle { width: parent.width * 0.7; height: 8; radius: 3; color: pickerWin.fgTint(0.10) }
                                            }
                                        }

                                        // 05 Matcha Zen Bento (matcha)
                                        Rectangle {
                                            visible: parent.lid === "matcha"
                                            anchors.centerIn: parent; width: 148; height: 84; radius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.38)
                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 7; spacing: 7
                                                ColumnLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 5; color: pickerWin.bgTint(0.90); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 10; radius: 4; color: pickerWin.aTint(0.28) }
                                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 8; radius: 4; color: pickerWin.fgTint(0.12) }
                                                    Item { Layout.fillHeight: true }
                                                }
                                                Rectangle {
                                                    Layout.preferredWidth: 50; Layout.fillHeight: true; radius: 7; color: pickerWin.bgTint(0.92); border.width: 1; border.color: pickerWin.aTint(0.30)
                                                    Column { anchors.centerIn: parent; spacing: 5
                                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 18; height: 18; radius: 5; color: pickerWin.accentColor }
                                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 28; height: 4; radius: 2; color: pickerWin.fgPrimary }
                                                    }
                                                }
                                            }
                                        }

                                        // 06 Terracotta Left-Rail Folio (terracotta)
                                        Rectangle {
                                            visible: parent.lid === "terracotta"
                                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 8
                                            width: 104; radius: 8
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45)
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 7; spacing: 5
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 12; radius: 4; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.accentColor }
                                                GridLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 2; columnSpacing: 4; rowSpacing: 4
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.aTint(0.35); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.fgTint(0.12) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.fgTint(0.12) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.fgTint(0.08) }
                                                }
                                            }
                                        }

                                        // 07 Yozakura Orb Gallery (yozakura)
                                        Rectangle {
                                            visible: parent.lid === "yozakura"
                                            anchors.centerIn: parent; width: 136; height: 84; radius: 12
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Column {
                                                anchors.centerIn: parent; width: 112; spacing: 6
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 26; height: 26; radius: 13; color: pickerWin.aTint(0.35); border.width: 1; border.color: pickerWin.accentColor }
                                                Rectangle { width: parent.width; height: 12; radius: 6; color: pickerWin.bgTint(0.92); border.width: 1; border.color: pickerWin.aTint(0.55) }
                                                Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                                                    Rectangle { width: 26; height: 14; radius: 5; color: pickerWin.accentColor }
                                                    Rectangle { width: 26; height: 14; radius: 5; color: pickerWin.fgTint(0.14) }
                                                    Rectangle { width: 26; height: 14; radius: 5; color: pickerWin.fgTint(0.14) }
                                                }
                                            }
                                        }

                                        // 08 Saffron Top Command Crown (saffron)
                                        Rectangle {
                                            visible: parent.lid === "saffron"
                                            anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                                            width: 150; height: 80; bottomLeftRadius: 10; bottomRightRadius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; anchors.leftMargin: 16; anchors.rightMargin: 16; height: 2; color: pickerWin.accentColor }
                                            ColumnLayout {
                                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 13; radius: 5; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.accentColor }
                                                GridLayout {
                                                    Layout.fillWidth: true; Layout.fillHeight: true; columns: 2; columnSpacing: 5; rowSpacing: 5
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.aTint(0.34); border.width: 1; border.color: pickerWin.accentColor }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.fgTint(0.12) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.fgTint(0.12) }
                                                    Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 4; color: pickerWin.fgTint(0.08) }
                                                }
                                            }
                                        }
                                    }

                                    // =================================================
                                    // DECK 3: HYPRLOCK PREVIEWS (active theme palette)
                                    // =================================================
                                    Item {
                                        anchors.fill: parent
                                        visible: pickerWin.activeTab === 3

                                        readonly property string kid: vCard.modelData.id

                                        // Soft obsidian radial ambient backdrop
                                        Rectangle {
                                            anchors.fill: parent
                                            gradient: Gradient {
                                                orientation: Gradient.Vertical
                                                GradientStop { position: 0.0; color: pickerWin.aTint(0.10) }
                                                GradientStop { position: 0.55; color: pickerWin.bgTint(0.96) }
                                                GradientStop { position: 1.0; color: pickerWin.bgTint(1.0) }
                                            }
                                        }

                                        // 01 Center
                                        Column {
                                            visible: parent.kid === "center"
                                            anchors.centerIn: parent; spacing: 6
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "19:24"; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 24; font.bold: true }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 42; height: 3; radius: 2; color: pickerWin.fgTint(0.38) }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 76; height: 14; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor; Rectangle { anchors.centerIn: parent; width: 22; height: 3; radius: 2; color: pickerWin.fgTint(0.45) } }
                                        }

                                        // 02 Stacked
                                        Column {
                                            visible: parent.kid === "stacked"
                                            anchors.centerIn: parent; spacing: 2
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "19"; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; font.bold: true }
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "24"; color: pickerWin.accentColor; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; font.bold: true }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 24; height: 2; radius: 1; color: pickerWin.accentColor }
                                            Item { width: 1; height: 4 }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 11; radius: 5; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.50) }
                                        }

                                        // 03 Studio Left Rail
                                        Row {
                                            visible: parent.kid === "studio"
                                            anchors.left: parent.left; anchors.leftMargin: 22; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                            Rectangle { width: 3; height: 56; radius: 2; color: pickerWin.accentColor; anchors.verticalCenter: parent.verticalCenter }
                                            Column {
                                                spacing: 5; anchors.verticalCenter: parent.verticalCenter
                                                Text { text: "19:24"; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; font.bold: true }
                                                Rectangle { width: 48; height: 3; radius: 2; color: pickerWin.fgTint(0.38) }
                                                Rectangle { width: 74; height: 13; radius: 5; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor }
                                            }
                                        }

                                        // 04 Split Diagonal
                                        Item {
                                            visible: parent.kid === "split"
                                            anchors.fill: parent; anchors.margins: 12
                                            Column {
                                                anchors.top: parent.top; anchors.left: parent.left; spacing: 3
                                                Text { text: "19:24"; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 22; font.bold: true }
                                                Rectangle { width: 44; height: 3; radius: 2; color: pickerWin.fgTint(0.38) }
                                            }
                                            Rectangle {
                                                anchors.bottom: parent.bottom; anchors.right: parent.right
                                                width: 72; height: 14; radius: 6; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor
                                            }
                                        }

                                        // 05 Bottom Corner
                                        Column {
                                            visible: parent.kid === "corner"
                                            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 12; spacing: 4
                                            Text { text: "19:24"; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18; font.bold: true }
                                            Rectangle { width: 40; height: 3; radius: 2; color: pickerWin.fgTint(0.36) }
                                            Rectangle { width: 68; height: 12; radius: 5; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor }
                                        }

                                        // 06 Obsidian Card
                                        Rectangle {
                                            visible: parent.kid === "card"
                                            anchors.centerIn: parent; width: 108; height: 76; radius: 10
                                            color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.aTint(0.45)
                                            Column {
                                                anchors.centerIn: parent; spacing: 5
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "19:24"; color: pickerWin.fgPrimary; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 19; font.bold: true }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 3; radius: 2; color: pickerWin.fgTint(0.32) }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 74; height: 13; radius: 5; color: pickerWin.bgTint(0.95); border.width: 1; border.color: pickerWin.accentColor }
                                            }
                                        }

                                        // 07 Sculpted Serif
                                        Column {
                                            visible: parent.kid === "serif"
                                            anchors.centerIn: parent; spacing: 6
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "19:24"; color: pickerWin.fgPrimary; font.family: "Georgia"; font.pixelSize: 26 }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 46; height: 3; radius: 2; color: pickerWin.aTint(0.65) }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 76; height: 14; radius: 5; color: pickerWin.tonalBg; border.width: 1; border.color: pickerWin.accentColor }
                                        }

                                        // 08 Whisper Mono
                                        Column {
                                            visible: parent.kid === "whisper"
                                            anchors.centerIn: parent; spacing: 7
                                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "19:24"; color: pickerWin.fgTint(0.88); font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 17 }
                                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 34; height: 2; radius: 1; color: pickerWin.fgTint(0.28) }
                                            Row {
                                                anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                                                Rectangle { width: 5; height: 5; radius: 3; color: pickerWin.accentColor }
                                                Rectangle { width: 5; height: 5; radius: 3; color: pickerWin.accentColor }
                                                Rectangle { width: 5; height: 5; radius: 3; color: pickerWin.accentColor }
                                                Rectangle { width: 5; height: 5; radius: 3; color: pickerWin.fgTint(0.30) }
                                            }
                                        }
                                    }
                                }

                                // Bottom card label row (index + name + active dot + swatches/tag)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 7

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

                                    // Swatches on Theme deck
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

                                    // Compact geometry label on Bar / Launcher / Lock decks
                                    Text {
                                        visible: pickerWin.activeTab > 0
                                        text: (vCard.isCurrent && pickerWin.isTabAuto) ? "Auto" : (vCard.modelData.tag || "")
                                        color: (vCard.isCurrent && pickerWin.isTabAuto) ? pickerWin.accentColor : pickerWin.fgDim
                                        font.family: "Inter"
                                        font.pixelSize: 11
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
