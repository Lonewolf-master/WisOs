import QtQuick

// What happens when the mouse is pushed into a corner. A click goes to the next choice.
Column {
    id: corners

    readonly property var choices: [["none", qsTr("Nothing")], ["windows", qsTr("All windows")], ["desktops", qsTr("All desktops")], ["program", qsTr("This program's windows")], ["desk", qsTr("The desktop")], ["lock", qsTr("Lock the screen")]]

    spacing: 8
    Component.onCompleted: Desk.refresh()

    Words {
        width: parent.width
        wrapMode: Text.Wrap
        text: qsTr("Push the mouse into a corner of the screen. Click a corner here to change it.")
        color: Theme.soft
        font.pixelSize: 13
    }

    Grid {
        width: parent.width
        columns: 2
        spacing: 8

        Repeater {
            model: [["topleft", qsTr("Top left")], ["topright", qsTr("Top right")], ["bottomleft", qsTr("Bottom left")], ["bottomright", qsTr("Bottom right")]]

            Rectangle {
                id: corner

                required property var modelData
                readonly property int now: Math.max(0, corners.choices.findIndex(one => one[0] === Desk.corners[modelData[0]]))

                function next(): void {
                    Desk.setCorner(modelData[0], corners.choices[(now + 1) % corners.choices.length][0]);
                }

                width: (corners.width - 8) / 2
                height: 78
                radius: 14
                color: Theme.dip
                Accessible.role: Accessible.Button
                Accessible.name: modelData[1]
                Accessible.description: does.text
                Accessible.onPressAction: next()

                Words {
                    x: 12
                    y: 12
                    text: corner.modelData[1]
                    color: Theme.soft
                    font.pixelSize: 12
                }

                Words {
                    id: does

                    x: 12
                    y: 32
                    width: parent.width - 24
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    text: corners.choices[corner.now][1]
                    font.bold: corner.now > 0
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: corner.next()
                }
            }
        }
    }
}
