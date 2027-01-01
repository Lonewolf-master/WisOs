//@ pragma UseQApplication
//@ pragma AppId wisos-notes
// Wis Notes: notes and tasks as plain text files that any program can read.
import QtQuick
import Quickshell
import Quickshell.Io
import org.wisos.engine

ShellRoot {
    FloatingWindow {
        id: window

        property bool todo: false
        property bool sure: false
        property bool leaving: false
        readonly property var found: {
            const words = search.text.toLowerCase();
            return Notebook.all.filter(one => !words || one.name.toLowerCase().includes(words) || one.text.toLowerCase().includes(words));
        }

        title: Notebook.name ? qsTr("%1 · Notes").arg(Notebook.name) : qsTr("Notes")
        implicitWidth: 900
        implicitHeight: 620
        minimumSize: Qt.size(520, 380)
        color: Theme.water
        // Opened for one note, such as one that was just spoken.
        Component.onCompleted: if (Quickshell.env("WISOS_FILE"))
            Notebook.open(Quickshell.env("WISOS_FILE"))
        onVisibleChanged: {
            if (visible)
                return;
            // The last words are saved first. When that fails the window comes back.
            if (Notebook.dirty) {
                leaving = true;
                Notebook.save();
            } else {
                Qt.quit();
            }
        }

        Connections {
            target: Notebook

            function onOpened(): void {
                page.text = Notebook.text;
                name.text = Notebook.name;
                window.sure = false;
                window.todo = false;
            }

            function onSaved(good: bool): void {
                if (!window.leaving)
                    return;
                if (good && !Notebook.dirty)
                    Qt.quit();
                else if (!good) {
                    window.leaving = false;
                    window.visible = true;
                } else
                    Notebook.save();
            }
        }

        Shortcut {
            sequences: ["Ctrl+N"]
            onActivated: Notebook.create()
        }
        Shortcut {
            sequences: ["Ctrl+S"]
            onActivated: Notebook.save()
        }
        Shortcut {
            sequences: ["Ctrl+F"]
            onActivated: search.input.forceActiveFocus()
        }

        Rectangle {
            id: side

            width: Math.min(270, parent.width * 0.38)
            height: parent.height
            color: Theme.dip

            Row {
                id: top

                x: 12
                y: 12
                spacing: 6

                Rectangle {
                    width: side.width - 24 - 48
                    height: 40
                    radius: 12
                    color: Theme.water

                    Field {
                        id: search

                        anchors.fill: parent
                        color: "transparent"
                        hint: qsTr("Find in all notes")
                    }
                }

                RoundKey {
                    name: qsTr("New note")
                    sign: "list-add"
                    onUsed: Notebook.create()
                }
            }

            SettingsRow {
                id: todo

                anchors.top: top.bottom
                anchors.topMargin: 8
                x: 12
                width: parent.width - 24
                text: qsTr("To do: %1").arg(Notebook.tasks.filter(one => !one.done).length)
                sign: "checkmark"
                leads: false
                chosen: window.todo
                onUsed: window.todo = true
            }

            ListView {
                id: list

                anchors.top: todo.bottom
                anchors.topMargin: 6
                anchors.bottom: parent.bottom
                x: 12
                width: parent.width - 24
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: window.found

                delegate: Rectangle {
                    id: one

                    required property var modelData
                    readonly property bool chosen: !window.todo && modelData.name === Notebook.name

                    width: list.width
                    height: 58
                    radius: 12
                    color: chosen ? Theme.accent : at.containsMouse ? Theme.water : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.name
                    Accessible.onPressAction: Notebook.open(modelData.name)

                    Words {
                        x: 12
                        y: 9
                        width: parent.width - 24
                        text: one.modelData.name
                        font.bold: true
                        color: one.chosen ? Theme.water : Theme.text
                    }

                    Words {
                        x: 12
                        y: 31
                        width: parent.width - 24
                        text: one.modelData.text.trim().split("\n")[0].replace(/^\s*[-*] \[[ xX]\] /, "") || qsTr("Empty")
                        color: one.chosen ? Theme.water : Theme.soft
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: at

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            window.todo = false;
                            if (one.modelData.name !== Notebook.name)
                                Notebook.open(one.modelData.name);
                        }
                    }
                }
            }
        }

        Item {
            id: body

            anchors.left: side.right
            anchors.right: parent.right
            height: parent.height

            Words {
                visible: !window.todo && !Notebook.name
                anchors.centerIn: parent
                width: Math.min(340, parent.width - 40)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: qsTr("Choose a note, or press + to write a new one. They are plain files in Documents, in the folder Notes.")
                color: Theme.soft
            }

            // All tasks of all notes.
            ListView {
                visible: window.todo
                anchors.fill: parent
                anchors.margins: 20
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: window.todo ? [...Notebook.tasks].sort((a, b) => a.done - b.done) : []
                header: Words {
                    bottomPadding: 14
                    text: qsTr("To do")
                    font.pixelSize: 26
                    font.bold: true
                }

                delegate: Rectangle {
                    id: task

                    required property var modelData

                    width: ListView.view.width
                    height: 50
                    radius: 12
                    color: over.containsMouse ? Theme.dip : "transparent"
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: modelData.text
                    Accessible.checked: modelData.done
                    Accessible.onPressAction: Notebook.tick(modelData)

                    Rectangle {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: 11
                        color: task.modelData.done ? Theme.accent : "transparent"
                        border.width: 2
                        border.color: Theme.accent
                    }

                    Words {
                        x: 48
                        y: 7
                        width: parent.width - 60
                        text: task.modelData.text
                        font.strikeout: task.modelData.done
                        color: task.modelData.done ? Theme.soft : Theme.text
                        font.pixelSize: 15
                    }

                    Words {
                        x: 48
                        y: 28
                        text: task.modelData.note
                        color: Theme.soft
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: over

                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Notebook.tick(task.modelData)
                    }
                }
            }

            Item {
                visible: !window.todo && Notebook.name !== ""
                anchors.fill: parent

                TextInput {
                    id: name

                    x: 28
                    y: 20
                    width: parent.width - 56 - keys.width
                    clip: true
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.letters
                    font.pixelSize: 24
                    font.bold: true
                    Accessible.name: qsTr("Name of the note")
                    onEditingFinished: Notebook.rename(text)
                }

                Row {
                    id: keys

                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    y: 14
                    spacing: 2

                    TextKey {
                        text: qsTr("Add a task")
                        onUsed: {
                            const begin = page.text.lastIndexOf("\n", page.cursorPosition - 1) + 1;
                            page.insert(begin, "- [ ] ");
                            page.forceActiveFocus();
                        }
                    }

                    TextKey {
                        text: window.sure ? qsTr("Yes, to the bin") : qsTr("Delete")
                        chosen: window.sure
                        onUsed: {
                            if (window.sure)
                                Notebook.bin();
                            window.sure = !window.sure;
                        }
                    }
                }

                Flickable {
                    id: flick

                    anchors.fill: parent
                    anchors.topMargin: 66
                    anchors.bottomMargin: 36
                    contentHeight: page.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    WholeText {
                        id: whole
                    }

                    TextEdit {
                        id: page

                        x: 28
                        width: Math.min(flick.width - 56, 760)
                        height: Math.max(implicitHeight, flick.height)
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        color: Theme.text
                        selectionColor: Theme.accent
                        font.family: Theme.letters
                        font.pixelSize: 16
                        Accessible.name: qsTr("Text of the note")
                        onTextChanged: {
                            const words = whole.of(textDocument);
                            if (Notebook.name && words !== Notebook.text)
                                Notebook.write(words);
                        }
                        // The line that is written stays on the screen.
                        onCursorRectangleChanged: {
                            if (cursorRectangle.y < flick.contentY)
                                flick.contentY = cursorRectangle.y;
                            else if (cursorRectangle.y + cursorRectangle.height > flick.contentY + flick.height)
                                flick.contentY = cursorRectangle.y + cursorRectangle.height - flick.height;
                        }
                        // After a task comes the next task; an empty one ends the list.
                        Keys.onReturnPressed: event => {
                            const begin = text.lastIndexOf("\n", cursorPosition - 1) + 1;
                            const line = text.slice(begin, cursorPosition);
                            if (/^\s*- \[[ xX]\] $/.test(line))
                                remove(begin, cursorPosition);
                            else if (/^\s*- \[[ xX]\] /.test(line))
                                insert(cursorPosition, "\n- [ ] ");
                            else
                                event.accepted = false;
                        }
                    }
                }

            }

            Words {
                visible: !window.todo
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                x: 28
                width: parent.width - 56
                text: Notebook.trouble || (!Notebook.name ? "" : Notebook.dirty ? qsTr("Saving…") : qsTr("Saved"))
                color: Notebook.trouble ? Theme.sun : Theme.soft
                font.pixelSize: 12
            }
        }

        IpcHandler {
            target: "program"

            function create(): void {
                Notebook.create();
            }

            function write(text: string): void {
                page.text = text;
            }

            function todo(): void {
                window.todo = true;
            }

            function state(): string {
                return `${Notebook.all.length} ${Notebook.tasks.length} ${Notebook.dirty ? "writing" : "saved"} ${Notebook.trouble ? "trouble" : "good"}`;
            }
        }
    }
}
