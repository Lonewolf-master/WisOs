import QtQuick

Rectangle {
    id: key

    property alias text: words.text
    // One of several, and this is the one in use.
    property bool chosen: false
    signal used

    implicitWidth: words.implicitWidth + 24
    implicitHeight: 36
    radius: 10
    opacity: enabled ? 1 : 0.5
    color: chosen ? Theme.accent : area.containsMouse ? Theme.dip : "transparent"
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: chosen ? qsTr("in use") : ""
    Accessible.onPressAction: used()

    Words {
        id: words

        anchors.centerIn: parent
        width: Math.min(implicitWidth, key.width - 16)
        color: key.chosen ? Theme.water : Theme.text
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        onClicked: key.used()
    }
}
