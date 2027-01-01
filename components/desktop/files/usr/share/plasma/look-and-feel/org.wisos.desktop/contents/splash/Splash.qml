import QtQuick
import "file:///usr/share/wisos/start"

// While the desktop loads after signing in. KDE counts the stages up to 6. At the
// end the line sinks to where Waterline keeps it, and the desktop is there.
Water {
    id: root

    property int stage: 0
    readonly property bool ending: stage >= 5

    line: ending ? height - 48 : Math.floor(height / 2 + 30)
    shown: ending ? 0 : 1

    Behavior on line {
        enabled: root.ending

        NumberAnimation {
            duration: 450
            easing.type: Easing.InOutCubic
        }
    }
    Behavior on shown {
        NumberAnimation {
            duration: 250
        }
    }
}
