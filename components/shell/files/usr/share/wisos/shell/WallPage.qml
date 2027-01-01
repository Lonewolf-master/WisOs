import QtQuick

// Settings, Privacy: the firewall in plain words.
Column {
    id: page

    readonly property var doors: [["phone", qsTr("My phone may find this PC"), qsTr("For “Connect my phone”")], ["files", qsTr("Others may open my shared folders"), qsTr("For shared folders in the network")], ["terminal", qsTr("Sign in from another PC"), qsTr("For people who use SSH")], ["printers", qsTr("Others may use my printer"), qsTr("For a printer that is shared")]]

    spacing: 4
    Component.onCompleted: Wall.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    Words {
        width: page.width
        topPadding: 10
        text: qsTr("Firewall")
        font.pixelSize: 17
        font.bold: true
    }

    Note {
        text: qsTr("It keeps others in your network out of this PC. Your own programs reach the internet as before.")
    }

    Switch {
        width: page.width
        name: qsTr("Firewall")
        sign: "security-high"
        there: Wall.known && !Wall.busy
        on: Wall.on
        onUsed: Wall.set(Wall.on ? "off" : "on")
    }

    Note {
        visible: Wall.known && !Wall.on
        text: qsTr("Everybody in the same network can now reach this PC. In a café or hotel this is not safe.")
        color: Theme.sun
    }

    Note {
        visible: text
        text: Wall.trouble
        color: Theme.sun
    }

    Repeater {
        model: page.doors

        Switch {
            required property var modelData
            readonly property string which: modelData[0]

            width: page.width
            name: modelData[1]
            detail: modelData[2]
            sign: ""
            there: Wall.known && Wall.on && !Wall.busy
            on: Wall.open.includes(which)
            onUsed: Wall.set(on ? which + "-" : which)
        }
    }

    Note {
        visible: Wall.others.length > 0
        text: qsTr("Also set, by you or a program:") + "\n" + Wall.others.join("\n")
    }
}
