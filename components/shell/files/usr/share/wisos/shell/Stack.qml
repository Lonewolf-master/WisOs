import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.private.desktopcontainment.folder as Folder
import org.wisos.copies

// A folder of the Dock, opened: its newest files. KDE's own part reads and opens them.
Column {
    id: stack

    property string folder: ""

    signal done

    spacing: 8

    Folder.FolderModel {
        id: files

        url: stack.folder
        // By time, the newest first.
        sortMode: 2
        sortDesc: true
        sortDirsFirst: false
        previews: false
    }

    Words {
        width: parent.width
        text: Desk.folderName(stack.folder)
        font.pixelSize: 19
        font.bold: true
    }

    Words {
        visible: grid.count === 0
        text: qsTr("Nothing in here.")
        color: Theme.soft
    }

    GridView {
        id: grid

        width: parent.width
        height: Math.min(4, Math.ceil(count / 3)) * cellHeight
        cellWidth: width / 3
        cellHeight: 92
        clip: true
        model: files

        delegate: Rectangle {
            id: file

            required property int index
            required property var model

            width: grid.cellWidth - 4
            height: grid.cellHeight - 4
            radius: 12
            color: area.containsMouse ? Theme.dip : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: model.display
            Accessible.onPressAction: area.clicked(null)

            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                width: 40
                height: 40
                source: file.model.decoration
            }

            Words {
                x: 4
                y: 52
                width: parent.width - 8
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: file.model.display
                font.pixelSize: 12
            }

            MouseArea {
                id: area

                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    files.run(file.index);
                    stack.done();
                }
            }
        }
    }

    Row {
        spacing: 2

        TextKey {
            text: qsTr("Open the folder")
            onUsed: {
                stack.done();
                Actions.folder(stack.folder);
            }
        }

        TextKey {
            text: qsTr("Take out of the Dock")
            onUsed: {
                stack.done();
                Desk.dropFolder(stack.folder);
            }
        }
    }
}
