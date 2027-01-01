import QtQuick
import org.wisos.engine

// Settings, People: who uses this PC.
Column {
    id: page

    // Whose line is open; "new" is the form for somebody new.
    property string open: ""
    property string trouble: ""
    property bool removing: false
    readonly property int shortest: 6

    function show(id: string): void {
        open = open === id ? "" : id;
        trouble = "";
        removing = false;
    }

    // Empty when the two fit; otherwise what is wrong with them.
    function wrong(one: string, two: string): string {
        return one.length < shortest ? qsTr("The password needs at least %1 signs.").arg(shortest) : one !== two ? qsTr("The two passwords are not the same.") : "";
    }

    spacing: 4
    Component.onCompleted: people.refresh()

    People {
        id: people

        onDone: good => {
            page.trouble = good ? "" : qsTr("This was not changed.");
            if (good)
                page.open = "";
            page.removing = false;
        }
    }

    component Secret: Field {
        width: page.width
        input.echoMode: TextInput.Password
        input.inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
    }

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Note {
        visible: text
        text: people.busy ? qsTr("One moment. Maybe your password is asked for.") : page.trouble
        color: people.busy ? Theme.soft : Theme.sun
    }

    Repeater {
        model: people.all

        Column {
            id: person

            required property var modelData
            readonly property bool opened: page.open === modelData.id

            width: page.width
            spacing: 6

            SettingsRow {
                text: [person.modelData.full, person.modelData.me ? qsTr("you") : "", person.modelData.admin ? qsTr("looks after this PC") : ""].filter(Boolean).join(", ")
                sign: "wisos-sign-people"
                onUsed: page.show(person.modelData.id)
            }

            Loader {
                active: person.opened
                width: parent.width
                height: item ? item.implicitHeight : 0

                sourceComponent: Column {
                    spacing: 6
                    bottomPadding: 12

                    Field {
                        id: full

                        width: page.width
                        hint: qsTr("Name")
                        text: person.modelData.full
                        onUsed: people.setFull(person.modelData.id, text)
                    }

                    Secret {
                        id: first

                        hint: qsTr("New password")
                    }

                    Secret {
                        id: second

                        visible: first.text
                        hint: qsTr("The same password again")
                        onUsed: save.used()
                    }

                    Note {
                        visible: person.modelData.me && first.text
                        text: qsTr("This is the password to sign in. The password of the disk and the one of your saved passwords stay as they are.")
                    }

                    Flow {
                        width: parent.width
                        spacing: 4

                        TextKey {
                            id: save

                            visible: first.text || full.text.trim() !== person.modelData.full
                            text: qsTr("Save")
                            onUsed: {
                                if (people.busy)
                                    return;
                                if (!first.text) {
                                    people.setFull(person.modelData.id, full.text);
                                    return;
                                }
                                page.trouble = page.wrong(first.text, second.text);
                                if (!page.trouble)
                                    people.setPassword(person.modelData.id, first.text);
                            }
                        }

                        TextKey {
                            // Somebody has to be able to look after this PC.
                            visible: !person.modelData.admin || !people.last(person.modelData.id)
                            text: person.modelData.admin ? qsTr("May no longer look after this PC") : qsTr("May look after this PC")
                            onUsed: if (!people.busy)
                                people.setAdmin(person.modelData.id, !person.modelData.admin)
                        }

                        TextKey {
                            visible: !person.modelData.me && !page.removing && !people.last(person.modelData.id)
                            text: qsTr("Remove")
                            onUsed: page.removing = true
                        }
                    }

                    Note {
                        visible: page.removing
                        text: qsTr("Remove %1 from this PC? What happens to the files of this person?").arg(person.modelData.full)
                    }

                    Flow {
                        visible: page.removing
                        width: parent.width
                        spacing: 4

                        TextKey {
                            text: qsTr("Keep the files")
                            onUsed: people.remove(person.modelData.id, false)
                        }

                        TextKey {
                            text: qsTr("Delete the files for ever")
                            onUsed: people.remove(person.modelData.id, true)
                        }

                        TextKey {
                            text: qsTr("Do not remove")
                            onUsed: page.removing = false
                        }
                    }
                }
            }
        }
    }

    TextKey {
        text: page.open === "new" ? qsTr("Cancel") : qsTr("Add a person")
        onUsed: page.show("new")
    }

    Loader {
        active: page.open === "new"
        width: parent.width
        height: item ? item.implicitHeight : 0

        sourceComponent: Column {
            id: form

            property bool admin: false

            spacing: 6

            Field {
                id: name

                width: page.width
                hint: qsTr("Name")
                Component.onCompleted: input.forceActiveFocus()
            }

            Note {
                visible: name.text.trim()
                text: qsTr("Signs in as %1").arg(people.freeName(name.text))
            }

            Secret {
                id: one

                hint: qsTr("Password")
            }

            Secret {
                id: two

                hint: qsTr("The same password again")
                onUsed: make.used()
            }

            Switch {
                name: qsTr("May look after this PC")
                sign: ""
                on: form.admin
                detail: qsTr("Can install programs and change other people")
                onUsed: form.admin = !form.admin
            }

            TextKey {
                id: make

                text: qsTr("Add")
                onUsed: {
                    if (people.busy)
                        return;
                    page.trouble = !name.text.trim() ? qsTr("Write a name first.") : page.wrong(one.text, two.text);
                    if (!page.trouble)
                        people.add(name.text, one.text, form.admin);
                }
            }
        }
    }
}
