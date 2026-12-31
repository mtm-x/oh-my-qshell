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
    onActiveTabChanged: {
        pickerWin.hoveredIdx = -1;
        pickerWin.syncIndexForTab(pickerWin.activeTab);
    }
    property int pickerIndex: 0
    property int hoveredIdx: -1
    readonly property int focusIdx: pickerWin.hoveredIdx >= 0 ? pickerWin.hoveredIdx : pickerWin.pickerIndex

    signal closeRequested()
    signal selectTheme(string themeId)
    signal selectBar(string styleId)
    signal selectLauncher(string styleId)
    signal selectLock(string styleId)
    signal selectClock(string styleId)
    signal selectPower(string styleId)

    readonly property bool isSumi: activeThemeId === "sumi-ink"
    readonly property int deckRadius: isSumi ? 6 : 14
    readonly property int cardRadius: isSumi ? 4 : 10
    readonly property int innerRadius: isSumi ? 3 : 7
    readonly property color oledSurface: "#D809090D"
    readonly property color innerSurface: "#FF0E0E12"
    readonly property color hairline: "#16FFFFFF"
    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    readonly property string currentWallSrc: {
        var _r = themeWallRev;
        return (themeWallpapers && themeWallpapers["_current"]) ? themeWallpapers["_current"] : "";
    }

    function themeWallUrl(tid) {
        var _r = pickerWin.themeWallRev;
        if (!pickerWin.themeWallpapers) return "";
        return pickerWin.themeWallpapers[tid] || pickerWin.themeWallpapers["_current"] || "";
    }

    function aTint(alpha) { return Qt.rgba(accentColor.r, accentColor.g, accentColor.b, alpha); }
    function fgTint(alpha) { return Qt.rgba(fgPrimary.r, fgPrimary.g, fgPrimary.b, alpha); }
    function bgTint(alpha) { return Qt.rgba(surfaceBg.r, surfaceBg.g, surfaceBg.b, alpha); }

    SystemClock {
        id: sampleClock
        precision: SystemClock.Minutes
    }
    readonly property date sampleDate: sampleClock.date || new Date()
    readonly property string nowHH: (sampleDate.getHours() < 10 ? "0" : "") + sampleDate.getHours()
    readonly property string nowMM: (sampleDate.getMinutes() < 10 ? "0" : "") + sampleDate.getMinutes()
    readonly property string nowDateShort: {
        var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        var mos = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return days[sampleDate.getDay()] + ", " + mos[sampleDate.getMonth()] + " " + sampleDate.getDate();
    }

    readonly property var deckTabs: [
        { id: "theme",    label: "Theme" },
        { id: "bar",      label: "Bar" },
        { id: "launcher", label: "Launcher" },
        { id: "lock",     label: "Lock" },
        { id: "clock",    label: "Clock" },
        { id: "power",    label: "Power" }
    ]

    readonly property var barCatalog: [
        { id: "sumi-ink",   name: "Flat Rail" },
        { id: "monolith",   name: "Floating" },
        { id: "matcha",     name: "Bento Pods" },
        { id: "terracotta", name: "Side Rail" }
    ]

    readonly property var launcherCatalog: [
        { id: "spotlight", name: "Spotlight" },
        { id: "split",     name: "Split" },
        { id: "grid",      name: "Grid" }
    ]

    readonly property var lockCatalog: [
        { id: "horizon",   name: "Horizon" },
        { id: "atelier",   name: "Atelier" },
        { id: "gallery",   name: "Gallery" },
        { id: "monument",  name: "Monument" },
        { id: "editorial", name: "Editorial" },
        { id: "medallion", name: "Medallion" },
        { id: "sumi",      name: "Sumi" },
        { id: "monolith",  name: "Monolith" }
    ]

    readonly property var clockCatalog: [
        { id: "minimal",   name: "Minimal" },
        { id: "editorial", name: "Editorial" },
        { id: "analog",    name: "Analog" }
    ]

    readonly property var powerCatalog: [
        { id: "palette", name: "Palette" },
        { id: "bento",   name: "Grid" },
        { id: "strip",   name: "Strip" }
    ]

    readonly property var activeCatalog: {
        if (activeTab === 1) return barCatalog;
        if (activeTab === 2) return launcherCatalog;
        if (activeTab === 3) return lockCatalog;
        if (activeTab === 4) return clockCatalog;
        if (activeTab === 5) return powerCatalog;
        return themeCatalog;
    }

    readonly property int gridCols: activeCatalog.length <= 3 ? 3 : 4
    readonly property bool singleRowTab: activeCatalog.length <= 4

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

    function switchTab(tabIdx) { pickerWin.activeTab = ((tabIdx % 6) + 6) % 6; }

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
            if (n > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex - pickerWin.gridCols + n) % n;
        }
        Keys.onDownPressed: {
            var n = pickerWin.activeCatalog.length;
            if (n > 0) pickerWin.pickerIndex = (pickerWin.pickerIndex + pickerWin.gridCols) % n;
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
            color: "#9E040406"
            MouseArea {
                anchors.fill: parent
                onClicked: pickerWin.closeRequested()
            }
        }

        Rectangle {
            id: deck
            anchors.centerIn: parent
            width: 960
            height: 452
            radius: pickerWin.deckRadius
            color: pickerWin.oledSurface
            border.width: 1
            border.color: pickerWin.hairline

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: deckCol
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                // Clean top tab bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Row {
                        spacing: 4

                        Repeater {
                            model: pickerWin.deckTabs

                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                required property int index
                                readonly property bool active: pickerWin.activeTab === index
                                width: tabTxt.implicitWidth + 22
                                height: 30
                                radius: pickerWin.innerRadius
                                color: active ? "#16FFFFFF" : (tabMa.containsMouse ? "#0BFFFFFF" : "transparent")
                                Behavior on color { ColorAnimation { duration: 110 } }

                                Text {
                                    id: tabTxt
                                    anchors.centerIn: parent
                                    text: tabBtn.modelData.label
                                    color: tabBtn.active ? pickerWin.fgPrimary : (tabMa.containsMouse ? "#c8c4bc" : pickerWin.fgMuted)
                                    font.family: pickerWin.uiFont
                                    font.pixelSize: 12
                                    font.weight: tabBtn.active ? Font.DemiBold : Font.Medium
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
                        Layout.preferredWidth: autoTxt.implicitWidth + 20
                        Layout.preferredHeight: 28
                        radius: pickerWin.innerRadius
                        color: pickerWin.isTabAuto ? pickerWin.aTint(0.16) : (autoMa.containsMouse ? "#12FFFFFF" : "#0AFFFFFF")
                        Behavior on color { ColorAnimation { duration: 110 } }

                        Text {
                            id: autoTxt
                            anchors.centerIn: parent
                            text: pickerWin.isTabAuto ? "Follows Theme" : "Follow Theme"
                            color: pickerWin.isTabAuto ? pickerWin.accentColor : pickerWin.fgMuted
                            font.family: pickerWin.uiFont
                            font.pixelSize: 11
                            font.weight: pickerWin.isTabAuto ? Font.DemiBold : Font.Normal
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

                // Fixed-stage Preview Area (outer deck never shifts width or height across tabs)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    GridLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        columns: pickerWin.gridCols
                        rowSpacing: 16
                        columnSpacing: 16

                        Repeater {
                            model: pickerWin.activeCatalog

                            delegate: Item {
                                id: vCard
                                required property var modelData
                                required property int index

                                readonly property bool isCur: {
                                    if (pickerWin.activeTab === 0) return modelData.id === pickerWin.activeThemeId;
                                    if (pickerWin.supportsAuto && pickerWin.isTabAuto) return false;
                                    return modelData.id === pickerWin.effectiveCurrentId;
                                }
                                readonly property bool isFocus: index === pickerWin.focusIdx
                                readonly property color cardAcc: (pickerWin.activeTab === 0 && modelData.accent) ? modelData.accent : pickerWin.accentColor

                                z: isFocus ? 30 : (isCur ? 5 : 1)
                                Layout.fillWidth: true
                                Layout.preferredHeight: pickerWin.singleRowTab ? (pickerWin.gridCols === 3 ? 232 : 200) : 168

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 7
                                scale: vCard.isFocus ? 1.075 : 0.95
                                opacity: vCard.isFocus ? 1.0 : (vCard.isCur ? 0.92 : 0.72)

                                Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutExpo } }
                                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                // Framed Visual Miniature Preview
                                ClippingRectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: pickerWin.cardRadius
                                    color: pickerWin.innerSurface
                                    border.width: (vCard.isCur || vCard.isFocus) ? 2 : 1
                                    border.color: vCard.isCur ? vCard.cardAcc : (vCard.isFocus ? "#70FFFFFF" : "#12FFFFFF")

                                    Loader {
                                        anchors.fill: parent
                                        property var itemData: vCard.modelData
                                        property color itemAccent: vCard.cardAcc
                                        sourceComponent: {
                                            if (pickerWin.activeTab === 0) return themePreviewComp;
                                            if (pickerWin.activeTab === 1) return barPreviewComp;
                                            if (pickerWin.activeTab === 2) return launcherPreviewComp;
                                            if (pickerWin.activeTab === 3) return lockPreviewComp;
                                            if (pickerWin.activeTab === 4) return clockPreviewComp;
                                            return powerPreviewComp;
                                        }
                                    }

                                    MouseArea {
                                        id: cardMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: pickerWin.hoveredIdx = vCard.index
                                        onExited: if (pickerWin.hoveredIdx === vCard.index) pickerWin.hoveredIdx = -1
                                        onClicked: pickerWin.commitIndex(vCard.index)
                                    }
                                }

                                // Clean 1-line title (no marketing copy, no index numbers)
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 3
                                    Layout.rightMargin: 3

                                    Text {
                                        Layout.fillWidth: true
                                        text: vCard.modelData.name || vCard.modelData.id
                                        color: vCard.isCur ? vCard.cardAcc : (vCard.isFocus ? pickerWin.fgPrimary : "#9a968e")
                                        font.family: pickerWin.uiFont
                                        font.pixelSize: 12
                                        font.weight: (vCard.isCur || vCard.isFocus) ? Font.DemiBold : Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    // Theme color strip on Theme tab only
                                    Row {
                                        visible: pickerWin.activeTab === 0 && !!(vCard.modelData.swatches)
                                        spacing: 3
                                        Repeater {
                                            model: (pickerWin.activeTab === 0 && vCard.modelData.swatches) ? vCard.modelData.swatches : []
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 8
                                                height: 8
                                                radius: 2
                                                color: modelData
                                                border.width: 1
                                                border.color: "#22FFFFFF"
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

    // ═══════════════════════════════════════════════════════════════════
    // PREVIEW 0: THEME (Wallpaper + Miniature Bar & Tiled Window Chrome)
    // ═══════════════════════════════════════════════════════════════════
    Component {
        id: themePreviewComp
        Item {
            readonly property var d: (parent && parent.itemData) ? parent.itemData : ({})
            readonly property color acc: d.accent || pickerWin.accentColor
            readonly property color wBg: d.winBg || "#121216"
            readonly property color bBg: d.barBg || "#09090b"
            readonly property color fg: d.fg || "#f2efe9"
            readonly property int r: Math.min(8, Math.max(2, Math.round((d.winRadius || 6) * 0.6)))

            Image {
                anchors.fill: parent
                source: pickerWin.themeWallUrl(d.id)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(280, 175)
                opacity: status === Image.Ready ? 0.78 : 0.0
            }

            Rectangle {
                anchors.fill: parent
                color: "#38000000"
            }

            // Mini status bar
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: d.id === "sumi-ink" ? 0 : 7
                anchors.leftMargin: d.id === "sumi-ink" ? 0 : 10
                anchors.rightMargin: d.id === "sumi-ink" ? 0 : 10
                height: 11
                radius: d.id === "sumi-ink" ? 0 : 4
                color: bBg
                opacity: 0.94

                Rectangle {
                    anchors.left: parent.left; anchors.leftMargin: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 14; height: 3; radius: 1; color: acc
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 20; height: 3; radius: 1; color: fg; opacity: 0.75
                }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 12; height: 3; radius: 1; color: fg; opacity: 0.45
                }
            }

            // Mini tiled Hyprland windows showing real active border + background tone
            Row {
                anchors.fill: parent
                anchors.topMargin: 24
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.bottomMargin: 12
                spacing: 7

                Rectangle {
                    width: (parent.width - 7) * 0.58
                    height: parent.height
                    radius: r
                    color: wBg
                    opacity: 0.92
                    border.width: 1
                    border.color: acc

                    Column {
                        anchors.fill: parent; anchors.margins: 8; spacing: 5
                        Rectangle { width: parent.width * 0.55; height: 4; radius: 2; color: acc }
                        Rectangle { width: parent.width * 0.82; height: 3; radius: 1; color: fg; opacity: 0.45 }
                        Rectangle { width: parent.width * 0.64; height: 3; radius: 1; color: fg; opacity: 0.28 }
                        Rectangle { width: parent.width * 0.72; height: 3; radius: 1; color: fg; opacity: 0.22 }
                    }
                }

                Rectangle {
                    width: (parent.width - 7) * 0.42
                    height: parent.height
                    radius: r
                    color: wBg
                    opacity: 0.84
                    border.width: 1
                    border.color: "#1EFFFFFF"

                    Column {
                        anchors.fill: parent; anchors.margins: 8; spacing: 5
                        Rectangle { width: parent.width * 0.65; height: 3; radius: 1; color: fg; opacity: 0.4 }
                        Rectangle { width: parent.width * 0.85; height: 3; radius: 1; color: fg; opacity: 0.22 }
                        Rectangle { width: parent.width * 0.50; height: 3; radius: 1; color: fg; opacity: 0.22 }
                    }
                }
            }
        }
    }

    // ═══════════════════════════════════════════════════════════════════
    // PREVIEW 1: BAR (Live Wallpaper + Exact Bar Layout Geometry)
    // ═══════════════════════════════════════════════════════════════════
    Component {
        id: barPreviewComp
        Item {
            readonly property string bid: (parent && parent.itemData && parent.itemData.id) ? parent.itemData.id : ""
            readonly property color acc: pickerWin.accentColor

            Image {
                anchors.fill: parent
                source: pickerWin.currentWallSrc
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(280, 175)
                opacity: 0.62
            }

            // 1. Flat Rail
            Rectangle {
                visible: bid === "sumi-ink"
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 18; color: "#F207070A"
                Rectangle { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; height: 1; color: "#22FFFFFF" }
                Rectangle { anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 4; radius: 1; color: acc }
                Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 8; font.bold: true }
                Row { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Repeater { model: 3; delegate: Rectangle { width: 8; height: 4; radius: 1; color: "#88FFFFFF" } }
                }
            }

            // 2. Floating Full Bar
            Rectangle {
                visible: bid === "monolith"
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 10; height: 18; radius: 6; color: "#EC0B0B0F"; border.width: 1; border.color: "#24FFFFFF"
                Rectangle { anchors.left: parent.left; anchors.leftMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 4; radius: 2; color: acc }
                Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 8; font.bold: true }
                Row { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Repeater { model: 3; delegate: Rectangle { width: 8; height: 4; radius: 2; color: "#88FFFFFF" } }
                }
            }

            // 3. Bento 3 Pods
            Item {
                visible: bid === "matcha"
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                anchors.margins: 10; height: 20

                Rectangle {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    width: 62; height: 18; radius: 6; color: "#EE090C0A"; border.width: 1; border.color: "#24FFFFFF"
                    Row { anchors.centerIn: parent; spacing: 5
                        Rectangle { width: 10; height: 5; radius: 2; color: acc }
                        Rectangle { width: 8; height: 5; radius: 2; color: "#66FFFFFF" }
                        Rectangle { width: 8; height: 5; radius: 2; color: "#66FFFFFF" }
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 48; height: 18; radius: 6; color: "#EE090C0A"; border.width: 1; border.color: pickerWin.aTint(0.55)
                    Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 8; font.bold: true }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 58; height: 18; radius: 6; color: "#EE090C0A"; border.width: 1; border.color: "#24FFFFFF"
                    Row { anchors.centerIn: parent; spacing: 4
                        Repeater { model: 3; delegate: Rectangle { width: 9; height: 4; radius: 2; color: "#88FFFFFF" } }
                    }
                }
            }

            // 4. Left Vertical Side Rail
            Rectangle {
                visible: bid === "terracotta"
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                anchors.margins: 8; width: 24; radius: 6; color: "#F20A0807"; border.width: 1; border.color: "#24FFFFFF"
                Column { anchors.top: parent.top; anchors.topMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; spacing: 5
                    Rectangle { width: 10; height: 10; radius: 3; color: acc }
                    Rectangle { width: 10; height: 10; radius: 3; color: "#33FFFFFF" }
                }
                Column { anchors.centerIn: parent; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 8; font.bold: true }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 10; height: 1; color: acc }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowMM; color: acc; font.family: pickerWin.monoFont; font.pixelSize: 8; font.bold: true }
                }
                Column { anchors.bottom: parent.bottom; anchors.bottomMargin: 8; anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                    Rectangle { width: 10; height: 4; radius: 1; color: "#77FFFFFF" }
                    Rectangle { width: 10; height: 4; radius: 1; color: "#55FFFFFF" }
                }
            }

            // 5. Recessed Top Crown
            Rectangle {
                visible: bid === "saffron"
                anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width * 0.78; height: 18; radius: 6; color: "#F20B0A07"; border.width: 1; border.color: pickerWin.aTint(0.45)
                Rectangle { anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right; height: 4; color: "#F20B0A07" }
                Rectangle { anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 4; radius: 2; color: acc }
                Text { anchors.centerIn: parent; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 8; font.bold: true }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 4; radius: 2; color: "#77FFFFFF" }
            }
        }
    }

    // ═══════════════════════════════════════════════════════════════════
    // PREVIEW 2: LAUNCHER (Spotlight · Split · Grid)
    // ═══════════════════════════════════════════════════════════════════
    Component {
        id: launcherPreviewComp
        Item {
            readonly property string lid: (parent && parent.itemData && parent.itemData.id) ? parent.itemData.id : ""
            readonly property color acc: pickerWin.accentColor

            Image {
                anchors.fill: parent
                source: pickerWin.currentWallSrc
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(280, 175)
                opacity: 0.42
            }

            Rectangle { anchors.fill: parent; color: "#48040406" }

            // 1. Spotlight (single centered command column)
            Rectangle {
                visible: lid === "spotlight"
                anchors.centerIn: parent
                scale: 1.24
                width: 132; height: 108; radius: 7
                color: "#F408080B"; border.width: 1; border.color: "#22FFFFFF"
                Column {
                    anchors.fill: parent; anchors.margins: 9; spacing: 6
                    Rectangle { width: parent.width; height: 14; radius: 4; color: "#14FFFFFF"
                        Rectangle { anchors.left: parent.left; anchors.leftMargin: 5; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 3; radius: 1; color: acc }
                    }
                    Rectangle { width: parent.width; height: 14; radius: 3; color: "#1AFFFFFF"
                        Rectangle { anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 2; color: acc }
                        Rectangle { anchors.left: parent.left; anchors.leftMargin: 15; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 3; radius: 1; color: pickerWin.fgPrimary }
                    }
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: parent.width; height: 12; color: "transparent"
                            Rectangle { anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 2; color: "#36FFFFFF" }
                            Rectangle { anchors.left: parent.left; anchors.leftMargin: 15; anchors.verticalCenter: parent.verticalCenter; width: 42 + (index % 2) * 16; height: 3; radius: 1; color: "#55FFFFFF" }
                        }
                    }
                }
            }

            // 2. Split (list left + framed wallpaper cover right)
            Rectangle {
                visible: lid === "split"
                anchors.centerIn: parent
                scale: 1.24
                width: 168; height: 106; radius: 7
                color: "#F408080B"; border.width: 1; border.color: "#22FFFFFF"; clip: true
                Row {
                    anchors.fill: parent
                    Column {
                        width: 100; height: parent.height; padding: 8; spacing: 6
                        Rectangle { width: 84; height: 13; radius: 3; color: "#14FFFFFF"
                            Rectangle { anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 3; radius: 1; color: acc }
                        }
                        Rectangle { width: 84; height: 14; radius: 3; color: "#1AFFFFFF"
                            Rectangle { anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 3; radius: 1; color: pickerWin.fgPrimary }
                        }
                        Repeater {
                            model: 3
                            delegate: Rectangle { width: 84; height: 10; color: "transparent"
                                Rectangle { anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 3; radius: 1; color: "#48FFFFFF" }
                            }
                        }
                    }
                    Item {
                        width: 68; height: parent.height
                        Image { anchors.fill: parent; source: pickerWin.currentWallSrc; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; sourceSize: Qt.size(140, 140); opacity: 0.65 }
                        Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0.0; color: "#40040406" } GradientStop { position: 1.0; color: "#EE040406" } } }
                        Rectangle { anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; width: 1; color: "#18FFFFFF" }
                        Column { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8; spacing: 4
                            Rectangle { width: 14; height: 14; radius: 4; color: acc }
                            Rectangle { width: 38; height: 3; radius: 1; color: pickerWin.fgPrimary }
                            Rectangle { width: 28; height: 2; radius: 1; color: "#66FFFFFF" }
                        }
                    }
                }
            }

            // 3. Grid (4-column app icon grid)
            Rectangle {
                visible: lid === "grid"
                anchors.centerIn: parent
                scale: 1.24
                width: 164; height: 110; radius: 7
                color: "#F408080B"; border.width: 1; border.color: "#22FFFFFF"
                Column {
                    anchors.fill: parent; anchors.margins: 9; spacing: 8
                    Rectangle { width: parent.width; height: 14; radius: 4; color: "#14FFFFFF"
                        Rectangle { anchors.left: parent.left; anchors.leftMargin: 5; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 3; radius: 1; color: acc }
                    }
                    Grid {
                        columns: 4; spacing: 8; anchors.horizontalCenter: parent.horizontalCenter
                        Repeater {
                            model: 8
                            delegate: Rectangle {
                                required property int index
                                width: 28; height: 30; radius: 5
                                color: index === 0 ? "#1CFFFFFF" : "#0AFFFFFF"
                                border.width: index === 0 ? 1 : 0; border.color: acc
                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: 11; height: 11; radius: 3; color: index === 0 ? acc : "#55FFFFFF" }
                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 21; width: 16; height: 2; radius: 1; color: "#55FFFFFF" }
                            }
                        }
                    }
                }
            }
        }
    }

    // ═══════════════════════════════════════════════════════════════════
    // PREVIEW 3: LOCK SCREEN (8 Real Hyprlock Styles with Live Wallpaper)
    // ═══════════════════════════════════════════════════════════════════
    Component {
        id: lockPreviewComp
        Item {
            readonly property string kid: (parent && parent.itemData && parent.itemData.id) ? parent.itemData.id : ""
            readonly property color acc: pickerWin.accentColor

            Image {
                anchors.fill: parent
                source: pickerWin.currentWallSrc
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                sourceSize: Qt.size(280, 175)
                opacity: (kid === "atelier" || kid === "horizon") ? 0.8 : (kid === "monument" ? 0.45 : 0.24)
            }

            // Horizon
            Item {
                visible: kid === "horizon"; anchors.fill: parent
                Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0.0; color: "#14000000" } GradientStop { position: 1.0; color: "#88000000" } } }
                Column { anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 11; spacing: 4
                    Text { text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.uiFont; font.weight: Font.Medium; font.pixelSize: 20 }
                    Rectangle { width: 62; height: 9; radius: 4; color: "#CC07070A"; border.width: 1; border.color: "#28FFFFFF" }
                }
            }

            // Atelier
            Item {
                visible: kid === "atelier"; anchors.fill: parent
                Rectangle { anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.right: parent.right; width: parent.width * 0.42; color: "#F207070A"
                    Column { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Text { anchors.right: parent.right; text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: pickerWin.uiFont; font.weight: Font.Bold; font.pixelSize: 18 }
                        Text { anchors.right: parent.right; text: pickerWin.nowMM; color: acc; font.family: pickerWin.uiFont; font.weight: Font.Bold; font.pixelSize: 18 }
                        Rectangle { width: 46; height: 8; radius: 4; color: "#18FFFFFF" }
                    }
                }
            }

            // Gallery
            Item {
                visible: kid === "gallery"; anchors.fill: parent
                Column { anchors.centerIn: parent; spacing: 6
                    ClippingRectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 92; height: 52; radius: 5; border.width: 1; border.color: "#24FFFFFF"
                        Image { anchors.fill: parent; source: pickerWin.currentWallSrc; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; sourceSize: Qt.size(184, 104) }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 14; font.bold: true }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 8; radius: 4; color: "#18FFFFFF" }
                }
            }

            // Monument
            Item {
                visible: kid === "monument"; anchors.fill: parent
                Column { anchors.centerIn: parent; spacing: 4
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.uiFont; font.weight: Font.Bold; font.pixelSize: 28 }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 66; height: 9; radius: 4; color: "#D007070A"; border.width: 1; border.color: pickerWin.aTint(0.55) }
                }
            }

            // Editorial
            Item {
                visible: kid === "editorial"; anchors.fill: parent
                Row { anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    Rectangle { width: 2; height: 54; color: acc }
                    Column { spacing: 4
                        Text { text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 20; font.bold: true }
                        Text { text: pickerWin.nowDateShort; color: pickerWin.fgMuted; font.family: pickerWin.uiFont; font.pixelSize: 8 }
                        Rectangle { width: 64; height: 9; radius: 3; color: "#16FFFFFF" }
                    }
                }
            }

            // Medallion
            Item {
                visible: kid === "medallion"; anchors.fill: parent
                Column { anchors.centerIn: parent; spacing: 5
                    ClippingRectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 38; radius: 19; border.width: 2; border.color: acc
                        Image { anchors.fill: parent; source: pickerWin.currentWallSrc; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; sourceSize: Qt.size(96, 96) }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.uiFont; font.weight: Font.Medium; font.pixelSize: 16 }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 58; height: 8; radius: 4; color: "#18FFFFFF" }
                }
            }

            // Sumi
            Item {
                visible: kid === "sumi"; anchors.fill: parent
                Column { anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Text { text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 20; font.bold: true }
                    Rectangle { width: 66; height: 10; radius: 2; color: "#E807070A"; border.width: 1; border.color: pickerWin.aTint(0.6) }
                }
            }

            // Monolith
            Item {
                visible: kid === "monolith"; anchors.fill: parent
                Rectangle { anchors.centerIn: parent; width: 104; height: 74; radius: 8; color: "#F209090B"; border.width: 1; border.color: "#1EFFFFFF"
                    Column { anchors.centerIn: parent; spacing: 6
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 18; font.bold: true }
                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 66; height: 10; radius: 4; color: "#16FFFFFF"; border.width: 1; border.color: pickerWin.aTint(0.5) }
                    }
                }
            }
        }
    }

    // ═══════════════════════════════════════════════════════════════════
    // PREVIEW 4: CLOCK (Minimal · Editorial · Analog)
    // ═══════════════════════════════════════════════════════════════════
    Component {
        id: clockPreviewComp
        Item {
            readonly property string cid: (parent && parent.itemData && parent.itemData.id) ? parent.itemData.id : ""
            readonly property color acc: pickerWin.accentColor

            Rectangle { anchors.fill: parent; color: "#FF07070A" }

            // 1. Minimal
            Column {
                visible: cid === "minimal"
                anchors.centerIn: parent; spacing: 6
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowHH + ":" + pickerWin.nowMM; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 44; font.weight: Font.Light }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: pickerWin.nowDateShort; color: pickerWin.fgMuted; font.family: pickerWin.uiFont; font.pixelSize: 12 }
            }

            // 2. Editorial
            Row {
                visible: cid === "editorial"
                anchors.centerIn: parent; spacing: 18
                Column { spacing: -8
                    Text { text: pickerWin.nowHH; color: pickerWin.fgPrimary; font.family: pickerWin.monoFont; font.pixelSize: 42; font.bold: true }
                    Text { text: pickerWin.nowMM; color: acc; font.family: pickerWin.monoFont; font.pixelSize: 42; font.weight: Font.Light }
                }
                Rectangle { width: 1; height: 70; anchors.verticalCenter: parent.verticalCenter; color: "#20FFFFFF" }
                Column { anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Text { text: pickerWin.nowDateShort; color: pickerWin.fgPrimary; font.family: pickerWin.uiFont; font.pixelSize: 12; font.weight: Font.Medium }
                    Text { text: "24h"; color: pickerWin.fgMuted; font.family: pickerWin.monoFont; font.pixelSize: 10 }
                }
            }

            // 3. Analog
            Rectangle {
                visible: cid === "analog"
                anchors.centerIn: parent; width: 116; height: 116; radius: 58
                color: "#FF0D0D12"; border.width: 1; border.color: "#22FFFFFF"
                Repeater {
                    model: 12
                    delegate: Item {
                        required property int index
                        anchors.fill: parent; rotation: index * 30
                        Rectangle { anchors.top: parent.top; anchors.topMargin: 6; anchors.horizontalCenter: parent.horizontalCenter; width: (index % 3 === 0) ? 2 : 1; height: (index % 3 === 0) ? 8 : 4; color: (index % 3 === 0) ? pickerWin.fgPrimary : "#44FFFFFF" }
                    }
                }
                Rectangle { width: 2; height: 30; radius: 1; color: pickerWin.fgPrimary; x: 57; y: 32; transformOrigin: Item.Bottom; rotation: (pickerWin.sampleDate.getHours() % 12 + pickerWin.sampleDate.getMinutes() / 60) * 30 }
                Rectangle { width: 2; height: 42; radius: 1; color: pickerWin.fgPrimary; x: 57; y: 20; transformOrigin: Item.Bottom; rotation: pickerWin.sampleDate.getMinutes() * 6 }
                Rectangle { width: 1; height: 46; color: acc; x: 57; y: 16; transformOrigin: Item.Bottom; rotation: 210 }
                Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: acc }
            }
        }
    }

    // ═══════════════════════════════════════════════════════════════════
    // PREVIEW 5: POWER MENU (Palette · Grid · Strip)
    // ═══════════════════════════════════════════════════════════════════
    Component {
        id: powerPreviewComp
        Item {
            readonly property string pid: (parent && parent.itemData && parent.itemData.id) ? parent.itemData.id : ""
            readonly property color acc: pickerWin.accentColor

            Rectangle { anchors.fill: parent; color: "#FF07070A" }

            // 1. Palette
            Rectangle {
                visible: pid === "palette"
                anchors.centerIn: parent; scale: 1.24; width: 112; height: 108; radius: 7
                color: "#FF0E0E13"; border.width: 1; border.color: "#1EFFFFFF"
                Column {
                    anchors.fill: parent; anchors.margins: 8; spacing: 5
                    Repeater {
                        model: ["󰌾", "󰤄", "󰍃", "󰜉", "󰐥"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            width: parent.width; height: 14; radius: 3
                            color: index === 0 ? "#18FFFFFF" : "transparent"
                            Row { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 5; spacing: 7
                                Text { text: modelData; color: index === 0 ? acc : (index === 4 ? "#ef4444" : "#88FFFFFF"); font.family: pickerWin.monoFont; font.pixelSize: 9 }
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 42; height: 3; radius: 1; color: index === 0 ? pickerWin.fgPrimary : "#44FFFFFF" }
                            }
                        }
                    }
                }
            }

            // 2. Grid (3×2)
            Grid {
                visible: pid === "bento"
                anchors.centerIn: parent; scale: 1.24; columns: 3; spacing: 6
                Repeater {
                    model: ["󰌾", "󰤄", "󰒲", "󰍃", "󰜉", "󰐥"]
                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        width: 44; height: 38; radius: 6
                        color: index === 0 ? "#18FFFFFF" : "#FF111116"
                        border.width: index === 0 ? 1 : 0; border.color: acc
                        Text { anchors.centerIn: parent; text: modelData; color: index === 0 ? acc : (index === 5 ? "#ef4444" : "#AAFFFFFF"); font.family: pickerWin.monoFont; font.pixelSize: 13 }
                    }
                }
            }

            // 3. Strip (horizontal dock)
            Rectangle {
                visible: pid === "strip"
                anchors.centerIn: parent; scale: 1.18; width: 178; height: 42; radius: 8
                color: "#FF101015"; border.width: 1; border.color: "#1EFFFFFF"
                Row {
                    anchors.centerIn: parent; spacing: 6
                    Repeater {
                        model: ["󰌾", "󰤄", "󰒲", "󰍃", "󰜉", "󰐥"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            width: 22; height: 26; radius: 5
                            color: index === 0 ? "#1EFFFFFF" : "transparent"
                            Text { anchors.centerIn: parent; text: modelData; color: index === 0 ? acc : (index === 5 ? "#ef4444" : "#99FFFFFF"); font.family: pickerWin.monoFont; font.pixelSize: 11 }
                        }
                    }
                }
            }
        }
    }
}
