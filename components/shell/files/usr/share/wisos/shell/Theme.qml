// Sizes, colours and speeds shared by every part of the shell.
// The palettes of "Waterline" and "Horizon". The starter says which one runs.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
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
    readonly property color water: horizon ? (dark ? "#161d2e" : mist) : dark ? "#0d3138" : mist
    readonly property color text: dark ? mist : ink
    readonly property color soft: horizon ? (dark ? "#a9b6cc" : "#4f5b73") : dark ? "#9dbdb7" : "#4b6b6c"
    readonly property color dip: horizon ? (dark ? "#24ffffff" : "#1a142646") : dark ? "#17444b" : "#d5e3da"
    // What the user chose in Settings; KDE's own file, so its programs hear of it, too.
    readonly property var chosen: {
        const part = /^\[WisOs\]$([^[]*)/m.exec(look.text())?.[1] ?? "";
        return {
            accent: /^Accent=(\w+)$/m.exec(part)?.[1] ?? "",
            auto: /^Look=auto$/m.test(part),
            clear: Number(/^Clear=([\d.]+)$/m.exec(part)?.[1] ?? 0)
        };
    }
    // The sounds of the system, as chosen in Settings.
    readonly property bool sounds: !/^Enable=false$/m.test(/^\[Sounds\]$([^[]*)/m.exec(look.text())?.[1] ?? "")
    // Each: on a light surface, on a dark one.
    readonly property var accents: ({
            blue: ["#0b62bb", "#7fc0ff"],
            violet: ["#6d3fc4", "#bba6ff"],
            rose: ["#b3265e", "#ff9dbb"],
            orange: ["#9a4600", "#ffb070"],
            green: ["#256f2a", "#86d47f"],
            grey: ["#4a5560", "#b8c4cc"]
        })
    readonly property color accent: accents[chosen.accent]?.[dark ? 1 : 0] ?? (horizon ? (dark ? "#7fc0ff" : "#0b6bcb") : dark ? "#3fb8a6" : "#0f766e")
    // For the bar, the Island and the Dock. At most a quarter clear, or words on it get hard to read.
    readonly property color glass: Qt.alpha(water, 1 - Math.min(0.25, Math.max(0, chosen.clear)))
    // Only for "now" and for what the keyboard is on.
    readonly property color sun: dark ? "#ffc061" : "#f6a93b"
    readonly property color edge: horizon ? (sunUp ? Qt.rgba(1, 0.98 - 0.35 * low, 0.94 - 0.65 * low, 0.75) : "#59a9c4ff") : dark ? "#2a5960" : "#c5d6cc"
    readonly property int radius: 22
    readonly property int line: 48
    // Made for people who see badly. Without the package Qt takes the usual letters.
    readonly property string letters: horizon && own.status === FontLoader.Ready ? own.name : "Atkinson Hyperlegible"
    // KDE's own setting: 0 means that the user wants no motion.
    readonly property bool moves: Kirigami.Units.longDuration > 1
    // Without a graphics card large moving things take the whole processor.
    readonly property bool strong: moves && Quickshell.env("QT_QUICK_BACKEND") !== "software"
    readonly property int quick: moves ? 120 : 0

    FileView {
        id: look

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/kdeglobals`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    FontLoader {
        id: own

        source: theme.horizon ? "fonts/bricolage.ttf" : ""
    }
}
