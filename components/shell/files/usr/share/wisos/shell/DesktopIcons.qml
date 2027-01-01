import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.private.desktopcontainment.folder as Folder

// The files on the desktop. KDE's own part does the work: opening, sorting, its
// right-click menu. It is private to KDE, so an update can change it: our test shows that.
GridView {
    id: icons

    readonly property int cell: 108

    flow: GridView.FlowTopToBottom
    cellWidth: cell
    cellHeight: cell
    interactive: false
    model: Folder.FolderModel {
        id: files

        url: "desktop:/"
        parseDesktopFiles: true
        sortDirsFirst: true
        previews: false
    }

    // Only with this does KDE's part look inside the files for their own icons.
    Folder.ItemViewAdapter {
        id: view

        adapterView: icons
        adapterModel: files
        adapterIconSize: 52
        adapterVisibleArea: Qt.rect(icons.contentX, icons.contentY, icons.width, icons.height)
        Component.onCompleted: files.viewAdapter = view
    }

    // At a restart KDE's part can be asked before the places are known, and then
    // keeps a general icon. So once more, shortly after.
    Timer {
        interval: 1500
        running: true
        onTriggered: files.refresh()
    }

    // The free place of the desktop.
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            files.clearSelection();
            if (mouse.button === Qt.RightButton)
                files.openContextMenu(null, mouse.modifiers);
        }
    }

    delegate: Rectangle {
        id: file

        required property int index
        required property var model

        width: icons.cell - 8
        height: icons.cell - 8
        radius: 12
        color: model.selected ? Qt.alpha(Theme.accent, 0.35) : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: model.display
        Accessible.onPressAction: files.run(index)

        Kirigami.Icon {
            id: picture

            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            width: 52
            height: 52
            source: file.model.decoration
        }

        Text {
            anchors.top: picture.bottom
            anchors.topMargin: 4
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: file.model.display
            textFormat: Text.PlainText
            color: "white"
            style: Text.Outline
            styleColor: "#80000000"
            font.pixelSize: 12
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                files.clearSelection();
                files.setSelected(file.index);
                if (mouse.button === Qt.RightButton)
                    files.openContextMenu(null, mouse.modifiers);
                else if (Qt.styleHints.singleClickActivation)
                    files.run(file.index);
            }
            onDoubleClicked: mouse => {
                if (mouse.button === Qt.LeftButton && !Qt.styleHints.singleClickActivation)
                    files.run(file.index);
            }
        }
    }
}
