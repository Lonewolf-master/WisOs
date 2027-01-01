import QtQuick

// The field for a name or a password.
Rectangle {
    property alias text: input.text
    property alias hint: hint.text
    property alias secret: input.echoMode
    signal sent

    function forceActiveFocus(): void {
        input.forceActiveFocus();
    }

    function empty(): void {
        input.text = "";
    }

    width: 360
    height: 48
    radius: 14
    color: "#eb061c22"
    border.color: input.activeFocus ? "#3fb8a6" : "#2a5960"
    border.width: 2

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        verticalAlignment: TextInput.AlignVCenter
        activeFocusOnTab: true
        clip: true
        color: "#eaf2ec"
        selectionColor: "#3fb8a6"
        font.family: "Atkinson Hyperlegible"
        font.pixelSize: 18
        Accessible.role: Accessible.EditableText
        Accessible.name: hint.text
        Accessible.passwordEdit: echoMode === TextInput.Password
        onAccepted: parent.sent()

        WaterWords {
            id: hint

            visible: !input.text
            anchors.verticalCenter: parent.verticalCenter
            color: "#9dbdb7"
        }
    }
}
