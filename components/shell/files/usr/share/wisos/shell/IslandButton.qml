import QtQuick

Rectangle {
    id: button

    property alias text: label.text
    signal used

    width: Math.max(84, label.implicitWidth + 28)
    height: 32
    radius: 16
    opacity: enabled ? 1 : 0.4
    color: area.pressed ? Theme.accent : "#262b36"
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: used()

    Text {
        id: label

        anchors.centerIn: parent
        color: "white"
        font.pixelSize: 13
    }

    MouseArea {
        id: area

        anchors.fill: parent
        onClicked: button.used()
    }
}
