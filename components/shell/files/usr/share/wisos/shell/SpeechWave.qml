import QtQuick

// In the Island while somebody speaks: a red dot, and the bars of the music, which follow the voice.
Row {
    id: wave

    property color ink: Theme.text
    property color glow: Theme.accent

    visible: Speech.busy || Speech.phase === "offer"
    spacing: 9
    Accessible.role: Accessible.StaticText
    Accessible.name: says.text || qsTr("Recording")

    Rectangle {
        visible: Speech.phase === "listen"
        anchors.verticalCenter: parent.verticalCenter
        width: 11
        height: 11
        radius: 5.5
        color: "#ff453a"
        // It grows a little with the voice.
        scale: 1 + (Speech.levels[Speech.levels.length - 1] ?? 0) / 250
    }

    Bars {
        visible: Speech.phase === "listen"
        anchors.verticalCenter: parent.verticalCenter
        glow: wave.glow
        levels: Speech.levels.map(one => one / 70)
    }

    Words {
        id: says

        visible: text
        anchors.verticalCenter: parent.verticalCenter
        text: ({
                soon: qsTr("Speak in %1").arg(Speech.countdown),
                listen: Alarms.length(Speech.seconds),
                think: qsTr("Writing it down…"),
                offer: qsTr("Your words are ready")
            })[Speech.phase] ?? ""
        color: wave.ink
        font.pixelSize: 15
    }
}
