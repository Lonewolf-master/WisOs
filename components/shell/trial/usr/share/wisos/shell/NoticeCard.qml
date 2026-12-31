import QtQuick

Rectangle {
    id: card

    required property var notice

    width: 340
    height: words.implicitHeight + 28
    radius: 18
    color: Theme.dark ? "#f01c212c" : "#f8ffffff"
    border.color: Theme.edge
    border.width: 1
    Accessible.role: Accessible.AlertMessage
    Accessible.name: `${notice?.appName}: ${notice?.summary}`
    Accessible.description: notice?.body ?? ""

    Column {
        id: words

        x: 16
        y: 14
        width: parent.width - 32
        spacing: 4

        Text {
            text: card.notice?.appName ?? ""
            textFormat: Text.PlainText
            color: Theme.text
            opacity: 0.6
            font.pixelSize: 11
        }

        Text {
            width: parent.width - 24
            text: card.notice?.summary ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.text
            font.pixelSize: 13
            font.bold: true
        }

        Text {
            visible: text !== ""
            width: parent.width
            text: card.notice?.body ?? ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Theme.text
            font.pixelSize: 12
        }

        Row {
            visible: (card.notice?.actions.length ?? 0) > 0
            topPadding: 6
            spacing: 8

            Repeater {
                model: card.notice?.actions.slice(0, 3) ?? []

                IslandButton {
                    required property var modelData

                    width: 92
                    height: 28
                    text: modelData.text
                    onUsed: modelData.invoke()
                }
            }
        }
    }

    Text {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 12
        text: "✕"
        color: Theme.text
        font.pixelSize: 13
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Close message")
        Accessible.onPressAction: card.notice.dismiss()

        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            onClicked: card.notice.dismiss()
        }
    }
}
