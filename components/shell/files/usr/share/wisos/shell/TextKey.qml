import QtQuick

Rectangle {
    id: key

    property alias text: words.text
    signal used

    implicitWidth: words.implicitWidth + 24
    implicitHeight: 36
    radius: 10
    color: area.containsMouse ? Theme.dip : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: used()

    Words {
        id: words

        anchors.centerIn: parent
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        onClicked: key.used()
    }
}
