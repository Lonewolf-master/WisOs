import QtQuick
import org.kde.draganddrop as DragDrop
import org.kde.kirigami as Kirigami
import org.kde.private.desktopcontainment.folder as Folder
import org.wisos.copies

// One folder as a grid, a list, a column or a gallery. KDE's engine reads it and does
// all work on files: copying, moving, the bin, undoing. Nothing here touches a file.
FocusScope {
    id: view

    property string url: ""
    property string shape: "grid"
    property bool hidden: false
    property int sortBy: 0
    property bool backwards: false
    property int current: -1
    // Where a selection with Shift begins.
    property int anchor: -1
    property int renaming: -1
    property int chosen: 0
    readonly property alias count: rows.count
    // Only choosing: nothing is opened, moved or thrown away. What does not fit is pale.
    property bool picking: false
    property var fits: null
    readonly property string error: files.errorString
    readonly property bool reading: files.status === Folder.FolderModel.Listing
    readonly property bool list: shape === "list" || shape === "column"
    readonly property Item face: list ? lines : grid

    // A folder to go into, and the file that is looked at now.
    signal enter(string url)
    signal looked(string url, var model)
    signal peek
    signal touched
    signal picked

    function suits(model: var): bool {
        return !fits || fits(model);
    }

    function urlAt(row: int): string {
        return String(rows.objectAt(row)?.model.url ?? "");
    }

    function modelAt(row: int): var {
        return rows.objectAt(row)?.model ?? null;
    }

    function select(row: int, modifiers: int): void {
        if (row < 0 || row >= count)
            return;
        if (picking && !suits(modelAt(row))) {
            clear();
            current = row;
            return;
        }
        if (modifiers & Qt.ShiftModifier && anchor >= 0) {
            files.clearSelection();
            files.setRangeSelected(Math.min(anchor, row), Math.max(anchor, row));
        } else if (modifiers & Qt.ControlModifier) {
            files.toggleSelected(row);
            anchor = row;
        } else {
            files.clearSelection();
            files.setSelected(row);
            anchor = row;
        }
        current = row;
        face.positionViewAtIndex(row, GridView.Contain);
        looked(urlAt(row), modelAt(row));
    }

    function selectAll(): void {
        if (count)
            files.setRangeSelected(0, count - 1);
    }

    function clear(): void {
        files.clearSelection();
        current = -1;
        anchor = -1;
        looked("", null);
    }

    function selected(): var {
        return Array.from({
            length: count
        }, (_, row) => row).filter(row => files.isSelected(row)).map(urlAt);
    }

    function openRow(row: int): void {
        const one = modelAt(row);
        if (!one)
            return;
        if (one.isDir)
            enter(String(one.linkDestinationUrl || one.url));
        else if (!picking)
            files.run(row);
        else if (suits(one))
            picked();
    }

    // The engine's own actions know what is allowed here, so they are asked first.
    function act(name: string): void {
        if (picking)
            return;
        files.updateActions();
        const action = files.action(name);
        if (action?.enabled)
            action.trigger();
    }

    function copy(): void {
        files.updateActions();
        files.copy();
    }

    function cut(): void {
        if (picking)
            return;
        files.updateActions();
        files.cut();
    }

    function paste(): void {
        if (picking)
            return;
        files.updateActions();
        files.paste();
    }

    function newFolder(): void {
        files.createFolder();
    }

    function refresh(): void {
        files.refresh();
    }

    function rename(row: int): void {
        if (row >= 0)
            renaming = row;
    }

    function finishRename(name: string): void {
        const row = renaming;
        renaming = -1;
        forceActiveFocus();
        // A name cannot hold a slash, and an empty one is a slip.
        if (row >= 0 && name.trim() && !name.includes("/") && name !== modelAt(row)?.display)
            files.rename(row, name);
    }

    onUrlChanged: {
        current = -1;
        anchor = -1;
        renaming = -1;
    }

    Keys.onPressed: event => {
        const across = shape === "grid" ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1;
        const go = ({
                [Qt.Key_Right]: list ? 0 : 1,
                [Qt.Key_Left]: list ? 0 : -1,
                [Qt.Key_Down]: shape === "gallery" ? 0 : across,
                [Qt.Key_Up]: shape === "gallery" ? 0 : -across
            })[event.key];
        event.accepted = true;
        if (go && !(event.modifiers & Qt.AltModifier))
            select(current < 0 ? 0 : Math.max(0, Math.min(count - 1, current + go)), event.modifiers & Qt.ShiftModifier);
        else if (event.key === Qt.Key_Home)
            select(0, event.modifiers & Qt.ShiftModifier);
        else if (event.key === Qt.Key_End)
            select(count - 1, event.modifiers & Qt.ShiftModifier);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            !picking && files.hasSelection() && !modelAt(current)?.isDir ? files.runSelected() : openRow(current);
        else if (event.key === Qt.Key_Space)
            peek();
        else if (event.key === Qt.Key_F2 && !picking)
            rename(current);
        else if (event.key === Qt.Key_Delete)
            act(event.modifiers & Qt.ShiftModifier ? "del" : "trash");
        else if (event.matches(StandardKey.Copy))
            copy();
        else if (event.matches(StandardKey.Cut))
            cut();
        else if (event.matches(StandardKey.Paste))
            paste();
        else if (event.matches(StandardKey.Undo) && !picking)
            files.undo();
        else if (event.matches(StandardKey.SelectAll))
            selectAll();
        else if (event.text && /^[^\s\x00-\x1f]$/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)))
            jump(event.text);
        else
            event.accepted = false;
    }

    // Typing a few letters goes to the first name that begins with them.
    property string typed: ""

    function jump(letter: string): void {
        typed += letter.toLowerCase();
        typing.restart();
        for (let row = 0; row < count; row++) {
            if (String(modelAt(row)?.display).toLowerCase().startsWith(typed)) {
                select(row, 0);
                return;
            }
        }
    }

    Timer {
        id: typing

        interval: 900
        onTriggered: view.typed = ""
    }

    Folder.FolderModel {
        id: files

        url: view.url
        sortMode: view.sortBy
        sortDesc: view.backwards
        sortDirsFirst: true
        showHiddenFiles: view.hidden
        // Small pictures of photos, films and PDF files, made once and kept by the system.
        previews: true
        onSelectionChanged: {
            let found = 0;
            for (let row = 0; row < rows.count; row++)
                found += files.isSelected(row) ? 1 : 0;
            view.chosen = found;
        }
        onRequestRename: view.rename(view.current)
    }

    Folder.ItemViewAdapter {
        id: adapter

        adapterView: view.face
        adapterModel: files
        adapterIconSize: view.shape === "gallery" ? 96 : view.list ? 24 : 64
        adapterVisibleArea: Qt.rect(view.face.contentX, view.face.contentY, view.face.width, view.face.height)
        Component.onCompleted: files.viewAdapter = adapter
    }

    // The rows themselves, so that they can be asked also when they are not on the screen.
    Instantiator {
        id: rows

        model: files

        delegate: QtObject {
            required property int index
            required property var model
        }
    }

    DragDrop.DropArea {
        id: drop

        anchors.fill: parent
        enabled: !view.picking
        onDrop: event => files.drop(drop, event, -1)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            view.forceActiveFocus();
            view.touched();
            view.clear();
            if (mouse.button === Qt.RightButton && !view.picking)
                files.openContextMenu(null, mouse.modifiers);
        }
    }

    component Spot: DragDrop.DropArea {
        id: spot

        required property int index
        required property var model
        property bool over: false

        enabled: model.isDir && !view.picking
        onDragEnter: over = true
        onDragLeave: over = false
        onDrop: event => {
            over = false;
            files.drop(spot, event, index);
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: view.list ? 8 : 12
            color: spot.model.selected ? Qt.alpha(Theme.accent, 0.28) : mouse.containsMouse || spot.over ? Theme.dip : "transparent"
            border.width: spot.index === view.current && view.activeFocus ? 2 : 0
            border.color: Theme.sun
        }

        Kirigami.Icon {
            id: picture

            x: view.list ? 10 : (parent.width - width) / 2
            y: view.list ? (parent.height - height) / 2 : 10
            width: view.shape === "gallery" ? 84 : view.list ? 24 : 64
            height: width
            source: spot.model.decoration
            opacity: !view.suits(spot.model) ? 0.35 : spot.model.isHidden ? 0.5 : 1
        }

        Words {
            id: name

            visible: view.renaming !== spot.index
            x: view.list ? 44 : 6
            y: view.list ? (parent.height - height) / 2 : picture.y + picture.height + 6
            width: view.shape === "list" ? parent.width * 0.55 - 44 : parent.width - x - (view.shape === "column" ? 26 : 6)
            horizontalAlignment: view.list ? Text.AlignLeft : Text.AlignHCenter
            wrapMode: view.list ? Text.NoWrap : Text.Wrap
            maximumLineCount: view.list ? 1 : 2
            elide: Text.ElideMiddle
            text: spot.model.display
            opacity: view.suits(spot.model) ? 1 : 0.5
            font.pixelSize: view.list ? 14 : 13
        }

        Words {
            visible: view.shape === "list"
            x: parent.width * 0.55
            width: parent.width * 0.23
            anchors.verticalCenter: parent.verticalCenter
            text: {
                const when = Places.times[decodeURIComponent(String(spot.model.url).split("/").pop())];
                return when ? new Date(when).toLocaleString(Qt.locale(), Locale.ShortFormat) : "";
            }
            color: Theme.soft
            font.pixelSize: 13
        }

        Words {
            visible: view.shape === "list"
            x: parent.width * 0.79
            width: parent.width * 0.2
            anchors.verticalCenter: parent.verticalCenter
            text: spot.model.isDir ? "" : spot.model.size
            color: Theme.soft
            font.pixelSize: 13
        }

        Words {
            visible: view.shape === "column" && spot.model.isDir
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "›"
            color: Theme.soft
        }

        MouseArea {
            id: mouse

            property point from

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            Accessible.role: Accessible.ListItem
            Accessible.name: spot.model.display
            Accessible.onPressAction: view.openRow(spot.index)
            onPressed: event => {
                from = Qt.point(event.x, event.y);
                view.forceActiveFocus();
                view.touched();
                // One of several that are chosen keeps them all: they may be dragged.
                if (!spot.model.selected || event.modifiers)
                    view.select(spot.index, event.modifiers);
                else
                    view.current = spot.index;
                if (event.button === Qt.RightButton && !view.picking)
                    files.openContextMenu(null, event.modifiers);
            }
            onReleased: event => {
                if (event.button === Qt.LeftButton && !event.modifiers && containsMouse)
                    view.select(spot.index, 0);
            }
            onClicked: event => {
                if (view.shape === "column" && event.button === Qt.LeftButton && !event.modifiers && spot.model.isDir)
                    view.openRow(spot.index);
            }
            onDoubleClicked: event => {
                if (event.button === Qt.LeftButton && !(view.shape === "column" && spot.model.isDir))
                    view.openRow(spot.index);
            }
            onPositionChanged: event => {
                if (pressedButtons & Qt.LeftButton && Math.hypot(event.x - from.x, event.y - from.y) > 12 && files.hasSelection() && !view.picking)
                    files.dragSelected(event.x, event.y);
            }
        }

        Loader {
            active: view.renaming === spot.index
            x: name.x - 4
            y: name.y - 4
            width: name.width + 8
            height: 28

            sourceComponent: Rectangle {
                radius: 7
                color: Theme.water
                border.color: Theme.sun
                border.width: 2

                TextInput {
                    id: input

                    anchors.fill: parent
                    anchors.margins: 5
                    text: spot.model.display
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.letters
                    font.pixelSize: 13
                    clip: true
                    Component.onCompleted: {
                        forceActiveFocus();
                        // The ending says what kind of file it is, so it is left alone.
                        select(0, files.fileExtensionBoundary(spot.index));
                    }
                    onAccepted: view.finishRename(text)
                    Keys.onEscapePressed: view.finishRename("")
                    onActiveFocusChanged: if (!activeFocus && view.renaming === spot.index)
                        view.finishRename(text)
                }
            }
        }
    }

    GridView {
        id: grid

        visible: !view.list
        anchors.fill: parent
        anchors.margins: view.shape === "gallery" ? 0 : 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flow: view.shape === "gallery" ? GridView.FlowTopToBottom : GridView.FlowLeftToRight
        cellWidth: view.shape === "gallery" ? 124 : Math.floor(width / Math.max(1, Math.floor(width / 122)))
        cellHeight: view.shape === "gallery" ? height : 124
        interactive: contentHeight > height || contentWidth > width
        pressDelay: 0
        model: visible ? files : null

        delegate: Spot {
            width: grid.cellWidth
            height: grid.cellHeight
        }
    }

    ListView {
        id: lines

        visible: view.list
        anchors.fill: parent
        anchors.margins: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: visible ? files : null

        delegate: Spot {
            width: lines.width
            height: 34
        }
    }

    Words {
        visible: text
        anchors.centerIn: parent
        width: Math.min(360, parent.width - 30)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: view.error || (view.count > 0 ? "" : view.reading ? qsTr("Looking…") : view.url.startsWith("filenamesearch:") ? qsTr("Nothing found.") : qsTr("Nothing in here."))
        color: Theme.soft
    }
}
