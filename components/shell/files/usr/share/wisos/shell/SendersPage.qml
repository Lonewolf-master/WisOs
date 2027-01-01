import QtQuick

// Settings, Messages: what each program may do with its messages.
Column {
    id: page

    readonly property var words: [["show", qsTr("Show")], ["quiet", qsTr("Only in the list")], ["none", qsTr("Nothing")]]

    spacing: 4
    Component.onCompleted: Senders.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Words {
        width: page.width
        topPadding: 10
        text: qsTr("Messages of each program")
        font.pixelSize: 17
        font.bold: true
    }

    Note {
        text: Senders.programs.length ? qsTr("With “Nothing”, urgent messages of this program do not come either.") : qsTr("No program has sent a message yet. Each one appears here after its first.")
    }

    Repeater {
        model: [...Senders.programs].sort((a, b) => a.name.localeCompare(b.name))

        Column {
            id: program

            required property var modelData

            width: page.width
            spacing: 4
            bottomPadding: 6

            Words {
                width: parent.width
                topPadding: 8
                text: program.modelData.name
                textFormat: Text.PlainText
                font.pixelSize: 15
            }

            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: page.words

                    TextKey {
                        required property var modelData

                        text: modelData[1]
                        chosen: program.modelData.how === modelData[0]
                        onUsed: Senders.set(program.modelData.name, modelData[0])
                    }
                }
            }
        }
    }
}
