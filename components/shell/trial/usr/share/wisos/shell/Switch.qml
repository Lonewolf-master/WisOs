import QtQuick

// One line with a picture, a name and an on-off switch.
Item {
    id: one

    required property string name
    required property string sign
    property string detail: ""
    property bool on: false
    property bool there: true
    signal used

    width: parent?.width ?? 0
    height: 46
    opacity: there ? 1 : 0.5
    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.description: state.text
    Accessible.checked: on
    Accessible.onPressAction: if (there)
        used()

    Sign {
        id: picture

        anchors.verticalCenter: parent.verticalCenter
        source: one.sign
    }

    Column {
        anchors.left: picture.right
        anchors.leftMargin: 14
        anchors.right: rail.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter

        Words {
            width: parent.width
            text: one.name
            font.pixelSize: 15
        }

        Words {
            id: state

            visible: text
            width: parent.width
            text: !one.there ? qsTr("Not on this PC") : one.on ? one.detail : ""
            color: Theme.soft
            font.pixelSize: 12
        }
    }

    Rectangle {
        id: rail

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 44
        height: 24
        radius: 12
        color: one.on && one.there ? Theme.accent : Theme.dip

        Rectangle {
            x: one.on && one.there ? 23 : 3
            y: 3
            width: 18
            height: 18
            radius: 9
            color: Theme.water

            Behavior on x {
                NumberAnimation {
                    duration: Theme.quick
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: one.there
        onClicked: one.used()
    }
}
