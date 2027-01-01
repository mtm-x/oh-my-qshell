import QtQuick

QtObject {
    id: tok

    property string themeId: "sumi-ink"
    property color themeSurfaceBg: "#07070a"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"

    readonly property bool isSumi: themeId === "sumi-ink"

    // Surfaces & scrims: pitch black in every theme; only the accent changes
    readonly property color scrimBg: "#A2040406"
    readonly property color surfaceGlass: "#000000"
    readonly property color surfaceModal: "#000000"
    readonly property color surfaceElevated: "#0c0c0c"
    readonly property color surfaceWindow: "#000000"
    readonly property color surfaceInput: "#10FFFFFF"
    readonly property color rowHover: "#0AFFFFFF"
    readonly property color rowSelected: "#14FFFFFF"
    readonly property color hairline: "#20FFFFFF"
    readonly property color hairlineStrong: "#24FFFFFF"

    // Unified warm editorial ink scale (zero cold Tailwind zinc clash)
    readonly property color fgPrimary: "#f4f1ea"
    readonly property color fgSecondary: "#b4aea4"
    readonly property color fgMuted: "#989186"
    readonly property color fgDim: "#7c766d"

    // Unified semantic palette
    readonly property color danger: "#dc2626"
    readonly property color dangerBg: "#24dc2626"
    readonly property color warning: "#d97706"
    readonly property color success: "#22c55e"

    // Unified architectural radius ladder
    readonly property int radiusCard: isSumi ? 4 : 10
    readonly property int radiusControl: isSumi ? 3 : 6
    readonly property int radiusPill: isSumi ? 2 : 4

    // Typography
    readonly property string fontUi: "Inter"
    readonly property string fontMono: "JetBrainsMono Nerd Font"
    readonly property string fontIcon: "JetBrainsMono Nerd Font"
}
