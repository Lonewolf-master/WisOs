import QtQuick
import Quickshell

// Settings, Privacy: what each program from the app store may do.
Column {
    id: page

    property string open: ""
    readonly property var names: ({
            internet: qsTr("Use the internet"),
            files: qsTr("Open my files"),
            devices: qsTr("Use the camera and other devices"),
            sound: qsTr("Play sound and use the microphone")
        })

    spacing: 4
    Component.onCompleted: Rights.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    Words {
        width: page.width
        topPadding: 14
        text: qsTr("What programs may do")
        font.pixelSize: 17
        font.bold: true
    }

    Note {
        text: Rights.programs.length ? qsTr("For programs from the app store. A change counts when the program starts again.") : Rights.known ? qsTr("Programs from the app store appear here. Others, such as Windows programs, can do what you can do.") : qsTr("Looking…")
    }

    Note {
        visible: text
        text: Rights.trouble
        color: Theme.sun
    }

    Repeater {
        model: ScriptModel {
            values: Rights.programs
            objectProp: "id"
        }

        Column {
            id: program

            required property var modelData

            width: page.width

            TextKey {
                text: program.modelData.name || program.modelData.id
                chosen: page.open === program.modelData.id
                onUsed: page.open = chosen ? "" : program.modelData.id
            }

            Repeater {
                model: page.open === program.modelData.id ? program.modelData.rights : []

                Switch {
                    required property var modelData

                    width: page.width
                    name: page.names[modelData.id]
                    sign: ""
                    there: !Rights.busy
                    on: modelData.on
                    onUsed: Rights.set(program.modelData.id, modelData.id, !on)
                }
            }
        }
    }
}
