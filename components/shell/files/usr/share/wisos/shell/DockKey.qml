import QtQuick
import org.kde.kirigami as Kirigami

// One picture in Horizon's Dock. Its name shows above it under the mouse.
Item {
    id: key

    required property string name
    required property var sign
    property bool running: false
    property bool active: false
    property int badge: 0
    signal used
    signal another
    signal menu

    width: 58
    height: 72
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.description: active ? qsTr("in use") : running ? qsTr("open") : ""
    Accessible.onPressAction: used()

    Kirigami.Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        y: area.containsMouse && Theme.moves ? 5 : 12
        width: 46
        height: 46
        source: key.sign
        scale: area.pressed ? 0.94 : area.containsMouse && Theme.moves ? 1.12 : 1

        Behavior on y {
            NumberAnimation {
                duration: Theme.quick
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.quick
                easing.type: Easing.OutCubic
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        width: key.active ? 24 : key.running ? 8 : 0
        height: 3
        radius: 2
        color: key.active ? Theme.accent : Theme.soft

        Behavior on width {
            NumberAnimation {
                duration: Theme.quick
            }
        }
    }

    Rectangle {
        visible: key.badge > 0
        x: parent.width - width - 3
        y: 8
        width: Math.max(20, count.implicitWidth + 8)
        height: 20
        radius: 10
        color: Theme.accent

        Words {
            id: count

            anchors.centerIn: parent
            text: key.badge
            color: Theme.dark ? Theme.ink : "white"
            font.pixelSize: 12
            font.bold: true
        }
    }

    Rectangle {
        visible: area.containsMouse
        anchors.horizontalCenter: parent.horizontalCenter
        y: -height - 10
        width: label.implicitWidth + 24
        height: 34
        radius: 12
        color: Theme.water
        border.color: Theme.edge
        border.width: 1

        Words {
            id: label

            anchors.centerIn: parent
            text: key.name
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => mouse.button === Qt.RightButton ? key.menu() : mouse.button === Qt.MiddleButton ? key.another() : key.used()
        // For a finger, which has no right button.
        onPressAndHold: key.menu()
    }
}
