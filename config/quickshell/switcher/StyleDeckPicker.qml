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
    property string powerStyle: "palette"

    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color surfaceBg: "#07070a"
    property color tonalBg: "#121216"
    property color fgPrimary: "#f2efe9"
    property color fgMuted: "#86827b"
    property color fgDim: "#5e5a54"
    property string themeMark: ""

    property var themeCatalog: []
    property var themeWallpapers: ({})
    property int themeWallRev: 0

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
    readonly property int deckRadius: isSumi ? 4 : 10
    readonly property int cardRadius: isSumi ? 3 : 8
    readonly property int innerRadius: isSumi ? 2 : 6
    readonly property color oledSurface: "#F4040406"
    readonly property color innerSurface: "#FF070709"
    readonly property color hairline: "#1AFFFFFF"
    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    readonly property var deckTabs: [
        { id: "theme",    label: "Theme" },
        { id: "bar",      label: "Bar" },
        { id: "launcher", label: "Launcher" },
        { id: "lock",     label: "Lock" },
        { id: "clock",    label: "Clock" },
        { id: "power",    label: "Power" }
    ]

    readonly property var barCatalog: [
        { id: "sumi-ink",   name: "Flat Rail",    desc: "Edge-to-edge top bar, sharp corners" },
        { id: "monolith",   name: "Floating",     desc: "Floating full-width top bar" },
        { id: "matcha",     name: "Bento Pods",   desc: "3 detached floating top pods" },
        { id: "terracotta", name: "Side Rail",    desc: "46px left vertical studio rail" },
        { id: "saffron",    name: "Crown",        desc: "Recessed top crown strip" }
    ]

    readonly property var launcherCatalog: [
        { id: "spotlight", name: "Spotlight", desc: "Single-column command palette" },
        { id: "split",     name: "Split",     desc: "App list with wallpaper detail pane" },
        { id: "grid",      name: "Grid",      desc: "4-column visual app deck" }
    ]

    readonly property var lockCatalog: [
        { id: "horizon",   name: "Horizon",   desc: "Wide horizontal lock screen" },
        { id: "atelier",   name: "Atelier",   desc: "Studio asymmetric typography" },
        { id: "gallery",   name: "Gallery",   desc: "Framed wallpaper showcase" },
        { id: "monument",  name: "Monument",  desc: "Large centered numeral stack" },
        { id: "editorial", name: "Editorial", desc: "Left-aligned index layout" },
        { id: "medallion", name: "Medallion", desc: "Centered circular emblem" },
        { id: "sumi",      name: "Sumi",      desc: "Minimal matte ink layout" },
        { id: "monolith",  name: "Monolith",  desc: "High-contrast monochrome" }
    ]

    readonly property var clockCatalog: [
        { id: "minimal",   name: "Minimal",   desc: "Clean horizontal HH:MM with date" },
        { id: "editorial", name: "Editorial", desc: "Stacked tabular numerals" },
        { id: "analog",    name: "Analog",    desc: "Precision matte circular dial" }
    ]

    readonly property var powerCatalog: [
        { id: "palette", name: "Palette", desc: "Vertical command list with hints" },
        { id: "bento",   name: "Grid",    desc: "3×2 architectural tile grid" },
        { id: "strip",   name: "Strip",   desc: "Compact horizontal action dock" }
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
        if (activeTab === 2) {
            var ls = (launcherStyle === "auto" || launcherStyle === "") ? activeThemeId : launcherStyle;
            if (ls === "grid" || ls === "kintsugi" || ls === "yozakura" || ls === "saffron") return "grid";
            if (ls === "split" || ls === "sumi-ink" || ls === "matcha" || ls === "terracotta") return "split";
            return "spotlight";
        }
        if (activeTab === 3) return lockStyle;
        if (activeTab === 4) return clockStyle;
        return powerStyle;
    }

    readonly property bool supportsAuto: activeTab >= 1 && activeTab <= 3
    readonly property bool isTabAuto: supportsAuto && (activeStyleValue === "auto" || activeStyleValue === "")

    function syncIndexForTab(tabIdx) {
        var cat = pickerWin.activeCatalog;
        var cur = pickerWin.effectiveCurrentId;
        var idx = 0;
        for (var i = 0; i < cat.length; i++) {
            if (cat[i].id === cur) { idx = i; break; }
        }
        pickerWin.pickerIndex = idx;
    }

    function switchTab(tabIdx) {
        pickerWin.activeTab = ((tabIdx % 6) + 6) % 6;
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

    function themeWallUrl(tid) {
        var _r = pickerWin.themeWallRev;
        if (!pickerWin.themeWallpapers) return "";
        return pickerWin.themeWallpapers[tid] || pickerWin.themeWallpapers["_current"] || "";
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-themepicker"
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
        id: stage
        anchors.fill: parent
        focus: true
        opacity: 0

        Component.onCompleted: {
            opacity = 1;
            pickerWin.syncIndexForTab(pickerWin.activeTab);
            stage.forceActiveFocus();
        }

        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: pickerWin.closeRequested()
        Keys.onTabPressed: pickerWin.switchTab(pickerWin.activeTab + 1)
        Keys.onBacktabPressed: pickerWin.switchTab(pickerWin.activeTab - 1)
        Keys.onReturnPressed: pickerWin.commitIndex(pickerWin.pickerIndex)
        Keys.onEnterPressed: pickerWin.commitIndex(pickerWin.pickerIndex)
        Keys.onLeftPressed: {
            var n = pickerWin.activeCatalog.length;
            if (n > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - 1 + n) % n;
        }
        Keys.onRightPressed: {
            var n = pickerWin.activeCatalog.length;
            if (n > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + 1) % n;
        }
        Keys.onUpPressed: {
            var n = pickerWin.activeCatalog.length;
            var cols = pickerWin.activeTab === 0 ? 4 : Math.min(3, n);
            if (n > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - cols + n) % n;
        }
        Keys.onDownPressed: {
            var n = pickerWin.activeCatalog.length;
            var cols = pickerWin.activeTab === 0 ? 4 : Math.min(3, n);
            if (n > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + cols) % n;
        }
        Keys.onPressed: function(ev) {
            if (ev.key === Qt.Key_Q) { pickerWin.closeRequested(); ev.accepted = true; }
            else if (ev.key === Qt.Key_0 && pickerWin.supportsAuto) { pickerWin.commitAuto(); ev.accepted = true; }
            else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_8) {
                var idx = ev.key - Qt.Key_1;
                if (idx < pickerWin.activeCatalog.length) pickerWin.commitIndex(idx);
                ev.accepted = true;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#6C040406"
            MouseArea {
                anchors.fill: parent
                onClicked: pickerWin.closeRequested()
            }
        }

        Rectangle {
            id: deck
            anchors.centerIn: parent
            width: pickerWin.activeTab === 0 ? 840 : 620
            height: deckCol.implicitHeight + 36
            radius: pickerWin.deckRadius
            color: pickerWin.oledSurface
            border.width: 1
            border.color: pickerWin.hairline

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: deckCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 14

                // Underline Tab Header + Optional Follow-Theme Button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    Row {
                        spacing: 16

                        Repeater {
                            model: pickerWin.deckTabs

                            delegate: Item {
                                id: tabBtn
                                required property var modelData
                                required property int index
                                readonly property bool active: pickerWin.activeTab === index
                                width: tabTxt.implicitWidth + 4
                                height: 28

                                Text {
                                    id: tabTxt
                                    anchors.centerIn: parent
                                    text: tabBtn.modelData.label
                                    color: tabBtn.active ? pickerWin.fgPrimary : (tabMa.containsMouse ? "#c6c1b8" : pickerWin.fgMuted)
                                    font.family: pickerWin.uiFont
                                    font.pixelSize: 12
                                    font.weight: tabBtn.active ? Font.DemiBold : Font.Normal
                                }

                                Rectangle {
                                    visible: tabBtn.active
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 2
                                    color: pickerWin.accentColor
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

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: pickerWin.supportsAuto
                        Layout.preferredWidth: autoTxt.implicitWidth + 16
                        Layout.preferredHeight: 24
                        radius: pickerWin.innerRadius
                        color: autoMa.containsMouse ? "#12FFFFFF" : pickerWin.innerSurface
                        border.width: 1
                        border.color: pickerWin.isTabAuto ? pickerWin.accentColor : "#1AFFFFFF"

                        Text {
                            id: autoTxt
                            anchors.centerIn: parent
                            text: pickerWin.isTabAuto ? "Auto: Theme" : "Reset to Auto"
                            color: pickerWin.isTabAuto ? pickerWin.accentColor : pickerWin.fgMuted
                            font.family: pickerWin.monoFont
                            font.pixelSize: 10
                            font.bold: pickerWin.isTabAuto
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

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#14FFFFFF"
                }

                // ── THEME TAB (8 Themes with Real Pinned Wallpapers + Palette Bars) ──
                GridLayout {
                    visible: pickerWin.activeTab === 0
                    Layout.fillWidth: true
                    columns: 4
                    rowSpacing: 10
                    columnSpacing: 10

                    Repeater {
                        model: pickerWin.activeTab === 0 ? pickerWin.themeCatalog : []

                        delegate: Rectangle {
                            id: tCard
                            required property var modelData
                            required property int index
                            readonly property bool isCur: modelData.id === pickerWin.activeThemeId
                            readonly property bool isSel: index === pickerWin.pickerIndex
                            readonly property color tAcc: modelData.accent || pickerWin.accentColor

                            Layout.fillWidth: true
                            Layout.preferredHeight: 150
                            radius: pickerWin.cardRadius
                            color: pickerWin.innerSurface
                            border.width: (isCur || isSel) ? 1 : 1
                            border.color: isCur ? tAcc : (isSel ? "#66FFFFFF" : (tMa.containsMouse ? "#30FFFFFF" : "#14FFFFFF"))
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 0

                                // Wallpaper preview
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Image {
                                        anchors.fill: parent
                                        source: pickerWin.themeWallUrl(tCard.modelData.id)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(240, 135)
                                        opacity: status === Image.Ready ? 0.85 : 0.0
                                    }

                                    // 2px top accent hairline on active theme
                                    Rectangle {
                                        visible: tCard.isCur
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 2
                                        color: tCard.tAcc
                                    }
                                }

                                // Palette strip (4 crisp bars, zero puffy circles)
                                Row {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 3

                                    Repeater {
                                        model: tCard.modelData.swatches || []
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: tCard.width / 4
                                            height: 3
                                            color: modelData
                                        }
                                    }
                                }

                                // Footer label
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    Layout.leftMargin: 10
                                    Layout.rightMargin: 10

                                    Text {
                                        Layout.fillWidth: true
                                        text: tCard.modelData.name || tCard.modelData.id
                                        color: tCard.isCur ? tCard.tAcc : pickerWin.fgPrimary
                                        font.family: pickerWin.uiFont
                                        font.pixelSize: 12
                                        font.weight: tCard.isCur ? Font.DemiBold : Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: tCard.isCur
                                        text: "Active"
                                        color: tCard.tAcc
                                        font.family: pickerWin.monoFont
                                        font.pixelSize: 10
                                    }
                                }
                            }

                            MouseArea {
                                id: tMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: pickerWin.commitIndex(tCard.index)
                            }
                        }
                    }
                }

                // ── STYLE TABS (Bar / Launcher / Lock / Clock / Power — Lightweight Flat Cards) ──
                GridLayout {
                    visible: pickerWin.activeTab !== 0
                    Layout.fillWidth: true
                    columns: pickerWin.activeCatalog.length <= 3 ? pickerWin.activeCatalog.length : 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: pickerWin.activeTab !== 0 ? pickerWin.activeCatalog : []

                        delegate: Rectangle {
                            id: sCard
                            required property var modelData
                            required property int index
                            readonly property bool isCur: modelData.id === pickerWin.effectiveCurrentId
                            readonly property bool isSel: index === pickerWin.pickerIndex

                            Layout.fillWidth: true
                            Layout.preferredHeight: 74
                            radius: pickerWin.cardRadius
                            color: isCur ? "#12FFFFFF" : (isSel ? "#0CFFFFFF" : (sMa.containsMouse ? "#08FFFFFF" : pickerWin.innerSurface))
                            border.width: 1
                            border.color: isCur ? pickerWin.accentColor : (isSel ? "#44FFFFFF" : "#14FFFFFF")

                            Rectangle {
                                visible: sCard.isCur
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 10
                                anchors.bottomMargin: 10
                                width: 2
                                radius: 1
                                color: pickerWin.accentColor
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 12
                                anchors.topMargin: 12
                                anchors.bottomMargin: 12
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        Layout.fillWidth: true
                                        text: sCard.modelData.name || sCard.modelData.id
                                        color: sCard.isCur ? pickerWin.accentColor : pickerWin.fgPrimary
                                        font.family: pickerWin.uiFont
                                        font.pixelSize: 13
                                        font.weight: sCard.isCur ? Font.DemiBold : Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: sCard.isCur
                                        text: "󰄬"
                                        color: pickerWin.accentColor
                                        font.family: pickerWin.monoFont
                                        font.pixelSize: 13
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: sCard.modelData.desc || ""
                                    color: pickerWin.fgMuted
                                    font.family: pickerWin.uiFont
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: sMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: pickerWin.commitIndex(sCard.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
