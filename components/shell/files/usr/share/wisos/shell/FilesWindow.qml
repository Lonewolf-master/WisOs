import QtQuick
import Quickshell

// A window of Files. The design changes how it looks; what it does is the same everywhere.
FloatingWindow {
    id: window

    property string first: ""
    // Each tab: where it is, and the way back and ahead.
    property var tabs: [
        {
            url: first || Places.home,
            back: [],
            ahead: []
        }
    ]
    property int tab: 0
    readonly property var here: tabs[tab] ?? tabs[0]
    readonly property string place: here.url
    property string view: Places.view
    property bool hidden: false
    property int sortBy: 0
    property bool backwards: false
    property bool searching: false
    property bool writing: false
    property bool peeking: false
    property string lookedUrl: ""
    property var lookedModel: null
    // The folders side by side, in the view with columns.
    property var columns: [place]
    property Item active: main
    readonly property string inside: place.startsWith("file:///") ? place : Places.home

    // A file that another program asked to show. The folder needs a moment to be read.
    property string wanted: ""

    signal gone

    Timer {
        property int tries: 0

        running: window.wanted !== ""
        interval: 200
        repeat: true
        onTriggered: {
            const view = window.active;
            for (let row = 0; row < (view?.count ?? 0); row++) {
                if (view.modelAt(row).display === window.wanted) {
                    view.select(row, 0);
                    window.wanted = "";
                    tries = 0;
                    return;
                }
            }
            if (++tries > 40) {
                window.wanted = "";
                tries = 0;
            }
        }
    }

    function put(change: var): void {
        tabs = tabs.map((one, i) => i === tab ? Object.assign({}, one, change) : one);
    }

    function go(to: string): void {
        const next = to.length > 8 ? to.replace(/\/$/, "") : to;
        if (!next || next === place)
            return;
        look("", null);
        put({
            url: next,
            back: [...here.back, place].slice(-50),
            ahead: []
        });
    }

    function back(): void {
        if (!here.back.length)
            return;
        put({
            url: here.back[here.back.length - 1],
            back: here.back.slice(0, -1),
            ahead: [place, ...here.ahead]
        });
    }

    function ahead(): void {
        if (!here.ahead.length)
            return;
        put({
            url: here.ahead[0],
            back: [...here.back, place],
            ahead: here.ahead.slice(1)
        });
    }

    function up(): void {
        if (place.startsWith("file:///") && place.length > 8)
            go(place.replace(/\/[^/]*$/, "").replace(/^file:\/?\/?$/, "file:///") || "file:///");
    }

    function newTab(to: string): void {
        tabs = [...tabs, {
                url: to,
                back: [],
                ahead: []
            }];
        tab = tabs.length - 1;
    }

    function closeTab(index: int): void {
        if (tabs.length === 1) {
            visible = false;
            return;
        }
        tabs = tabs.filter((_, i) => i !== index);
        tab = Math.min(index < tab ? tab - 1 : tab, tabs.length - 1);
    }

    function look(to: string, model: var): void {
        lookedUrl = to;
        lookedModel = model;
        if (Places.details || peeking)
            Places.look(to);
    }

    function peek(): void {
        if (!lookedUrl)
            return;
        Places.look(lookedUrl);
        peeking = true;
        glance.forceActiveFocus();
    }

    function show(what: string): void {
        view = what;
        Places.view = what;
        Places.remember();
        columns = [place];
        if (what === "list")
            Places.readTimes(place);
        active = main;
        main.forceActiveFocus();
    }

    onPlaceChanged: {
        if (!columns.includes(place))
            columns = [place];
        if (view === "list")
            Places.readTimes(place);
        searching = place.startsWith("filenamesearch:");
        writing = false;
    }
    onVisibleChanged: if (!visible)
        gone()

    title: Places.nameOf(place)
    implicitWidth: 1000
    implicitHeight: 660
    minimumSize: Qt.size(560, 380)
    color: Theme.water

    component Place: SettingsRow {
        property string to

        height: 36
        leads: false
        chosen: to === window.place
        onUsed: window.go(to)
    }

    component Head: Words {
        x: 12
        height: 32
        verticalAlignment: Text.AlignBottom
        bottomPadding: 4
        color: Theme.soft
        font.pixelSize: 12
    }

    component Combo: Shortcut {
        context: Qt.WindowShortcut
        enabled: !window.peeking
    }

    Combo {
        sequences: ["Ctrl+T"]
        onActivated: window.newTab(window.place)
    }
    Combo {
        sequences: ["Ctrl+W"]
        onActivated: window.closeTab(window.tab)
    }
    Combo {
        sequences: ["Ctrl+Tab"]
        onActivated: window.tab = (window.tab + 1) % window.tabs.length
    }
    Combo {
        sequences: ["Ctrl+L"]
        onActivated: window.writing = true
    }
    Combo {
        sequences: ["Ctrl+F"]
        onActivated: {
            window.searching = true;
            words.forceActiveFocus();
        }
    }
    Combo {
        sequences: ["Ctrl+H"]
        onActivated: window.hidden = !window.hidden
    }
    Combo {
        sequences: ["Ctrl+Shift+N"]
        onActivated: window.active.newFolder()
    }
    Combo {
        sequences: ["Alt+Left", "Backspace"]
        enabled: !window.peeking && !words.activeFocus && !address.activeFocus && window.active.renaming < 0
        onActivated: window.back()
    }
    Combo {
        sequences: ["Alt+Right"]
        onActivated: window.ahead()
    }
    Combo {
        sequences: ["Alt+Up"]
        onActivated: window.up()
    }
    Combo {
        sequences: ["F5"]
        onActivated: window.active.refresh()
    }
    Combo {
        sequences: ["Alt+Return"]
        onActivated: details.toggle()
    }

    // At the side: places the user knows. In Horizon it floats, in Waterline it belongs to the window.
    Rectangle {
        id: side

        readonly property int gap: Theme.horizon ? 10 : 0

        x: gap
        y: gap
        width: Math.min(210, parent.width * 0.3)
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

                Head {
                    text: qsTr("Places")
                }

                Repeater {
                    model: Places.drives

                    Place {
                        id: drive

                        required property var modelData

                        text: modelData.name
                        sign: modelData.removable ? "drive-removable-media-usb" : "drive-harddisk"
                        to: modelData.url
                        opacity: modelData.url ? 1 : 0.65
                        Accessible.description: modelData.url ? qsTr("%1 free").arg(Places.size(modelData.free)) : qsTr("not open yet")
                        onUsed: if (!modelData.url)
                            Places.mount(modelData)

                        RoundKey {
                            visible: drive.modelData.url !== "" && drive.modelData.removable
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            scale: 0.75
                            name: qsTr("Take out %1 safely").arg(drive.modelData.name)
                            sign: "media-eject"
                            onUsed: {
                                // A window that stands in it would keep it busy.
                                if (window.place.startsWith(drive.modelData.url))
                                    window.go(Places.home);
                                Places.eject(drive.modelData);
                            }
                        }
                    }
                }

                Place {
                    text: qsTr("This PC")
                    sign: "computer"
                    to: "file:///"
                }

                Place {
                    text: qsTr("Network")
                    sign: "network-workgroup"
                    to: "remote:/"
                }

                Place {
                    text: qsTr("Bin")
                    sign: "user-trash"
                    to: "trash:/"
                }

                Head {
                    visible: Places.searches.length > 0
                    text: qsTr("Searches")
                }

                Repeater {
                    model: Places.searches

                    Place {
                        id: search

                        required property var modelData

                        text: modelData.name
                        sign: "folder-saved-search"
                        to: modelData.url

                        RoundKey {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            scale: 0.75
                            name: qsTr("Forget %1").arg(search.modelData.name)
                            sign: "edit-delete-remove"
                            onUsed: Places.dropSearch(search.modelData.url)
                        }
                    }
                }

                Head {
                    text: qsTr("Labels")
                }

                Repeater {
                    model: Places.labels

                    Place {
                        required property var modelData

                        text: Places.names[modelData[0]]
                        // Its dot stands where the others have a sign.
                        sign: "draw-circle"
                        to: "tags:/" + modelData[0]

                        Rectangle {
                            x: 15
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            radius: 7
                            color: parent.modelData[1]
                        }
                    }
                }

                Words {
                    visible: text
                    x: 12
                    width: parent.width - 24
                    topPadding: 10
                    wrapMode: Text.Wrap
                    text: Places.details ? "" : Places.trouble
                    color: Theme.sun
                    font.pixelSize: 12
                }
            }
        }
    }

    Item {
        id: body

        anchors.left: side.right
        anchors.right: details.visible ? details.left : parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        Row {
            id: keys

            x: 8
            y: 8

            RoundKey {
                name: qsTr("Back")
                sign: "go-previous"
                enabled: window.here.back.length > 0
                onUsed: window.back()
            }

            RoundKey {
                name: qsTr("Ahead")
                sign: "go-next"
                enabled: window.here.ahead.length > 0
                onUsed: window.ahead()
            }
        }

        Row {
            id: shapes

            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 8

            Repeater {
                model: [["grid", qsTr("As pictures"), "view-list-icons"], ["list", qsTr("As a list"), "view-list-details"], ["columns", qsTr("In columns"), "view-column"], ["gallery", qsTr("As a gallery"), "view-preview"]]

                RoundKey {
                    required property var modelData

                    name: modelData[1]
                    sign: modelData[2]
                    strong: window.view === modelData[0]
                    onUsed: window.show(modelData[0])
                }
            }

            RoundKey {
                name: qsTr("Search in here")
                sign: "search"
                strong: window.searching
                onUsed: {
                    window.searching = !window.searching;
                    if (window.searching)
                        words.forceActiveFocus();
                    else if (window.place.startsWith("filenamesearch:"))
                        window.back();
                }
            }

            RoundKey {
                name: qsTr("More about the file")
                sign: "documentinfo"
                strong: Places.details
                onUsed: details.toggle()
            }
        }

        // The way to this folder. A click on a step goes there; beside them it can be written.
        Item {
            anchors.left: keys.right
            anchors.right: shapes.left
            anchors.margins: 6
            y: 8
            height: 42
            clip: true

            MouseArea {
                anchors.fill: parent
                onClicked: window.writing = true
            }

            Row {
                visible: !window.writing
                // The end of a long way matters most.
                x: Math.min(0, parent.width - width)
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: Places.way(window.place)

                    Row {
                        id: step

                        required property var modelData
                        required property int index

                        Words {
                            visible: step.index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "›"
                            color: Theme.soft
                        }

                        TextKey {
                            text: step.modelData.name
                            onUsed: window.go(step.modelData.url)
                        }
                    }
                }
            }

            TextInput {
                id: address

                visible: window.writing
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                selectionColor: Theme.accent
                font.family: Theme.letters
                font.pixelSize: 15
                clip: true
                Accessible.name: qsTr("Address of the folder")
                onVisibleChanged: if (visible) {
                    text = window.place.startsWith("file:///") ? decodeURIComponent(window.place.slice(7)) : window.place;
                    forceActiveFocus();
                    selectAll();
                }
                onAccepted: {
                    const to = text.trim();
                    window.writing = false;
                    window.go(to.startsWith("/") ? "file://" + to.split("/").map(encodeURIComponent).join("/") : to.startsWith("~") ? Places.home + to.slice(1) : to);
                    window.active.forceActiveFocus();
                }
                Keys.onEscapePressed: {
                    window.writing = false;
                    window.active.forceActiveFocus();
                }
            }
        }

        Row {
            id: tabRow

            visible: window.tabs.length > 1
            x: 8
            y: 54
            height: visible ? 36 : 0
            spacing: 4

            Repeater {
                model: window.tabs

                Rectangle {
                    id: one

                    required property var modelData
                    required property int index

                    width: Math.min(180, (body.width - 16) / window.tabs.length - 4)
                    height: 32
                    radius: 10
                    color: index === window.tab ? Theme.dip : "transparent"
                    Accessible.role: Accessible.PageTab
                    Accessible.name: label.text

                    Words {
                        id: label

                        x: 12
                        width: parent.width - 42
                        anchors.verticalCenter: parent.verticalCenter
                        text: Places.nameOf(one.modelData.url)
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => mouse.button === Qt.MiddleButton ? window.closeTab(one.index) : window.tab = one.index
                    }

                    TextKey {
                        anchors.right: parent.right
                        width: 28
                        height: 32
                        text: "×"
                        Accessible.name: qsTr("Close %1").arg(label.text)
                        onUsed: window.closeTab(one.index)
                    }
                }
            }
        }

        Row {
            id: finder

            visible: window.searching
            anchors.top: tabRow.bottom
            x: 14
            width: parent.width - 28
            height: visible ? 46 : 0
            spacing: 6

            Rectangle {
                width: parent.width - (keep.visible ? keep.width + 6 : 0)
                height: 40
                radius: 12
                color: Theme.dip
                border.width: words.activeFocus ? 2 : 0
                border.color: Theme.sun

                TextInput {
                    id: words

                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    font.family: Theme.letters
                    font.pixelSize: 15
                    clip: true
                    Accessible.name: hint.text
                    onAccepted: if (text.trim()) {
                        // A second search looks in the same folder, not in the results.
                        const folder = window.place.startsWith("filenamesearch:") ? decodeURIComponent(window.place.match(/[?&]url=([^&]*)/)?.[1] ?? "") : window.inside;
                        window.go(Places.search(text.trim(), folder || Places.home));
                        window.active.forceActiveFocus();
                    }
                    Keys.onEscapePressed: {
                        text = "";
                        window.searching = false;
                        window.active.forceActiveFocus();
                    }

                    Words {
                        id: hint

                        visible: !words.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("A part of the name, then Enter")
                        color: Theme.soft
                    }
                }
            }

            TextKey {
                id: keep

                visible: window.place.startsWith("filenamesearch:") && !Places.searches.some(one => one.url === window.place)
                text: qsTr("Keep this search")
                onUsed: Places.keepSearch(words.text.trim() || Places.nameOf(window.place), window.place)
            }
        }

        // Above the list: what it is sorted by.
        Row {
            id: heads

            visible: window.view === "list"
            anchors.top: finder.bottom
            x: 14
            width: parent.width - 28
            height: visible ? 32 : 0

            Repeater {
                model: [[0, qsTr("Name"), 0.55], [2, qsTr("Changed"), 0.24], [1, qsTr("Size"), 0.2]]

                TextKey {
                    required property var modelData

                    width: heads.width * modelData[2]
                    height: 30
                    text: modelData[1] + (window.sortBy === modelData[0] ? window.backwards ? " ↓" : " ↑" : "")
                    onUsed: {
                        if (window.sortBy === modelData[0])
                            window.backwards = !window.backwards;
                        else
                            window.sortBy = modelData[0];
                    }
                }
            }
        }

        Item {
            id: room

            anchors.top: heads.bottom
            anchors.topMargin: 4
            anchors.bottom: foot.top
            width: parent.width

            // The gallery: the chosen one large, the others below it.
            Item {
                id: large

                visible: window.view === "gallery"
                width: parent.width
                height: visible ? parent.height - 150 : 0

                Image {
                    anchors.fill: parent
                    anchors.margins: 12
                    source: large.visible && /\.(png|jpe?g|gif|webp|svg|avif|bmp)$/i.test(window.lookedUrl) ? window.lookedUrl : ""
                    asynchronous: true
                    autoTransform: true
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(1400, 1400)
                }

                Words {
                    visible: !window.lookedUrl
                    anchors.centerIn: parent
                    text: qsTr("Choose one below.")
                    color: Theme.soft
                }
            }

            FolderView {
                id: main

                visible: window.view !== "columns"
                focus: true
                anchors.top: large.bottom
                anchors.bottom: parent.bottom
                width: parent.width
                url: window.place
                shape: window.view === "columns" ? "grid" : window.view
                hidden: window.hidden
                sortBy: window.sortBy
                backwards: window.backwards
                onEnter: to => window.go(to)
                onLooked: (to, model) => window.look(to, model)
                onPeek: window.peek()
                onTouched: window.active = main
            }

            ListView {
                id: many

                visible: window.view === "columns"
                anchors.fill: parent
                orientation: ListView.Horizontal
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: visible ? window.columns : []
                onCountChanged: positionViewAtEnd()

                delegate: Item {
                    id: column

                    required property string modelData
                    required property int index

                    width: 240
                    height: many.height

                    FolderView {
                        id: part

                        anchors.fill: parent
                        url: column.modelData
                        shape: "column"
                        hidden: window.hidden
                        sortBy: window.sortBy
                        backwards: window.backwards
                        onEnter: to => window.columns = [...window.columns.slice(0, column.index + 1), to]
                        onLooked: (to, model) => window.look(to, model)
                        onPeek: window.peek()
                        onTouched: window.active = part
                        Component.onDestruction: if (window.active === part)
                            window.active = main
                    }

                    Rectangle {
                        anchors.right: parent.right
                        width: 1
                        height: parent.height
                        color: Theme.edge
                    }
                }
            }

            Peek {
                id: glance

                visible: window.peeking
                anchors.fill: parent
                anchors.margins: 14
                url: window.lookedUrl
                model: window.lookedModel
                onDone: {
                    window.peeking = false;
                    window.active.forceActiveFocus();
                }
                onStep: by => window.active.select(Math.max(0, Math.min(window.active.count - 1, window.active.current + by)), 0)
            }
        }

        Words {
            id: foot

            anchors.bottom: parent.bottom
            x: 18
            width: parent.width - 36
            height: 30
            verticalAlignment: Text.AlignVCenter
            text: window.active.chosen > 0 ? qsTr("%1 of %2 chosen").arg(window.active.chosen).arg(window.active.count) : window.active.count === 1 ? qsTr("1 thing") : qsTr("%1 things").arg(window.active.count)
            color: Theme.soft
            font.pixelSize: 12
        }
    }

    Rectangle {
        anchors.fill: details
        visible: details.visible
        color: Theme.dip
        radius: side.radius
    }

    FileDetails {
        id: details

        function toggle(): void {
            Places.details = !Places.details;
            Places.remember();
            if (Places.details) {
                Places.look(window.lookedUrl);
                Quick.lookAround();
            }
        }

        visible: Places.details && window.width > 760
        anchors.right: parent.right
        anchors.rightMargin: side.gap
        y: side.gap
        width: 230
        height: side.height
        url: window.lookedUrl
        model: window.lookedModel
        chosen: () => window.active.selected()
    }

    Connections {
        target: Places

        function onColoured(): void {
            window.active.refresh();
        }
    }
}
