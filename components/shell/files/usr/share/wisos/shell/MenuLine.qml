import QtQuick

// One line of a menu.
Rectangle {
    id: one

    property alias text: words.text
    property string keys: ""
    property bool ticked: false
    property bool more: false
    signal used

    width: parent?.width ?? 0
    height: 34
    radius: 9
    opacity: enabled ? 1 : 0.45
    color: area.containsMouse ? Theme.dip : "transparent"
    Accessible.role: Accessible.MenuItem
    Accessible.name: text
    Accessible.checked: ticked
    Accessible.onPressAction: used()

    Words {
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        visible: one.ticked
        text: "✓"
        color: Theme.accent
    }

    Words {
        id: words

        x: 26
        width: parent.width - x - (side.visible ? side.implicitWidth + 22 : 12)
        anchors.verticalCenter: parent.verticalCenter
    }

    Words {
        id: side

        visible: text
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: one.more ? "›" : one.keys
        color: Theme.soft
        font.pixelSize: one.more ? 17 : 12
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        onClicked: one.used()
    }
}
