// Sizes, colours and speeds shared by every part of the shell.
pragma Singleton

import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami

Singleton {
    // Placeholder colours until the founder's palette arrives.
    readonly property color accent: "#3aa0ff"
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property color glass: dark ? Qt.rgba(0.08, 0.1, 0.16, 0.72) : Qt.rgba(1, 1, 1, 0.62)
    readonly property color edge: dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.8)
    readonly property color text: dark ? "#f4f6fb" : "#141821"
    readonly property int radius: 22
    // KDE's own setting: 0 means that the user wants no motion.
    readonly property bool moves: Kirigami.Units.longDuration > 1
    readonly property int quick: moves ? 120 : 0
}
