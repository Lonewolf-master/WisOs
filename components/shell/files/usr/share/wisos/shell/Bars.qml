import QtQuick

// Five soft bars that rise and fall: for a voice, which they follow, and for music.
Row {
    id: bars

    property color glow: Theme.accent
    // How loud it is, from 0 to 1, the newest last.
    property var levels: []

    height: 20
    spacing: 3

    Repeater {
        model: 5

        Rectangle {
            required property int index

            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: 4 + 16 * Math.max(0, Math.min(1, bars.levels[bars.levels.length - 5 + index] ?? 0))
            radius: 1.5
            color: bars.glow
            antialiasing: true

            Behavior on height {
                enabled: Theme.moves

                NumberAnimation {
                    duration: 90
                    easing.type: Easing.OutSine
                }
            }
        }
    }
}
