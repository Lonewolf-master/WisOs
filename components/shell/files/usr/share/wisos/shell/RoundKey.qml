import QtQuick

Rectangle {
    id: key

    required property string name
    required property string sign
    property bool strong: false
    signal used

    width: 42
    height: 42
    radius: 21
    opacity: enabled ? 1 : 0.35
    color: strong ? Theme.accent : area.containsMouse ? Theme.dip : "transparent"
    scale: area.pressed ? 0.94 : 1
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: used()

    Sign {
        anchors.centerIn: parent
        source: key.sign
        color: key.strong ? Theme.water : Theme.text
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        onClicked: key.used()
    }
}
