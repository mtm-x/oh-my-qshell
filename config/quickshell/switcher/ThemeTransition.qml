import Quickshell
import Quickshell.Wayland
import QtQuick

Item {
    id: tx

    // Fast matte crossfade veil so bar/Hyprland/wallpaper swaps settle cleanly without a 1.4s blackout
    property string style: "curtain-fade"
    property string mark: ""
    property string themeName: ""
    property color accentColor: "#dc2626"
    property color veilColor: "#FF040406"
    property color textColor: "#f4f1ea"

    signal peakReached()
    signal finished()

    property real progress: 0.0
    property bool animStarted: false

    readonly property real enterT: Math.max(0.0, Math.min(1.0, progress))
    readonly property real exitT: Math.max(0.0, Math.min(1.0, progress - 1.0))

    function tryStart() {
        if (!tx.animStarted) {
            tx.animStarted = true;
            masterAnim.start();
        }
    }

    Timer {
        interval: 24
        running: !tx.animStarted
        repeat: false
        onTriggered: tx.tryStart()
    }

    SequentialAnimation {
        id: masterAnim

        NumberAnimation {
            target: tx
            property: "progress"
            from: 0.0
            to: 1.0
            duration: 110
            easing.type: Easing.OutCubic
        }

        PauseAnimation { duration: 30 }

        ScriptAction { script: tx.peakReached() }

        PauseAnimation { duration: 100 }

        NumberAnimation {
            target: tx
            property: "progress"
            from: 1.0
            to: 2.0
            duration: 180
            easing.type: Easing.InOutCubic
        }

        ScriptAction { script: tx.finished() }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: txWin
                required property var modelData
                screen: modelData

                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "quickshell-transition"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                mask: Region {}

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                Item {
                    id: stage
                    anchors.fill: parent
                    onWidthChanged: if (width > 0 && height > 0) tx.tryStart()
                    onHeightChanged: if (width > 0 && height > 0) tx.tryStart()

                    Rectangle {
                        anchors.fill: parent
                        visible: stage.width > 0
                        color: tx.veilColor
                        opacity: tx.enterT * (1.0 - tx.exitT)
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: tx.accentColor
                        opacity: tx.enterT * (1.0 - tx.exitT) * 0.85
                    }
                }
            }
        }
    }
}
