import QtQuick
import Quickshell

// Settings, Printers: those of this PC, what waits, and new ones nearby.
Column {
    id: page

    spacing: 4
    Component.onCompleted: Printers.watching = true
    Component.onDestruction: Printers.watching = false

    component Title: Words {
        width: page.width
        topPadding: 14
        font.pixelSize: 17
        font.bold: true
    }

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    function plain(name: string): string {
        return name.replace(/_+/g, " ").trim();
    }

    Note {
        visible: text
        text: Printers.trouble
        color: Theme.sun
    }

    Title {
        text: qsTr("Your printers")
    }

    Note {
        visible: !Printers.all.length
        text: Printers.known ? qsTr("None yet. New ones stand below when they are switched on.") : qsTr("The printing service does not answer.")
    }

    Repeater {
        model: ScriptModel {
            values: Printers.all
            objectProp: "name"
        }

        Column {
            id: printer

            required property var modelData
            readonly property string called: modelData.name

            width: page.width
            spacing: 2

            Words {
                width: parent.width
                topPadding: 6
                text: page.plain(printer.called)
                font.bold: true
                textFormat: Text.PlainText
            }

            Note {
                text: ({
                        ready: qsTr("Ready"),
                        printing: qsTr("Prints now"),
                        stopped: qsTr("Stopped. Often paper or ink is missing.")
                    })[printer.modelData.state]
            }

            Flow {
                width: parent.width
                spacing: 4

                TextKey {
                    text: qsTr("Usual printer")
                    chosen: printer.modelData.usual
                    onUsed: Printers.act("use", printer.called)
                }

                TextKey {
                    visible: printer.modelData.state === "stopped"
                    text: qsTr("Go on printing")
                    onUsed: Printers.act("go", printer.called)
                }

                TextKey {
                    text: qsTr("Print a test page")
                    enabled: !Printers.busy
                    onUsed: Printers.act("test", printer.called)
                }

                TextKey {
                    text: qsTr("Remove")
                    enabled: !Printers.busy
                    onUsed: Printers.act("remove", printer.called)
                }
            }
        }
    }

    Title {
        visible: Printers.jobs.length > 0
        text: qsTr("Waiting to be printed")
    }

    Repeater {
        model: ScriptModel {
            values: Printers.jobs
        }

        TextKey {
            required property var modelData

            text: qsTr("Cancel %1").arg(page.plain(modelData))
            onUsed: Printers.act("cancel", modelData)
        }
    }

    Title {
        text: qsTr("Found nearby")
    }

    Note {
        text: Printers.searching ? qsTr("Looking for printers…") : Printers.nearby.length ? qsTr("Click one to add it.") : qsTr("Nothing found. The printer must be on, and in the same network or connected by cable.")
    }

    Repeater {
        model: ScriptModel {
            values: Printers.nearby
        }

        TextKey {
            required property var modelData

            text: page.plain(modelData)
            enabled: !Printers.busy
            onUsed: Printers.act("add", modelData)
        }
    }

    TextKey {
        text: qsTr("Look again")
        enabled: !Printers.searching
        onUsed: Printers.search()
    }
}
