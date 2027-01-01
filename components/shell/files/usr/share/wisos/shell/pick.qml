//@ pragma UseQApplication
//@ pragma AppId wisos-ask
// Choose a file or a folder, or say where to save, for any program that asks.
import QtQuick
import Quickshell
import "ask.js" as Ask

ShellRoot {
    id: root

    readonly property var asked: Question.asked
    readonly property bool saves: asked.kind === "getsavefilename"
    readonly property bool folders: asked.kind === "getexistingdirectory"
    property string place: asked.folder.startsWith("/") ? address(asked.folder) : Places.home
    property bool over: false
    // A file of this name is there already.
    property bool replace: false
    readonly property string target: name.text.trim()
    readonly property var chosen: view.chosen > 0 ? view.selected().filter(one => one.startsWith("file:///")) : []
    readonly property bool ready: place.startsWith("file:///") && !view.error && (saves ? target !== "" && target !== "." && target !== ".." && !target.includes("/") && !view.reading : folders || chosen.length > 0)

    function address(path: string): string {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function path(url: string): string {
        return decodeURIComponent(url.replace(/^file:\/\//, "")) || "/";
    }

    function go(url: string): void {
        replace = false;
        place = url.length > 8 ? url.replace(/\/$/, "") : url;
    }

    function up(): void {
        if (place.length > 8 && place.startsWith("file:///"))
            go(place.replace(/\/[^/]*$/, "").replace(/^file:\/?\/?$/, "file:///") || "file:///");
    }

    function there(): bool {
        for (let row = 0; row < view.count; row++) {
            if (view.modelAt(row)?.display === target)
                return true;
        }
        return false;
    }

    function finish(): void {
        if (!ready || over)
            return;
        // A name that is a folder opens it, as people expect.
        if (saves && there() && !replace) {
            for (let row = 0; row < view.count; row++) {
                if (view.modelAt(row)?.display === target && view.modelAt(row).isDir) {
                    name.text = "";
                    view.openRow(row);
                    return;
                }
            }
            replace = true;
            return;
        }
        const here = path(place);
        end(0, saves ? [`${here === "/" ? "" : here}/${target}`] : folders ? [chosen.length ? path(chosen[0]) : here] : chosen.map(path));
    }

    function end(code: int, all: var): void {
        if (over)
            return;
        over = true;
        Question.answer(code, Ask.paths(asked, all));
    }

    FloatingWindow {
        id: window

        title: root.asked.title !== "WisOs" ? root.asked.title : root.saves ? qsTr("Save") : root.folders ? qsTr("Choose a folder") : qsTr("Open")
        implicitWidth: 860
        implicitHeight: 580
        minimumSize: Qt.size(520, 360)
        color: Theme.water
        onVisibleChanged: if (!visible)
            root.end(1, [])

        Shortcut {
            sequences: ["Escape"]
            onActivated: root.replace ? root.replace = false : root.end(1, [])
        }
        Shortcut {
            sequences: ["Alt+Up"]
            onActivated: root.up()
        }
        Shortcut {
            sequences: ["Ctrl+H"]
            onActivated: view.hidden = !view.hidden
        }

        component Place: SettingsRow {
            property string to

            height: 36
            leads: false
            chosen: to === root.place
            onUsed: root.go(to)
        }

        Rectangle {
            id: side

            readonly property int gap: Theme.horizon ? 10 : 0

            x: gap
            y: gap
            width: Math.min(200, parent.width * 0.3)
            height: parent.height - 2 * gap
            radius: Theme.horizon ? 20 : 0
            color: Theme.dip

            Flickable {
                anchors.fill: parent
                anchors.margins: 8
                contentHeight: list.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: list

                    width: parent.width

                    Place {
                        visible: !root.saves && !root.folders
                        text: qsTr("Recent")
                        sign: "document-open-recent"
                        to: "recentlyused:/files"
                    }

                    Repeater {
                        model: Places.folders

                        Place {
                            required property var modelData

                            text: modelData.kind === "home" ? qsTr("Home") : modelData.name
                            sign: ({
                                    home: "user-home",
                                    desktop: "user-desktop",
                                    documents: "folder-documents",
                                    download: "folder-download",
                                    music: "folder-music",
                                    pictures: "folder-pictures",
                                    videos: "folder-videos"
                                })[modelData.kind] ?? "folder"
                            to: modelData.url
                        }
                    }

                    Repeater {
                        model: Places.drives

                        Place {
                            required property var modelData

                            text: modelData.name
                            sign: modelData.removable ? "drive-removable-media-usb" : "drive-harddisk"
                            to: modelData.url
                            opacity: modelData.url ? 1 : 0.65
                            onUsed: if (!modelData.url)
                                Places.mount(modelData)
                        }
                    }

                    Place {
                        text: qsTr("This PC")
                        sign: "computer"
                        to: "file:///"
                    }
                }
            }
        }

        Item {
            id: body

            anchors.left: side.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: 12

            RoundKey {
                id: higher

                name: qsTr("The folder above")
                sign: "go-up"
                enabled: root.place.length > 8
                onUsed: root.up()
            }

            Words {
                anchors.left: higher.right
                anchors.leftMargin: 10
                anchors.right: fresh.visible ? fresh.left : parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: higher.verticalCenter
                elide: Text.ElideLeft
                text: root.place.startsWith("file:///") ? root.path(root.place) : Places.nameOf(root.place)
                font.pixelSize: 15
            }

            TextKey {
                id: fresh

                visible: root.saves || root.folders
                anchors.right: parent.right
                anchors.verticalCenter: higher.verticalCenter
                text: qsTr("New folder")
                activeFocusOnTab: true
                onUsed: view.newFolder()
            }

            FolderView {
                id: view

                anchors.top: higher.bottom
                anchors.topMargin: 6
                anchors.bottom: foot.top
                anchors.bottomMargin: 8
                width: parent.width
                focus: !root.saves
                picking: true
                // A hidden name must be seen before it is replaced.
                hidden: root.target.startsWith(".")
                url: root.place
                fits: model => model.isDir || (!root.folders && Ask.fits(root.asked.filter, Question.endings, String(model.display)))
                onEnter: url => root.go(url)
                onPicked: root.finish()
                onLooked: (url, model) => {
                    root.replace = false;
                    if (root.saves && model && !model.isDir)
                        name.text = model.display;
                    // One file means one: with Ctrl or Shift several would be chosen.
                    if (!root.asked.several && chosen > 1)
                        select(current, 0);
                }
            }

            Column {
                id: foot

                anchors.bottom: parent.bottom
                width: parent.width
                spacing: 8

                Field {
                    id: name

                    visible: root.saves
                    width: parent.width
                    text: root.asked.name
                    hint: qsTr("Name of the file")
                    onTextChanged: root.replace = false
                    onUsed: root.finish()
                }

                Item {
                    width: parent.width
                    height: 40

                    Words {
                        anchors.left: parent.left
                        anchors.right: keys.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        text: root.replace ? qsTr("“%1” is there already. Replace it?").arg(root.target) : root.folders ? qsTr("Takes the folder that is chosen, or the one that is open.") : root.asked.several ? qsTr("Hold Ctrl to choose several.") : ""
                        color: root.replace ? Theme.text : Theme.soft
                        font.pixelSize: 13
                    }

                    Row {
                        id: keys

                        anchors.right: parent.right
                        spacing: 8

                        TextKey {
                            text: qsTr("Cancel")
                            implicitWidth: 96
                            implicitHeight: 40
                            activeFocusOnTab: true
                            Keys.onReturnPressed: used()
                            onUsed: root.end(1, [])
                        }

                        TextKey {
                            text: root.replace ? qsTr("Replace") : root.saves ? qsTr("Save") : root.folders ? qsTr("Choose") : qsTr("Open")
                            enabled: root.ready
                            chosen: true
                            implicitWidth: 96
                            implicitHeight: 40
                            activeFocusOnTab: true
                            Keys.onReturnPressed: used()
                            onUsed: root.finish()
                        }
                    }
                }
            }
        }
        Component.onCompleted: {
            if (root.saves) {
                name.input.forceActiveFocus();
                // The ending says what kind of file it is, so it is left alone.
                const dot = root.asked.name.lastIndexOf(".");
                name.input.select(0, dot > 0 ? dot : root.asked.name.length);
            } else {
                view.forceActiveFocus();
            }
        }
    }
}
