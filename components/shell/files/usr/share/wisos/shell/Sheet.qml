import QtQuick

// A panel that comes up above Horizon's Dock.
Rectangle {
    id: sheet

    property bool up: false
    // Where the Dock begins.
    property real floor: 0

    y: floor - height - 14 + (up ? 0 : 50)
    visible: opacity > 0.01
    opacity: up ? 1 : 0
    scale: up ? 1 : 0.95
    transformOrigin: Item.Bottom
    radius: 28
    color: Theme.water
    border.color: Theme.edge
    border.width: 1

    Behavior on y {
        enabled: Theme.moves

        NumberAnimation {
            duration: 320
            easing.type: Easing.OutCubic
        }
    }
    Behavior on scale {
        enabled: Theme.moves

        NumberAnimation {
            duration: 320
            easing.type: Easing.OutCubic
        }
    }
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.moves ? 160 : 0
        }
    }

    // Clicks beside a button do not close it.
    MouseArea {
        anchors.fill: parent
    }
}
