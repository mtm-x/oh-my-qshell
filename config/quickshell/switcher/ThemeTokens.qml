import QtQuick

QtObject {
    id: tok

    property string themeId: "sumi-ink"
    property color themeSurfaceBg: "#07070a"
    property color accentColor: "#dc2626"
    property color fgOnAccent: "#ffffff"

    readonly property bool isSumi: themeId === "sumi-ink"

    // Subtle 8% active-theme pigment blended into pitch-black OLED glass
    function blendSurface(alpha, lift) {
        var r = Math.min(1.0, 0.022 + lift + themeSurfaceBg.r * 0.14);
        var g = Math.min(1.0, 0.022 + lift + themeSurfaceBg.g * 0.14);
        var b = Math.min(1.0, 0.028 + lift + themeSurfaceBg.b * 0.14);
        return Qt.rgba(r, g, b, alpha);
    }

    // Surfaces & scrims
    readonly property color scrimBg: "#A2040406"
    readonly property color surfaceGlass: blendSurface(0.92, 0.0)
    readonly property color surfaceModal: blendSurface(0.88, 0.0)
    readonly property color surfaceElevated: blendSurface(0.96, 0.025)
    readonly property color surfaceInput: "#10FFFFFF"
    readonly property color rowHover: "#0AFFFFFF"
    readonly property color rowSelected: "#14FFFFFF"
    readonly property color hairline: "#16FFFFFF"
    readonly property color hairlineStrong: "#24FFFFFF"

    // Unified warm editorial ink scale (zero cold Tailwind zinc clash)
    readonly property color fgPrimary: "#f4f1ea"
    readonly property color fgSecondary: "#b4aea4"
    readonly property color fgMuted: "#7c766d"
    readonly property color fgDim: "#524e48"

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
