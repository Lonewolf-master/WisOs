import QtQuick

Rectangle {
    id: tile

    required property string name
    property string detail: ""
    property bool on: false
    property bool there: true
    signal used

    width: 149
    height: 62
    radius: 16
    opacity: there ? 1 : 0.5
    color: on && there ? Theme.accent : Theme.dark ? "#262b36" : "white"
    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.description: state.text
    Accessible.checked: on
    Accessible.onPressAction: if (there)
        used()

    Text {
        x: 14
        y: 12
        text: tile.name
        color: tile.on && tile.there ? "white" : Theme.text
        font.pixelSize: 13
        font.bold: true
    }

    Text {
        id: state

        x: 14
        y: 33
        width: parent.width - 28
        elide: Text.ElideRight
        text: !tile.there ? qsTr("Not on this PC") : tile.on ? tile.detail || qsTr("On") : qsTr("Off")
        color: tile.on && tile.there ? "white" : Theme.text
        font.pixelSize: 12
    }

    MouseArea {
        anchors.fill: parent
        enabled: tile.there
        onClicked: tile.used()
    }
}
