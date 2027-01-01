// Sizes, colours and speeds shared by every part of the shell.
// The palettes of "Waterline" and "Horizon". The starter says which one runs.
pragma Singleton

import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami

Singleton {
    id: theme

    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property bool horizon: Quickshell.env("WISOS_DESIGN") === "horizon"
    readonly property color mist: horizon ? "#f6f8fc" : "#eaf2ec"
    readonly property color ink: horizon ? "#131a2b" : "#0b3038"
    readonly property real hour: clock.hours + clock.minutes / 60
    // In Horizon the sun of the picture also lights the edges: gold when it is low.
    readonly property bool sunUp: hour > 6.25 && hour < 18.25
    readonly property real low: sunUp ? Math.max(0, 1 - Math.sin((hour - 6.25) / 12 * Math.PI) * 1.9) : 0
    // The surface, what is written on it, quieter words, and hollows in it.
    readonly property color water: horizon ? (dark ? "#f0121828" : "#f0f3f6fb") : dark ? "#0d3138" : mist
    // The same without glass, for drawings that do the mixing themselves.
    readonly property color plain: horizon ? (dark ? "#161d2e" : mist) : water
    readonly property color text: dark ? mist : ink
    readonly property color soft: horizon ? (dark ? "#a9b6cc" : "#4f5b73") : dark ? "#9dbdb7" : "#4b6b6c"
    readonly property color dip: horizon ? (dark ? "#24ffffff" : "#1a142646") : dark ? "#17444b" : "#d5e3da"
    readonly property color accent: horizon ? (dark ? "#7fc0ff" : "#0b6bcb") : dark ? "#3fb8a6" : "#0f766e"
    // Only for "now" and for what the keyboard is on.
    readonly property color sun: dark ? "#ffc061" : "#f6a93b"
    readonly property color glass: water
    readonly property color edge: horizon ? (sunUp ? Qt.rgba(1, 0.98 - 0.35 * low, 0.94 - 0.65 * low, 0.75) : "#59a9c4ff") : dark ? "#2a5960" : "#c5d6cc"
    readonly property int radius: 22
    readonly property int line: 48
    // Made for people who see badly. Without the package Qt takes the usual letters.
    readonly property string letters: horizon && own.status === FontLoader.Ready ? own.name : "Atkinson Hyperlegible"
    // KDE's own setting: 0 means that the user wants no motion.
    readonly property bool moves: Kirigami.Units.longDuration > 1
    readonly property int quick: moves ? 120 : 0

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    FontLoader {
        id: own

        source: theme.horizon ? "fonts/bricolage.ttf" : ""
    }
}
