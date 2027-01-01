pragma Singleton
import Quickshell

// The only three animation speeds in the shell (ms). Change them here.
Singleton {
    readonly property int fast: 100   // hover, colour, press
    readonly property int mid: 150    // panels and cards appearing
    readonly property int slow: 230   // large moves and resizes
}
