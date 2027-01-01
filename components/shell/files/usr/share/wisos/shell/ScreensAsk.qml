import QtQuick

// After every change of a screen: without an answer it goes back by itself.
Column {
    visible: Quick.backIn > 0
    width: parent?.width ?? 0
    spacing: 4

    Words {
        width: parent.width
        wrapMode: Text.Wrap
        text: qsTr("Is this right? Without an answer it goes back in %1 seconds.").arg(Quick.backIn)
        font.pixelSize: 15
    }

    Row {
        spacing: 4

        TextKey {
            text: qsTr("Keep")
            chosen: true
            onUsed: Quick.keepScreens()
        }

        TextKey {
            text: qsTr("Go back")
            onUsed: Quick.setScreens("back")
        }
    }
}
