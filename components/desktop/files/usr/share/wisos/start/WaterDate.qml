import QtQuick

// The day as a large number, a line, and beside it what day and time it is. It gets
// smaller on a low screen, so that it never touches the W below it.
Item {
    id: date

    property real line: 0
    readonly property real room: Math.max(0.45, Math.min(1.2, (line - 190) / 150))

    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(8, line - 190 - height)
    width: all.width * room
    height: all.height * room

    Timer {
        id: clock

        property date now: new Date()

        interval: 2000
        repeat: true
        running: true
        onTriggered: now = new Date()
    }

    Row {
        id: all

        spacing: 24
        scale: date.room
        transformOrigin: Item.TopLeft

        WaterWords {
            height: side.height
            verticalAlignment: Text.AlignVCenter
            text: clock.now.getDate()
            font.pixelSize: 150
            font.bold: true
            font.letterSpacing: -7
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 5
            height: 112
            radius: 2.5
            color: "#3fb8a6"
        }

        Column {
            id: side

            WaterWords {
                text: clock.now.toLocaleDateString(Qt.locale(), "dddd")
                font.pixelSize: 42
                font.bold: true
            }

            WaterWords {
                text: clock.now.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                font.pixelSize: 23
            }

            WaterWords {
                text: clock.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                font.pixelSize: 38
                font.bold: true
            }
        }
    }
}
