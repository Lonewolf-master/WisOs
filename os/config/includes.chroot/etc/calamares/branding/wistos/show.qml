import QtQuick

Rectangle {
    function onActivate() {}
    function onLeave() {}
    color: "#0b3a45"
    Text {
        anchors.centerIn: parent
        width: parent.width * 0.8
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        color: "white"
        font.pointSize: 18
        text: qsTr("Installing WistOS. You do not need the internet for this step.")
    }
}
