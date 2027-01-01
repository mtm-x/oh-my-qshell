import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: tm

    property string themeId: "sumi-ink"
    property var tokens: null
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"
    property color bgColor: "#F2040406"
    property color borderColor: "#1AFFFFFF"
    property int panelRadius: 10
    property int topMargin: 46
    property bool isSideBar: false

    property bool open: false
    property var activeItem: null
    property var currentMenu: null
    property var menuStack: []
    property var titleStack: []
    property int anchorX: 1600
    property int anchorY: 0

    readonly property bool isSumi: themeId === "sumi-ink"
    readonly property int cardRadius: tokens ? tokens.radiusCard : (isSumi ? 4 : 10)
    readonly property int rowRadius: tokens ? tokens.radiusControl : (isSumi ? 3 : 6)

    readonly property color surfaceBg: tokens ? tokens.surfaceGlass : "#F0050507"
    readonly property color hairline: tokens ? tokens.hairline : "#16FFFFFF"
    readonly property color textPrimary: tokens ? tokens.fgPrimary : "#f4f1ea"
    readonly property color textMuted: tokens ? tokens.fgMuted : "#7c766d"
    readonly property color rowHover: tokens ? tokens.rowHover : "#0AFFFFFF"

    function openFor(item, xPos, yPos) {
        if (!item) return;
        if (tm.open && tm.activeItem === item) {
            tm.close();
            return;
        }
        tm.activeItem = item;
        tm.menuStack = [];
        tm.titleStack = [];
        tm.currentMenu = item.hasMenu ? item.menu : null;
        tm.anchorX = xPos || 0;
        tm.anchorY = (yPos !== undefined && yPos > 0) ? yPos : 0;
        tm.open = true;
    }

    function close() {
        tm.open = false;
        tm.currentMenu = null;
        tm.menuStack = [];
        tm.titleStack = [];
        tm.activeItem = null;
    }

    function cleanLabel(txt) {
        if (!txt) return "";
        return String(txt).replace(/&&/g, "\u0001").replace(/&/g, "").replace(/\u0001/g, "&").trim();
    }

    function isQuitAction(txt) {
        var s = cleanLabel(txt).toLowerCase();
        return s === "quit" || s === "exit" || s.indexOf("quit ") === 0 || s.indexOf("exit ") === 0 || s.indexOf("close ") === 0;
    }

    function itemDisplayTitle() {
        if (!tm.activeItem) return "";
        var t = (tm.activeItem.title || tm.activeItem.tooltipTitle || tm.activeItem.id || "").trim();
        if (!t) return "App";
        return t.charAt(0).toUpperCase() + t.slice(1);
    }

    function fallbackQuit() {
        if (!tm.activeItem) return;
        var raw = (tm.activeItem.id || tm.activeItem.title || "").trim().toLowerCase();
        var safe = raw.replace(/[^a-z0-9._-]/g, "");
        if (safe.length >= 2) {
            quitProc.running = false;
            quitProc.command = ["pkill", "-TERM", "-i", "-x", safe];
            quitProc.running = true;
        }
        tm.close();
    }

    Process {
        id: quitProc
        running: false
    }

    LazyLoader {
        active: tm.open

        PanelWindow {
            id: menuWin
            WlrLayershell.namespace: "quickshell-tray-menu"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            QsMenuOpener {
                id: opener
                menu: tm.currentMenu
            }

            readonly property var rawChildren: (opener.children && opener.children.values) ? opener.children.values : []

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: tm.close()
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: tm.close()
            }

            Rectangle {
                id: menuCard
                readonly property int cardW: 232
                readonly property int cardH: Math.min(menuCol.implicitHeight + 14, menuWin.height - 28)
                readonly property bool sideAnchor: tm.isSideBar || (tm.anchorX > 0 && tm.anchorX < 80)
                x: sideAnchor
                    ? Math.max(54, tm.anchorX + 10)
                    : Math.max(10, Math.min(menuWin.width - cardW - 10, tm.anchorX - Math.round(cardW / 2)))
                y: sideAnchor
                    ? Math.max(12, Math.min(menuWin.height - cardH - 12, (tm.anchorY > 0 ? tm.anchorY : menuWin.height - cardH - 20) - Math.round(cardH / 2)))
                    : tm.topMargin
                width: cardW
                height: cardH
                radius: tm.cardRadius
                color: tm.surfaceBg
                border.width: 1
                border.color: tm.hairline

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                opacity: 0
                scale: 0.96
                transformOrigin: sideAnchor ? Item.Left : Item.Top
                Component.onCompleted: {
                    opacity = 1;
                    scale = 1.0;
                }
                Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Motion.mid; easing.type: Easing.OutCubic } }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 6
                    contentWidth: width
                    contentHeight: menuCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: menuCol
                        width: parent.width
                        spacing: 1

                        Rectangle {
                            width: parent.width
                            height: 28
                            radius: tm.rowRadius
                            color: (tm.menuStack.length > 0 && hdrMa.containsMouse) ? tm.rowHover : "transparent"

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 7

                                Text {
                                    visible: tm.menuStack.length > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "‹"
                                    color: tm.accentColor
                                    font.family: "Inter"
                                    font.pixelSize: 14
                                    font.bold: true
                                }

                                IconImage {
                                    visible: tm.menuStack.length === 0 && status === Image.Ready
                                    anchors.verticalCenter: parent.verticalCenter
                                    source: (tm.activeItem && tm.activeItem.icon) ? tm.activeItem.icon : ""
                                    implicitSize: 14
                                    mipmap: true
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 28
                                    text: tm.menuStack.length > 0
                                        ? tm.titleStack[tm.titleStack.length - 1]
                                        : tm.itemDisplayTitle()
                                    color: tm.menuStack.length > 0 ? tm.textPrimary : tm.textMuted
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: hdrMa
                                anchors.fill: parent
                                enabled: tm.menuStack.length > 0
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    var prevStack = tm.menuStack.slice(0, tm.menuStack.length - 1);
                                    var prevTitles = tm.titleStack.slice(0, tm.titleStack.length - 1);
                                    var target = tm.menuStack[tm.menuStack.length - 1];
                                    tm.menuStack = prevStack;
                                    tm.titleStack = prevTitles;
                                    tm.currentMenu = target;
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width - 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 1
                            color: "#14FFFFFF"
                        }

                        Repeater {
                            model: menuWin.rawChildren

                            delegate: Item {
                                id: entryDelegate
                                required property var modelData
                                readonly property var entry: modelData
                                readonly property bool isSep: entry ? entry.isSeparator : false
                                readonly property bool isEnabled: entry ? entry.enabled : false
                                readonly property bool hasSub: entry ? entry.hasChildren : false
                                readonly property string labelText: entry ? tm.cleanLabel(entry.text) : ""
                                readonly property bool isQuit: tm.isQuitAction(labelText)
                                readonly property bool isChecked: entry && entry.buttonType !== QsMenuButtonType.None && entry.checkState === Qt.Checked

                                visible: entry !== null && (isSep || labelText !== "")
                                width: menuCol.width
                                height: visible ? (isSep ? 9 : 29) : 0

                                Rectangle {
                                    visible: entryDelegate.isSep
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    height: 1
                                    color: "#14FFFFFF"
                                }

                                Rectangle {
                                    visible: !entryDelegate.isSep
                                    anchors.fill: parent
                                    radius: tm.rowRadius
                                    color: {
                                        if (!entryDelegate.isEnabled) return "transparent";
                                        if (entryMa.containsMouse)
                                            return entryDelegate.isQuit ? "#28ef4444" : tm.rowHover;
                                        return "transparent";
                                    }

                                    // Surgical 2px left accent bar on hover
                                    Rectangle {
                                        visible: entryDelegate.isEnabled && entryMa.containsMouse
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 5
                                        anchors.bottomMargin: 5
                                        width: 2
                                        radius: 1
                                        color: entryDelegate.isQuit ? "#ef4444" : tm.accentColor
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 9
                                        spacing: 8

                                        Text {
                                            visible: entryDelegate.entry && entryDelegate.entry.buttonType !== QsMenuButtonType.None
                                            Layout.preferredWidth: 12
                                            text: entryDelegate.isChecked
                                                ? (entryDelegate.entry.buttonType === QsMenuButtonType.RadioButton ? "•" : "✓")
                                                : ""
                                            color: tm.accentColor
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.bold: true
                                            horizontalAlignment: Text.AlignHCenter
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: entryDelegate.labelText
                                            color: {
                                                if (!entryDelegate.isEnabled) return "#52525b";
                                                if (entryDelegate.isQuit && entryMa.containsMouse) return "#fca5a5";
                                                if (entryDelegate.isQuit) return "#e89292";
                                                return tm.textPrimary;
                                            }
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: entryDelegate.isQuit ? Font.Medium : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: entryDelegate.hasSub
                                            text: "›"
                                            color: tm.textMuted
                                            font.family: "Inter"
                                            font.pixelSize: 14
                                        }
                                    }

                                    MouseArea {
                                        id: entryMa
                                        anchors.fill: parent
                                        enabled: entryDelegate.isEnabled
                                        hoverEnabled: true
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (!entryDelegate.entry || !entryDelegate.isEnabled) return;
                                            if (entryDelegate.hasSub) {
                                                var nextStack = tm.menuStack.slice();
                                                nextStack.push(tm.currentMenu);
                                                var nextTitles = tm.titleStack.slice();
                                                nextTitles.push(entryDelegate.labelText);
                                                tm.menuStack = nextStack;
                                                tm.titleStack = nextTitles;
                                                tm.currentMenu = entryDelegate.entry;
                                            } else {
                                                entryDelegate.entry.triggered();
                                                tm.close();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            visible: menuWin.rawChildren.length === 0
                            width: parent.width
                            spacing: 1

                            Rectangle {
                                width: parent.width
                                height: 29
                                radius: tm.rowRadius
                                color: openFallbackMa.containsMouse ? tm.rowHover : "transparent"

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    text: "Open " + tm.itemDisplayTitle()
                                    color: tm.textPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                }

                                MouseArea {
                                    id: openFallbackMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (tm.activeItem) tm.activeItem.activate();
                                        tm.close();
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 29
                                radius: tm.rowRadius
                                color: quitFallbackMa.containsMouse ? "#28ef4444" : "transparent"

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    text: "Quit " + tm.itemDisplayTitle()
                                    color: quitFallbackMa.containsMouse ? "#fca5a5" : "#e89292"
                                    font.family: "Inter"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: quitFallbackMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: tm.fallbackQuit()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
