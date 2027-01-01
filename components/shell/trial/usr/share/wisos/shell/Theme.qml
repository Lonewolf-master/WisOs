// Sizes, colours and speeds shared by every part of the shell.
// The palette is that of "Waterline": docs/architecture/shell/classic/DESIGN.md
pragma Singleton

import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami

Singleton {
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property color mist: "#eaf2ec"
    readonly property color ink: "#0b3038"
    // The surface, what is written on it, quieter words, and hollows in it.
    readonly property color water: dark ? "#0d3138" : mist
    readonly property color text: dark ? mist : ink
    readonly property color soft: dark ? "#9dbdb7" : "#4b6b6c"
    readonly property color dip: dark ? "#17444b" : "#d5e3da"
    readonly property color accent: dark ? "#3fb8a6" : "#0f766e"
    // Only for "now" and for what the keyboard is on.
    readonly property color sun: dark ? "#ffc061" : "#f6a93b"
    readonly property color glass: water
    readonly property color edge: dark ? "#2a5960" : "#c5d6cc"
    readonly property int radius: 22
    readonly property int line: 48
    // Made for people who see badly. Without the package Qt takes the usual letters.
    readonly property string letters: "Atkinson Hyperlegible"
    // KDE's own setting: 0 means that the user wants no motion.
    readonly property bool moves: Kirigami.Units.longDuration > 1
    readonly property int quick: moves ? 120 : 0
}
