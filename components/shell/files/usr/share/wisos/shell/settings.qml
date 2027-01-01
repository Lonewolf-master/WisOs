//@ pragma UseQApplication
//@ pragma AppId wisos-settings
// Settings of WisOs: our pages, with KDE's and Linux's tools behind them.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        property string page: Quickshell.env("WISOS_PAGE") || "general"
        readonly property var found: Sections.find(search.text)
        // While searching, the first hit is shown, unless the chosen page is among them.
        readonly property var shown: found.find(one => one.id === page) ?? found[0] ?? null

        title: shown ? qsTr("%1 · Settings").arg(shown.name) : qsTr("Settings")
        implicitWidth: 940
        implicitHeight: 640
        minimumSize: Qt.size(620, 420)
        color: Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()

        Rectangle {
            id: side

            width: Math.min(290, parent.width * 0.4)
            height: parent.height
            color: Theme.dip

            Rectangle {
                id: box

                x: 12
                y: 12
                width: parent.width - 24
                height: 40
                radius: 12
                color: Theme.water
                border.width: search.activeFocus ? 2 : 0
                border.color: Theme.sun

                TextInput {
                    id: search

                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    focus: true
                    activeFocusOnTab: true
                    clip: true
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.letters
                    font.pixelSize: 15
                    Accessible.role: Accessible.EditableText
                    Accessible.name: hint.text
                    Keys.onEscapePressed: text = ""
                    Keys.onDownPressed: pages.forceActiveFocus()

                    Words {
                        id: hint

                        visible: !search.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Find a setting")
                        color: Theme.soft
                    }
                }
            }

            ListView {
                id: pages

                anchors.top: box.bottom
                anchors.topMargin: 10
                anchors.bottom: parent.bottom
                x: 12
                width: parent.width - 24
                clip: true
                spacing: 2
                bottomMargin: 12
                boundsBehavior: Flickable.StopAtBounds
                model: window.found

                delegate: SettingsRow {
                    id: entry

                    required property var modelData
                    required property int index

                    text: modelData.name
                    sign: modelData.sign
                    chosen: modelData === window.shown
                    leads: false
                    onUsed: window.page = modelData.id
                    Keys.onDownPressed: pages.incrementCurrentIndex()
                    Keys.onUpPressed: entry.index ? pages.decrementCurrentIndex() : search.forceActiveFocus()
                }
            }

            Words {
                visible: window.found.length === 0
                anchors.top: box.bottom
                anchors.topMargin: 20
                x: 24
                width: parent.width - 48
                wrapMode: Text.Wrap
                text: qsTr("Nothing found. Try another word.")
                color: Theme.soft
            }
        }

        Flickable {
            id: sheet

            anchors.left: side.right
            anchors.right: parent.right
            height: parent.height
            contentHeight: inside.height + 48
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: inside

                x: 28
                y: 24
                width: Math.min(sheet.width - 56, 620)
                spacing: 16

                Words {
                    width: parent.width
                    text: window.shown?.name ?? ""
                    font.pixelSize: 26
                    font.bold: true
                }

                SettingsPart {
                    id: part

                    visible: name
                    width: parent.width
                    name: window.shown?.own ?? ""
                }

                Column {
                    width: parent.width

                    Repeater {
                        model: Choices.of(window.shown?.id ?? "")

                        ChoiceRow {
                            required property var modelData

                            one: modelData
                        }
                    }

                    Words {
                        visible: text
                        text: Choices.trouble
                        color: Theme.sun
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: window.shown?.rows.filter(one => Sections.there(one)) ?? []

                        SettingsRow {
                            required property var modelData

                            text: modelData.name
                            onUsed: Sections.open(modelData)
                        }
                    }
                }
            }
        }

        IpcHandler {
            target: "settings"

            function page(id: string): void {
                search.text = "";
                window.page = id;
            }

            function find(words: string): void {
                search.text = words;
            }

            function choices(): int {
                return Choices.of(window.shown?.id ?? "").length;
            }

            function choose(id: string, option: string): void {
                Choices.set(id, option);
            }

            function messages(program: string, how: string): void {
                // Quickshell's own command takes the word "show".
                Senders.set(program, how === "shown" ? "show" : how);
            }

            function press(part: string, what: string): void {
                Shortcuts.waits = part + "/" + what;
            }

            function screen(name: string, what: string, to: string): void {
                Quick.setScreen(name, what, to);
            }

            function state(): string {
                return `${window.shown?.id ?? "nothing"} ${window.found.length} ${part.status === Loader.Error ? "broken" : "good"}`;
            }
        }
    }
}
