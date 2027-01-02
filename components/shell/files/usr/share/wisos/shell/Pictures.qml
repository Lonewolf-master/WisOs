import QtQuick

// Choosing the picture behind everything.
Column {
    id: pictures

    signal done

    spacing: 12

    Words {
        text: qsTr("Wallpaper")
        font.pixelSize: 19
        font.bold: true
    }

    Grid {
        columns: 2
        spacing: 10

        Repeater {
            // Nothing is kept in memory while it is closed.
            model: pictures.visible ? Picture.all : []

            Rectangle {
                id: one

                required property string modelData
                readonly property bool used: modelData === Picture.now

                width: (pictures.width - 10) / 2
                height: width * 9 / 16
                radius: 6
                color: Theme.dip
                border.width: used ? 3 : 0
                border.color: Theme.accent
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.split("/")[4]
                Accessible.checked: used
                Accessible.onPressAction: Picture.use(modelData)

                Image {
                    anchors.fill: parent
                    anchors.margins: one.used ? 5 : 0
                    source: "file://" + one.modelData
                    // Only as large in memory as it is shown.
                    sourceSize: Qt.size(160, 90)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: Picture.use(one.modelData)
                }
            }
        }
    }

    TextKey {
        text: qsTr("Your own picture…")
        onUsed: {
            pictures.done();
            Picture.choose();
        }
    }
}
