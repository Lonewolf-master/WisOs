import QtQuick

// A line that leads somewhere.
Rectangle {
    id: row

    property alias text: words.text
    property string sign: ""
    property bool chosen: false
    property bool leads: true
    signal used

    width: parent?.width ?? 0
    height: 44
    radius: 12
    color: chosen ? Theme.accent : area.containsMouse ? Theme.dip : "transparent"
    border.width: activeFocus ? 2 : 0
    border.color: Theme.sun
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: used()
    Keys.onReturnPressed: used()
    Keys.onEnterPressed: used()
    Keys.onSpacePressed: used()

    Sign {
        id: picture

        visible: row.sign
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        source: row.sign
        color: words.color
    }

    Words {
        id: words

        anchors.left: parent.left
        anchors.leftMargin: row.sign ? 44 : 12
        anchors.right: parent.right
        anchors.rightMargin: 30
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: 15
        color: row.chosen ? Theme.water : Theme.text
    }

    Words {
        visible: row.leads
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        text: "›"
        font.pixelSize: 20
        color: Theme.soft
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        onClicked: row.used()
    }
}
