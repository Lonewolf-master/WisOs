import QtQuick

// A button of the sign-in and the lock screen.
Rectangle {
    id: key

    property alias text: words.text
    property bool chosen: false
    signal used

    width: words.implicitWidth + 28
    height: 38
    radius: 19
    color: chosen ? "#3fb8a6" : area.containsMouse || activeFocus ? "#17444b" : "transparent"
    border.color: activeFocus ? "#ffc061" : "transparent"
    border.width: 2
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: used()
    Keys.onReturnPressed: used()
    Keys.onEnterPressed: used()
    Keys.onSpacePressed: used()

    WaterWords {
        id: words

        anchors.centerIn: parent
        color: key.chosen ? "#061c22" : "#eaf2ec"
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        onClicked: key.used()
    }
}
