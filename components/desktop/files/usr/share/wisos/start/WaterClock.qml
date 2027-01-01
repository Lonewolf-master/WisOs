import QtQuick

// The time, large, above the W.
WaterWords {
    property real line: 0

    anchors.horizontalCenter: parent.horizontalCenter
    y: Math.max(20, line - 260)
    text: clock.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
    font.pixelSize: 54
    font.bold: true

    Timer {
        id: clock

        property date now: new Date()

        interval: 5000
        repeat: true
        running: true
        onTriggered: now = new Date()
    }
}
