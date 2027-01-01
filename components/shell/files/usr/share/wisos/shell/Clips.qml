import QtQuick
import Quickshell

// Copied texts: choose one, and it can be pasted again. Keys 1 to 9 choose too.
Column {
    id: clips

    signal done

    function use(index: int): void {
        if (index < 0 || index >= Clipboard.all.length)
            return;
        Clipboard.use(index);
        done();
    }

    spacing: 8

    Words {
        text: qsTr("Copied texts")
        font.pixelSize: 19
        font.bold: true
    }

    Words {
        visible: Clipboard.all.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        text: qsTr("Nothing copied yet. Copy some text, and it waits here to be pasted again.")
        color: Theme.soft
    }

    ListView {
        id: list

        width: parent.width
        height: Math.min(contentHeight, 360)
        clip: true
        spacing: 4
        model: ScriptModel {
            values: Clipboard.all.map((text, place) => ({
                        text,
                        place
                    }))
            objectProp: "place"
        }

        delegate: Rectangle {
            id: one

            required property var modelData

            width: list.width
            height: words.implicitHeight + 20
            radius: 10
            color: area.containsMouse ? Theme.dip : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: words.text
            Accessible.onPressAction: clips.use(modelData.place)

            Words {
                id: words

                x: 12
                y: 10
                width: parent.width - 24
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: one.modelData.text.slice(0, 300).trim()
            }

            MouseArea {
                id: area

                anchors.fill: parent
                hoverEnabled: true
                onClicked: clips.use(one.modelData.place)
            }
        }
    }

    TextKey {
        visible: Clipboard.all.length > 0
        text: qsTr("Forget all")
        onUsed: Clipboard.forget()
    }
}
