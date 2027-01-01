import QtQuick

// A thin line between the parts of a menu.
Item {
    width: parent?.width ?? 0
    height: 9

    Rectangle {
        y: 4
        width: parent.width
        height: 1
        color: Theme.edge
    }
}
