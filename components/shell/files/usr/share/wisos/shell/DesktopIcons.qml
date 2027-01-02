import QtQuick
import Quickshell
import org.kde.kirigami as Kirigami
import org.kde.private.desktopcontainment.folder as Folder
import org.wisos.copies
import "desk.js" as Rules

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

    // What the list of stacks is made of; only read while they are wanted.
    property var rows: []
    property string pile: ""

    function count(): void {
        const found = [];
        for (let i = 0; i < lines.count; i++) {
            const one = lines.objectAt(i);
            if (one)
                found.push({
                    row: one.index,
                    name: nameOf(one.model.url),
                    title: one.model.display,
                    icon: one.model.decoration,
                    isDir: one.model.isDir === true
                });
        }
        rows = found;
    }

    function nameOf(url: var): string {
        return decodeURIComponent(String(url ?? "").split("/").pop());
    }

    // After a restart KDE's part keeps a general icon for programs, so theirs is looked up.
    // A copy on the desktop can have another file name, so its title counts too.
    function iconOf(name: string, title: string, other: var): var {
        if (!name.endsWith(".desktop"))
            return other;
        // The list of programs is read a moment later than this; reading it here makes this look again.
        const all = DesktopEntries.applications.values;
        return (DesktopEntries.byId(name.slice(0, -8)) ?? all.find(one => one.name === title))?.icon || other;
    }

    Instantiator {
        id: lines

        active: Desk.tidy
        model: files
        onObjectAdded: later.restart()
        onObjectRemoved: later.restart()

        delegate: QtObject {
            required property int index
            required property var model
        }
    }

    Timer {
        id: later

        interval: 60
        onTriggered: icons.count()
    }

    component Spot: Rectangle {
        id: spot

        required property string name
        required property var source
        property int more: 0
        property bool selected: false
        signal picked
        signal used
        signal menu(int modifiers)

        width: icons.cell - 8
        height: icons.cell - 8
        radius: 12
        color: selected ? Qt.alpha(Theme.accent, 0.35) : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: name
        Accessible.onPressAction: used()

        // Two more behind it: this is a stack.
        Repeater {
            model: spot.more > 1 ? 2 : 0

            Rectangle {
                required property int index

                anchors.centerIn: picture
                width: 46
                height: 46
                radius: 10
                rotation: index ? 9 : -9
                color: Qt.alpha(Theme.water, 0.55)
                border.color: Theme.edge
            }
        }

        Kirigami.Icon {
            id: picture

            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            width: 52
            height: 52
            source: spot.source
        }

        // So that the name can be read on a light picture too.
        Rectangle {
            anchors.horizontalCenter: label.horizontalCenter
            anchors.top: label.top
            anchors.topMargin: -1
            width: Math.min(parent.width, label.contentWidth + 12)
            height: label.contentHeight + 3
            radius: 7
            color: "#73101828"
        }

        Text {
            id: label

            anchors.top: picture.bottom
            anchors.topMargin: 4
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: spot.name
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
                spot.picked();
                if (mouse.button === Qt.RightButton)
                    spot.menu(mouse.modifiers);
                else if (spot.more || Qt.styleHints.singleClickActivation)
                    spot.used();
            }
            onDoubleClicked: mouse => {
                if (mouse.button === Qt.LeftButton && !spot.more && !Qt.styleHints.singleClickActivation)
                    spot.used();
            }
        }
    }

    function pick(row: int): void {
        files.clearSelection();
        if (row >= 0)
            files.setSelected(row);
    }

    delegate: Spot {
        required property int index
        required property var model

        visible: !Desk.tidy
        name: model.display
        source: icons.iconOf(icons.nameOf(model.url), model.display, model.decoration)
        selected: model.selected
        onPicked: icons.pick(index)
        onUsed: files.run(index)
        onMenu: modifiers => files.openContextMenu(null, modifiers)
    }

    GridView {
        parent: icons
        anchors.fill: parent
        visible: Desk.tidy
        flow: GridView.FlowTopToBottom
        cellWidth: icons.cell
        cellHeight: icons.cell
        interactive: false
        model: Desk.tidy ? Rules.stacks(icons.rows, icons.pile) : []

        delegate: Spot {
            required property var modelData
            readonly property string stack: modelData.stack ?? ""

            name: stack ? qsTr("%1 (%2)").arg(({
                    pictures: qsTr("Pictures"),
                    films: qsTr("Films"),
                    music: qsTr("Music"),
                    texts: qsTr("Documents"),
                    packed: qsTr("Packed files"),
                    others: qsTr("Other files")
                })[stack]).arg(modelData.count) : modelData.title
            source: stack ? modelData.icon : icons.iconOf(modelData.name, modelData.title, modelData.icon)
            more: modelData.count ?? 0
            selected: stack !== "" && modelData.open
            onPicked: icons.pick(stack ? -1 : modelData.row)
            onUsed: {
                if (stack)
                    icons.pile = icons.pile === stack ? "" : stack;
                else
                    files.run(modelData.row);
            }
            onMenu: modifiers => {
                if (!stack)
                    files.openContextMenu(null, modifiers);
            }
        }
    }
}
