import QtQuick
import Quickshell

// Settings, Programs: what starts by itself and what opens what.
Column {
    id: page

    property bool adding: false
    readonly property var names: ({
            web: qsTr("Web pages"),
            mail: qsTr("Mail"),
            folders: qsTr("Folders"),
            pictures: qsTr("Pictures"),
            music: qsTr("Music"),
            films: qsTr("Films"),
            texts: qsTr("Texts"),
            documents: qsTr("PDF documents"),
            archives: qsTr("Packed files (ZIP and others)")
        })
    // Those that are not in the list yet, and fit what somebody types.
    readonly property var others: {
        if (!adding)
            return [];
        const asked = wanted.text.trim().toLowerCase();
        const there = Starts.starting.map(one => one.id);
        return DesktopEntries.applications.values.filter(one => !one.noDisplay && !there.includes(one.id + ".desktop") && one.name.toLowerCase().includes(asked)).sort((a, b) => a.name.localeCompare(b.name)).slice(0, 6);
    }

    spacing: 4
    Component.onCompleted: Starts.refresh()

    component Title: Words {
        width: page.width
        topPadding: 10
        font.pixelSize: 17
        font.bold: true
    }

    component Small: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 12
    }

    Small {
        visible: text
        text: Starts.trouble
        color: Theme.sun
    }

    Title {
        text: qsTr("Start by themselves")
    }

    Small {
        text: Starts.starting.length ? qsTr("They start when you sign in. Fewer of them make the start quicker.") : qsTr("None of your programs starts when you sign in.")
    }

    Repeater {
        model: Starts.starting

        Item {
            id: line

            required property var modelData

            width: page.width
            height: 46

            Switch {
                width: parent.width - away.width - 12
                name: line.modelData.name || line.modelData.id
                sign: ""
                on: line.modelData.on
                onUsed: Starts.start(line.modelData.id, !on)
            }

            TextKey {
                id: away

                // What cannot be added again can only be switched off.
                visible: DesktopEntries.byId(line.modelData.id.replace(/\.desktop$/, "")) !== null
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Remove")
                onUsed: Starts.remove(line.modelData.id)
            }
        }
    }

    TextKey {
        text: page.adding ? qsTr("Done") : qsTr("Add a program")
        onUsed: {
            page.adding = !page.adding;
            wanted.text = "";
            if (page.adding)
                wanted.input.forceActiveFocus();
        }
    }

    Field {
        id: wanted

        visible: page.adding
        width: page.width
        hint: qsTr("Name of the program")
        onUsed: if (page.others.length)
            Starts.add(page.others[0].id)
    }

    Repeater {
        model: page.others

        SettingsRow {
            required property var modelData

            text: modelData.name
            leads: false
            onUsed: Starts.add(modelData.id)
        }
    }

    Title {
        text: qsTr("What opens what")
    }

    Repeater {
        // Nothing to choose where no program can do it.
        model: Starts.opens.filter(one => one.options.length)

        Column {
            id: kind

            required property var modelData

            width: page.width
            spacing: 4
            bottomPadding: 6

            Words {
                width: parent.width
                topPadding: 8
                text: page.names[kind.modelData.kind] ?? kind.modelData.kind
                font.pixelSize: 15
            }

            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: kind.modelData.options

                    TextKey {
                        required property var modelData

                        text: modelData.name
                        chosen: kind.modelData.now === modelData.id
                        onUsed: Starts.open(kind.modelData.kind, modelData.id)
                    }
                }
            }
        }
    }

    Title {
        text: qsTr("Files with another ending")
    }

    Field {
        id: another

        width: page.width
        hint: qsTr("The ending, like epub")
        onTextChanged: Starts.find(text)
    }

    Small {
        visible: another.text.trim() !== "" && Starts.ending !== null && !Starts.ending.options.length
        text: Starts.ending?.kind ? qsTr("No program of this PC can open these files yet.") : qsTr("WisOs does not know this ending.")
    }

    Flow {
        width: page.width
        spacing: 4

        Repeater {
            model: Starts.ending?.options ?? []

            TextKey {
                required property var modelData

                text: modelData.name
                chosen: Starts.ending.now === modelData.id
                onUsed: Starts.opensWith(modelData.id)
            }
        }
    }
}
