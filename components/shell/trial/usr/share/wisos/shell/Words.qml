import QtQuick

// Text as Waterline writes it. Never formatting from outside.
Text {
    color: Theme.text
    font.family: Theme.letters
    font.pixelSize: 14
    textFormat: Text.PlainText
    elide: Text.ElideRight
}
