import QtQuick

// A level from 0 to 1 with its words above it.
Item {
    id: slider

    property string text: ""
    property bool there: true
    property real level: 0
    signal moved(real to)

    width: 308
    height: 46
    opacity: there ? 1 : 0.4
    Accessible.role: Accessible.Slider
    Accessible.name: text
    Accessible.onIncreaseAction: moved(level + 0.05)
    Accessible.onDecreaseAction: moved(level - 0.05)

    Text {
        text: slider.text
        color: Theme.text
        font.pixelSize: 12
    }

    Rectangle {
        y: 28
        width: parent.width
        height: 8
        radius: 4
        color: Theme.dark ? "#3a4150" : "#d4d9e4"

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, slider.level))
            height: parent.height
            radius: 4
            color: Theme.accent
        }
    }

    MouseArea {
        y: 18
        width: parent.width
        height: 28
        enabled: slider.there
        onPressed: mouse => slider.moved(mouse.x / width)
        onPositionChanged: mouse => slider.moved(mouse.x / width)
    }
}
