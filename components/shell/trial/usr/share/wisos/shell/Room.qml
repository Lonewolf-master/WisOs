import QtQuick

// What stands inside a risen place. It is cut off at the water, so it seems to
// come up with it.
Item {
    id: room

    required property var swell
    property bool up: false

    x: swell.x
    y: parent.height - Theme.line - height
    width: swell.w
    height: Math.max(0, swell.h)
    clip: true
    visible: opacity > 0.01
    opacity: up ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.moves ? 160 : 0
        }
    }

    // Clicks beside a button do not close it.
    MouseArea {
        anchors.fill: parent
        z: -1
    }
}
