import QtQuick

// A line to write in.
Rectangle {
    id: field

    property alias text: input.text
    property alias input: input
    property string hint: ""
    signal used

    implicitWidth: 240
    implicitHeight: 40
    radius: 12
    color: Theme.dip
    border.width: input.activeFocus ? 2 : 0
    border.color: Theme.sun

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        verticalAlignment: TextInput.AlignVCenter
        activeFocusOnTab: true
        clip: true
        color: Theme.text
        selectionColor: Theme.accent
        font.family: Theme.letters
        font.pixelSize: 15
        Accessible.role: Accessible.EditableText
        Accessible.name: field.hint
        onAccepted: field.used()

        Words {
            visible: !input.text
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            text: field.hint
            color: Theme.soft
        }
    }
}
