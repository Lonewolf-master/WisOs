import QtQuick

// Settings, Keyboard: which layouts somebody types with.
Column {
    id: page

    property bool adding: false

    spacing: 4
    Component.onCompleted: Layouts.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Words {
        width: page.width
        topPadding: 10
        text: qsTr("Keyboard layouts")
        font.pixelSize: 17
        font.bold: true
    }

    Repeater {
        model: Layouts.now

        Item {
            id: line

            required property string modelData
            required property int index

            width: page.width
            height: 44

            Words {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - keys.width - 12
                text: line.index === 0 && Layouts.now.length > 1 ? qsTr("%1, the usual one").arg(Layouts.nameOf(line.modelData)) : Layouts.nameOf(line.modelData)
                font.pixelSize: 15
            }

            Row {
                id: keys

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                TextKey {
                    visible: line.index > 0
                    text: qsTr("Make usual")
                    onUsed: Layouts.set([line.modelData, ...Layouts.now.filter(one => one !== line.modelData)])
                }

                TextKey {
                    // Without any layout nobody could type.
                    visible: Layouts.now.length > 1
                    text: qsTr("Remove")
                    onUsed: Layouts.set(Layouts.now.filter(one => one !== line.modelData))
                }
            }
        }
    }

    Note {
        visible: Layouts.now.length > 1
        text: qsTr("Windows key + Alt + K changes between them. Keep one with the letters of your passwords.")
    }

    Note {
        visible: text
        text: Layouts.trouble
        color: Theme.sun
    }

    TextKey {
        visible: Layouts.now.length < 4
        text: page.adding ? qsTr("Done") : qsTr("Add a layout")
        onUsed: {
            page.adding = !page.adding;
            words.text = "";
            if (page.adding)
                words.input.forceActiveFocus();
        }
    }

    Field {
        id: words

        visible: page.adding && Layouts.now.length < 4
        width: page.width
        hint: qsTr("Language of the keyboard")
    }

    Repeater {
        model: words.visible ? Layouts.find(words.text) : []

        SettingsRow {
            required property var modelData

            text: modelData.name
            leads: false
            onUsed: {
                page.adding = false;
                Layouts.set([...Layouts.now, modelData.code]);
            }
        }
    }

    Field {
        width: page.width
        hint: qsTr("Try your keyboard here")
    }
}
