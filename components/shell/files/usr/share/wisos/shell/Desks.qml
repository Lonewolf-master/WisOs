import QtQuick

// Desktops, and how windows and files stand on them.
Column {
    id: desks

    signal panel(string what)

    spacing: 6
    Component.onCompleted: Desk.refresh()

    Repeater {
        model: Desk.desktops

        Row {
            id: row

            required property var modelData

            width: parent.width

            Rectangle {
                width: parent.width - 84
                height: 40
                radius: 10
                color: row.modelData.here ? Theme.dip : "transparent"

                TextInput {
                    id: name

                    anchors.fill: parent
                    anchors.leftMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    text: row.modelData.name
                    color: Theme.text
                    font.family: Theme.letters
                    font.pixelSize: 15
                    font.bold: row.modelData.here
                    maximumLength: 40
                    selectByMouse: true
                    clip: true
                    Accessible.name: qsTr("Name of desktop %1").arg(row.modelData.index + 1)
                    onAccepted: {
                        Desk.rename(row.modelData.id, text);
                        focus = false;
                    }
                }
            }

            RoundKey {
                name: qsTr("Go to %1").arg(row.modelData.name)
                sign: "go-next"
                enabled: !row.modelData.here
                onUsed: Desk.go(row.modelData.id)
            }

            RoundKey {
                name: qsTr("Remove %1. Its windows move to another desktop.").arg(row.modelData.name)
                sign: "edit-delete-remove"
                enabled: Desk.desktops.length > 1
                onUsed: Desk.remove(row.modelData.index)
            }
        }
    }

    Row {
        spacing: 2

        TextKey {
            text: qsTr("One more")
            onUsed: Desk.add()
        }

        TextKey {
            text: qsTr("See them all")
            onUsed: Actions.allDesktops()
        }

        TextKey {
            text: qsTr("Hot corners…")
            onUsed: desks.panel("corners")
        }
    }

    Switch {
        name: qsTr("Menu bar on top")
        sign: "application-menu"
        on: Desk.bar
        detail: qsTr("Programs show their menus there")
        onUsed: Desk.set("bar", !Desk.bar)
    }

    Switch {
        name: qsTr("Stage")
        sign: "view-list-icons"
        on: Desk.stage
        detail: qsTr("One piece of work, the others at the side")
        onUsed: Desk.set("stage", !Desk.stage)
    }

    Switch {
        name: qsTr("Full screen on its own desktop")
        sign: "view-fullscreen"
        on: Desk.fullscreen
        onUsed: Desk.toggleFullscreen()
    }

    Switch {
        name: qsTr("Stack the files on the desktop")
        sign: "view-group"
        on: Desk.tidy
        detail: qsTr("Pictures, music and so on")
        onUsed: Desk.set("tidy", !Desk.tidy)
    }

    Switch {
        name: qsTr("Tab at the side")
        sign: "view-statistics"
        on: Desk.side
        more: true
        detail: qsTr("Battery, memory and more at a glance")
        onUsed: Desk.set("side", !Desk.side)
        onOpened: desks.panel("side")
    }

    TextKey {
        text: qsTr("Shape of the Island…")
        onUsed: desks.panel("island")
    }

    TextKey {
        text: qsTr("Add a folder to the Dock…")
        onUsed: Desk.chooseFolder()
    }
}
