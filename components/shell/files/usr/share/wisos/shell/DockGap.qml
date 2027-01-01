import QtQuick

Item {
    width: 17
    height: parent?.height ?? 0

    Rectangle {
        anchors.centerIn: parent
        width: 1
        height: 36
        color: Theme.dip
    }
}
