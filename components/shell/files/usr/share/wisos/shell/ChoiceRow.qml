import QtQuick

// One choice of Settings: a switch, or a few words of which one is in use.
Column {
    id: row

    required property var one

    width: parent?.width ?? 0
    spacing: 4
    bottomPadding: 6

    Loader {
        active: row.one.switch
        visible: active
        width: parent.width
        height: active ? 46 : 0

        sourceComponent: Switch {
            name: row.one.name
            sign: ""
            on: ["on", "true"].includes(row.one.now)
            onUsed: {
                const other = row.one.options.find(option => ["on", "true"].includes(option[0]) !== on);
                Choices.set(row.one.id, other[0]);
            }
        }
    }

    Words {
        visible: !row.one.switch
        width: parent.width
        topPadding: 8
        text: row.one.name
        font.pixelSize: 15
    }

    Flow {
        visible: !row.one.switch
        width: parent.width
        spacing: 4

        Repeater {
            model: row.one.switch ? [] : row.one.options

            TextKey {
                required property var modelData

                text: modelData[1]
                chosen: row.one.now === modelData[0]
                onUsed: Choices.set(row.one.id, modelData[0])
            }
        }
    }

    Words {
        visible: row.one.hint !== ""
        width: parent.width
        wrapMode: Text.Wrap
        text: row.one.hint
        color: Theme.soft
        font.pixelSize: 12
    }
}
