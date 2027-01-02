//@ pragma UseQApplication
//@ pragma AppId wisos-devices
// Wis Devices: the parts of this PC, whether they work, and what went wrong.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        property bool problems: false
        property bool copied: false
        readonly property string words: search.text.toLowerCase()
        readonly property var order: Object.keys(Hardware.kinds)
        // Each group starts with its name; a part that does not work comes first.
        readonly property var parts: {
            const all = Hardware.parts.filter(one => !words || `${one.name} ${one.maker} ${one.driver} ${Hardware.kinds[one.kind]}`.toLowerCase().includes(words));
            all.sort((a, b) => (b.state === "bad") - (a.state === "bad") || order.indexOf(a.kind) - order.indexOf(b.kind) || a.name.localeCompare(b.name));
            return all.map((one, place) => Object.assign({
                    title: one.state === "bad" ? place ? "" : qsTr("Does not work") : all[place - 1]?.kind === one.kind && all[place - 1].state !== "bad" ? "" : Hardware.kinds[one.kind]
                }, one));
        }
        readonly property var troubles: Hardware.troubles.filter(one => !words || `${one.who} ${one.what}`.toLowerCase().includes(words))
        readonly property int bad: Hardware.parts.filter(one => one.state === "bad").length

        title: qsTr("Devices")
        implicitWidth: 760
        implicitHeight: 620
        minimumSize: Qt.size(520, 380)
        color: Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()
        Component.onCompleted: Hardware.look()

        Shortcut {
            sequences: ["Ctrl+F"]
            onActivated: search.input.forceActiveFocus()
        }
        Shortcut {
            sequences: ["F5"]
            onActivated: Hardware.look()
        }

        Row {
            id: head

            x: 14
            y: 12
            spacing: 6

            TextKey {
                text: qsTr("Devices")
                implicitHeight: 40
                chosen: !window.problems
                activeFocusOnTab: true
                Keys.onReturnPressed: used()
                onUsed: window.problems = false
            }

            TextKey {
                text: Hardware.troubles.length ? qsTr("Problems (%1)").arg(Hardware.troubles.length) : qsTr("Problems")
                implicitHeight: 40
                chosen: window.problems
                activeFocusOnTab: true
                Keys.onReturnPressed: used()
                onUsed: window.problems = true
            }

            Field {
                id: search

                width: Math.max(140, window.width - 470)
                hint: qsTr("Find")
            }

            TextKey {
                text: window.copied ? qsTr("Copied") : qsTr("Copy the report")
                implicitHeight: 40
                enabled: !Hardware.busy && Hardware.parts.length > 0
                activeFocusOnTab: true
                Keys.onReturnPressed: used()
                onUsed: {
                    Quickshell.clipboardText = Hardware.report();
                    window.copied = true;
                }
            }
        }

        Words {
            id: about

            anchors.top: head.bottom
            anchors.topMargin: 12
            x: 18
            width: parent.width - 36
            wrapMode: Text.Wrap
            color: Theme.soft
            text: Hardware.trouble || (window.problems ? [qsTr("What the system and programs wrote since the PC started. Many lines are harmless; look here when something does not work."), Hardware.mine ? qsTr("Only your own programs are shown, because this user is not an administrator.") : ""].join(" ").trim() : window.bad ? qsTr("%n device(s) have no driver. An update or the firmware of the maker may help.", "", window.bad) : Hardware.parts.length ? qsTr("Every device that needs a driver has one.") : qsTr("Looking…"))
        }

        ListView {
            id: list

            anchors.top: about.bottom
            anchors.topMargin: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            x: 14
            width: parent.width - 28
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            activeFocusOnTab: true
            model: window.problems ? window.troubles : window.parts
            delegate: window.problems ? problem : part
        }

        Words {
            anchors.centerIn: list
            visible: !Hardware.busy && list.count === 0
            color: Theme.soft
            text: window.words ? qsTr("Nothing found.") : window.problems ? qsTr("No problems since the PC started.") : ""
        }

        Component {
            id: part

            Column {
                id: one

                required property var modelData

                width: list.width
                spacing: 4

                Words {
                    visible: one.modelData.title !== ""
                    topPadding: 10
                    leftPadding: 4
                    font.bold: true
                    text: one.modelData.title
                }

                Rectangle {
                    width: parent.width
                    height: 52
                    radius: 12
                    color: Theme.dip
                    Accessible.role: Accessible.ListItem
                    Accessible.name: `${one.modelData.name}, ${state.text}`

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.right: state.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter

                        Words {
                            width: parent.width
                            elide: Text.ElideRight
                            text: one.modelData.name || qsTr("Unknown device")
                        }

                        Words {
                            width: parent.width
                            elide: Text.ElideRight
                            color: Theme.soft
                            font.pixelSize: 12
                            text: [one.modelData.maker, one.modelData.driver ? qsTr("driver: %1").arg(one.modelData.driver) : "", one.modelData.code].filter(one => one).join(" · ")
                        }
                    }

                    Words {
                        id: state

                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        font.pixelSize: 13
                        font.bold: one.modelData.state === "bad"
                        color: one.modelData.state === "bad" ? Theme.text : Theme.soft
                        text: one.modelData.state === "good" ? qsTr("Works") : one.modelData.state === "bad" ? qsTr("No driver") : qsTr("Not in use")
                    }
                }
            }
        }

        Component {
            id: problem

            Rectangle {
                id: row

                required property var modelData

                width: list.width
                height: lines.height + 20
                radius: 12
                color: Theme.dip
                border.width: modelData.grave ? 2 : 0
                border.color: Theme.sun
                Accessible.role: Accessible.ListItem
                Accessible.name: `${modelData.who}: ${modelData.what}`

                Column {
                    id: lines

                    x: 14
                    y: 10
                    width: parent.width - 28
                    spacing: 2

                    Words {
                        width: parent.width
                        elide: Text.ElideRight
                        color: Theme.soft
                        font.pixelSize: 12
                        text: [row.modelData.who, Qt.formatTime(new Date(row.modelData.when * 1000), Qt.locale().timeFormat(Locale.ShortFormat)), row.modelData.count > 1 ? qsTr("%1 times").arg(row.modelData.count) : ""].filter(one => one).join(" · ")
                    }

                    Words {
                        width: parent.width
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: row.modelData.what
                    }
                }
            }
        }

        IpcHandler {
            target: "program"

            function state(): string {
                return [Hardware.busy ? "busy" : Hardware.trouble ? "trouble" : "good", Hardware.parts.length, window.bad, Hardware.troubles.length, Hardware.mine ? "mine" : "all"].join(" ");
            }

            function look(problems: bool): void {
                window.problems = problems;
            }
        }
    }
}
