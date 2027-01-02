import QtQuick

// One quick control. The round part switches; the rest opens more, when there is more.
Rectangle {
    id: tile

    required property string name
    required property string sign
    property string detail: ""
    property bool on: false
    property bool there: true
    property bool more: false
    // Something that is only opened has nothing to switch.
    property bool switches: true
    signal used
    signal opened

    height: 52
    radius: 16
    color: area.containsMouse && there ? Theme.dip : Qt.alpha(Theme.dip, Theme.dip.a * 0.55)
    opacity: there ? 1 : 0.5
    Accessible.role: switches ? Accessible.CheckBox : Accessible.Button
    Accessible.name: name
    Accessible.description: state.text
    Accessible.checked: on
    Accessible.onPressAction: if (there)
        more ? opened() : used()

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: tile.there
        hoverEnabled: true
        onClicked: tile.more ? tile.opened() : tile.used()
    }

    Rectangle {
        id: round

        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 36
        radius: 18
        color: tile.on && tile.there ? Theme.accent : Theme.dip

        Sign {
            anchors.centerIn: parent
            source: tile.sign
            color: tile.on && tile.there ? Theme.water : Theme.text
        }

        MouseArea {
            anchors.fill: parent
            enabled: tile.there
            onClicked: tile.switches ? tile.used() : tile.opened()
        }
    }

    Column {
        anchors.left: round.right
        anchors.leftMargin: 9
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter

        Words {
            width: parent.width
            text: tile.name
            font.pixelSize: 13
            // A long name gets smaller before it is cut.
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
        }

        Words {
            id: state

            visible: text
            width: parent.width
            text: tile.there ? tile.detail : qsTr("Not on this PC")
            color: Theme.soft
            font.pixelSize: 11
        }
    }
}
