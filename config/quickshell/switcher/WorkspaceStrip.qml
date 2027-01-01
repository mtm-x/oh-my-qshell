import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick

// Workspaces as the main element: number, then one icon per app.
// Dots under an icon = its open windows. Click cycles through them.
Row {
    id: strip

    required property var bar
    property int radius: 7
    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 0
    // Only changes when the current workspace is empty, so icons are not rebuilt on every switch
    readonly property int emptyWs: {
        if (activeWs <= 0) return 0;
        var wins = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        for (var i = 0; i < wins.length; i++)
            if (wins[i] && wins[i].workspace && wins[i].workspace.id === activeWs) return 0;
        return activeWs;
    }

    spacing: 4

    function winClass(w) {
        if (w.wayland && w.wayland.appId) return w.wayland.appId;
        var o = w.lastIpcObject || {};
        return o.class || o.initialClass || "";
    }

    function buildGroups() {
        var wins = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        var byWs = {};
        if (emptyWs > 0) byWs[emptyWs] = { ws: emptyWs, apps: [] };
        for (var i = 0; i < wins.length; i++) {
            var w = wins[i];
            if (!w || !w.workspace || w.workspace.id <= 0) continue;
            var id = w.workspace.id;
            if (!byWs[id]) byWs[id] = { ws: id, apps: [] };
            var cls = winClass(w);
            var key = /kitty/i.test(cls) ? "kitty" : cls.toLowerCase();
            var app = null;
            for (var j = 0; j < byWs[id].apps.length; j++)
                if (byWs[id].apps[j].key === key) app = byWs[id].apps[j];
            if (!app) {
                app = { key: key, cls: cls, wins: [] };
                byWs[id].apps.push(app);
            }
            app.wins.push(w);
        }
        return Object.keys(byWs).map(Number).sort(function(a, b) { return a - b; }).map(function(k) { return byWs[k]; });
    }

    Repeater {
        model: strip.buildGroups()

        delegate: Rectangle {
            id: group
            required property var modelData
            readonly property bool current: modelData.ws === strip.activeWs

            width: groupRow.implicitWidth + 14
            height: 26
            radius: strip.radius
            color: current ? "#1CFFFFFF" : (wsMa.containsMouse ? "#0FFFFFFF" : "transparent")
            Behavior on color { ColorAnimation { duration: Motion.fast } }

            MouseArea {
                id: wsMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: strip.bar.execSh("hyprctl eval \"hl.dispatch(hl.dsp.focus({ workspace = '" + group.modelData.ws + "' }))\"")
            }

            Row {
                id: groupRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(group.modelData.ws)
                    color: group.current ? strip.bar.accentColor : strip.bar.fgPrimary
                    opacity: group.current ? 1.0 : 0.75
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 14
                    font.bold: true
                }

                Repeater {
                    model: group.modelData.apps

                    delegate: Row {
                        id: app
                        required property var modelData
                        readonly property var wins: modelData.wins
                        readonly property int focusIdx: {
                            if (!group.current) return -1;
                            for (var i = 0; i < wins.length; i++)
                                if (wins[i] && wins[i].activated) return i;
                            return -1;
                        }
                        readonly property string ico: strip.bar.resolveIcon(modelData.cls)
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                        spacing: 6

                        Item {
                            width: 22
                            height: 26

                            IconImage {
                                id: img
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -2
                                visible: app.ico !== ""
                                source: app.ico
                                implicitSize: 17
                                mipmap: true
                                opacity: group.current || appMa.containsMouse ? 1.0 : 0.7
                            }

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -2
                                visible: app.ico === ""
                                text: app.modelData.cls ? app.modelData.cls.charAt(0).toUpperCase() : "•"
                                color: strip.bar.fgPrimary
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.bold: true
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                spacing: 2
                                visible: app.wins.length > 1 || app.focusIdx >= 0

                                Repeater {
                                    model: Math.min(5, app.wins.length)
                                    delegate: Rectangle {
                                        required property int index
                                        width: 3
                                        height: 3
                                        radius: 1.5
                                        color: index === app.focusIdx ? strip.bar.accentColor : "#70FFFFFF"
                                    }
                                }
                            }

                            // Left: focus, then cycle · Middle: close · Right: fullscreen
                            MouseArea {
                                id: appMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(ev) {
                                    var n = app.wins.length;
                                    if (ev.button === Qt.LeftButton) {
                                        strip.bar.focusWindow(app.wins[(app.focusIdx + 1) % n].address);
                                        return;
                                    }
                                    var w = app.focusIdx >= 0 ? app.wins[app.focusIdx] : app.wins[0];
                                    if (ev.button === Qt.RightButton) strip.bar.fullscreenWindow(w.address);
                                    // Never guess which window to close
                                    else if (n === 1 || app.focusIdx >= 0) strip.bar.closeWindow(w.address);
                                }
                            }
                        }

                        // A terminal icon says nothing, so name the focused one
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: app.modelData.key === "kitty" && app.focusIdx >= 0 && text !== ""
                            width: Math.min(implicitWidth, 150)
                            text: app.focusIdx >= 0 ? (app.wins[app.focusIdx].title || "") : ""
                            textFormat: Text.PlainText
                            color: strip.bar.fgPrimary
                            font.family: "Inter"
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
