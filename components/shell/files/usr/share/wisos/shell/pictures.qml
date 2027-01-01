//@ pragma UseQApplication
//@ pragma AppId wisos-pictures
// Wis Pictures: looking at photos, and changing a copy of them.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import QtCore

ShellRoot {
    FloatingWindow {
        id: window

        property bool change: false
        property bool info: false
        property bool show: false
        property bool sure: false
        property int turn: 0
        property bool mirror: false
        property real light: 1
        property real contrast: 1
        property real colour: 1
        // What stays when it is cut, as parts of 1.
        property rect cut: Qt.rect(0, 0, 1, 1)
        readonly property bool whole: cut.width > 0.999 && cut.height > 0.999
        readonly property var words: [turn ? `turn=${turn}` : "", mirror ? "mirror=yes" : "", whole ? "" : "crop=" + [cut.x, cut.y, cut.width, cut.height].map(one => Math.min(1, Math.max(0, one)).toFixed(4)).join(","), ...[["light", light], ["contrast", contrast], ["colour", colour]].map(one => Math.abs(one[1] - 1) < 0.02 ? "" : `${one[0]}=${one[1].toFixed(2)}`)].filter(one => one)

        function asNew(): void {
            turn = 0;
            mirror = false;
            light = 1;
            contrast = 1;
            colour = 1;
            cut = Qt.rect(0, 0, 1, 1);
        }

        function rotate(): void {
            // What was cut turns with the picture.
            cut = Qt.rect(1 - cut.y - cut.height, cut.x, cut.height, cut.width);
            turn = (turn + 90) % 360;
        }

        title: Album.one ? qsTr("%1 · Pictures").arg(Album.one.name) : qsTr("Pictures")
        implicitWidth: 1000
        implicitHeight: 700
        minimumSize: Qt.size(520, 400)
        color: show ? "black" : Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()
        Component.onCompleted: Album.open(Quickshell.env("WISOS_FILE") || String(StandardPaths.writableLocation(StandardPaths.PicturesLocation)))

        Connections {
            target: Album

            function onOneChanged(): void {
                window.asNew();
                window.sure = false;
                stage.zoom = 1;
            }

            function onChanged(): void {
                window.change = false;
            }
        }

        Timer {
            interval: 5000
            running: window.show
            repeat: true
            onTriggered: Album.step(1)
        }

        Item {
            id: stage

            property real zoom: 1
            readonly property bool side: window.turn % 180 !== 0

            anchors.top: parent.top
            anchors.topMargin: window.show ? 0 : 58
            anchors.bottom: strip.visible ? strip.top : parent.bottom
            anchors.left: parent.left
            anchors.right: tools.visible ? tools.left : parent.right
            clip: true
            focus: true
            Keys.onPressed: event => {
                event.accepted = true;
                if ([Qt.Key_Right, Qt.Key_Space, Qt.Key_PageDown].includes(event.key))
                    window.change || Album.step(1);
                else if ([Qt.Key_Left, Qt.Key_PageUp].includes(event.key))
                    window.change || Album.step(-1);
                else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal)
                    zoom = Math.min(8, zoom * 1.25);
                else if (event.key === Qt.Key_Minus)
                    zoom = Math.max(1, zoom / 1.25);
                else if (event.key === Qt.Key_0)
                    zoom = 1;
                else if (event.key === Qt.Key_Delete)
                    window.sure = true;
                else if (event.key === Qt.Key_F5)
                    window.show = !window.show;
                else if (event.key === Qt.Key_Escape)
                    window.show = window.change = window.sure = false;
                else
                    event.accepted = false;
            }

            Flickable {
                id: flick

                anchors.fill: parent
                anchors.margins: window.show ? 0 : 12
                contentWidth: width * stage.zoom
                contentHeight: height * stage.zoom
                interactive: stage.zoom > 1 && !window.change
                boundsBehavior: Flickable.StopAtBounds

                Item {
                    id: frame

                    width: flick.contentWidth
                    height: flick.contentHeight

                    Image {
                        id: photo

                        anchors.centerIn: parent
                        // Turned on its side, its width is the height of the room.
                        width: stage.side ? parent.height : parent.width
                        height: stage.side ? parent.width : parent.height
                        source: Album.one?.url ?? ""
                        asynchronous: true
                        autoTransform: true
                        cache: false
                        fillMode: Image.PreserveAspectFit
                        // Larger than the screen is only read when somebody looks closer.
                        sourceSize: stage.zoom > 1.5 ? undefined : Qt.size(2560, 2560)
                        rotation: window.turn
                        transform: Scale {
                            origin.x: photo.width / 2
                            origin.y: photo.height / 2
                            xScale: window.mirror && !stage.side ? -1 : 1
                            yScale: window.mirror && stage.side ? -1 : 1
                        }
                        layer.enabled: window.change && Theme.strong
                        layer.effect: MultiEffect {
                            brightness: (window.light - 1) * 0.5
                            contrast: (window.contrast - 1) * 0.6
                            saturation: window.colour - 1
                        }
                    }

                    // The frame for cutting lies on the picture as it is seen.
                    Item {
                        id: seen

                        visible: window.change && photo.status === Image.Ready
                        anchors.centerIn: parent
                        width: stage.side ? photo.paintedHeight : photo.paintedWidth
                        height: stage.side ? photo.paintedWidth : photo.paintedHeight

                        component Shade: Rectangle {
                            color: "#99000000"
                        }

                        Shade {
                            width: parent.width
                            height: hole.y
                        }
                        Shade {
                            y: hole.y + hole.height
                            width: parent.width
                            height: parent.height - y
                        }
                        Shade {
                            y: hole.y
                            width: hole.x
                            height: hole.height
                        }
                        Shade {
                            x: hole.x + hole.width
                            y: hole.y
                            width: parent.width - x
                            height: hole.height
                        }

                        Rectangle {
                            id: hole

                            x: window.cut.x * seen.width
                            y: window.cut.y * seen.height
                            width: window.cut.width * seen.width
                            height: window.cut.height * seen.height
                            color: "transparent"
                            border.color: Theme.sun
                            border.width: 2

                            MouseArea {
                                property point from
                                property rect was

                                anchors.fill: parent
                                cursorShape: Qt.SizeAllCursor
                                onPressed: mouse => {
                                    from = mapToItem(seen, mouse.x, mouse.y);
                                    was = window.cut;
                                }
                                onPositionChanged: mouse => {
                                    const to = mapToItem(seen, mouse.x, mouse.y);
                                    window.cut = Qt.rect(Math.max(0, Math.min(1 - was.width, was.x + (to.x - from.x) / seen.width)), Math.max(0, Math.min(1 - was.height, was.y + (to.y - from.y) / seen.height)), was.width, was.height);
                                }
                            }

                            Repeater {
                                model: [[0, 0], [1, 0], [0, 1], [1, 1]]

                                Rectangle {
                                    id: corner

                                    required property var modelData

                                    x: modelData[0] * hole.width - 9
                                    y: modelData[1] * hole.height - 9
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: Theme.sun

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -8
                                        onPositionChanged: mouse => {
                                            const at = mapToItem(seen, mouse.x, mouse.y);
                                            const x = Math.max(0, Math.min(1, at.x / seen.width)), y = Math.max(0, Math.min(1, at.y / seen.height));
                                            const old = window.cut, least = 0.05;
                                            const right = old.x + old.width, low = old.y + old.height;
                                            const x1 = corner.modelData[0] ? old.x : Math.min(x, right - least), x2 = corner.modelData[0] ? Math.max(x, old.x + least) : right;
                                            const y1 = corner.modelData[1] ? old.y : Math.min(y, low - least), y2 = corner.modelData[1] ? Math.max(y, old.y + least) : low;
                                            window.cut = Qt.rect(x1, y1, x2 - x1, y2 - y1);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                WheelHandler {
                    enabled: !window.change
                    onWheel: event => stage.zoom = Math.max(1, Math.min(8, stage.zoom * (event.angleDelta.y > 0 ? 1.15 : 1 / 1.15)))
                }

                TapHandler {
                    enabled: !window.change
                    onTapped: stage.forceActiveFocus()
                    onDoubleTapped: stage.zoom = stage.zoom > 1 ? 1 : 2.5
                }
            }

            Words {
                visible: text
                anchors.centerIn: parent
                width: Math.min(400, parent.width - 40)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: photo.status === Image.Error ? qsTr("This picture cannot be shown. It may be damaged.") : Album.one ? "" : Album.trouble
                color: Theme.soft
            }
        }

        // On top: what can be done.
        Item {
            id: bar

            visible: !window.show
            width: parent.width
            height: 58

            Words {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - keys.width - 40
                text: Album.one ? window.sure ? qsTr("Move this picture to the bin?") : Album.trouble || Album.one.name : ""
                color: Album.trouble ? Theme.sun : Theme.text
                font.bold: true
            }

            Row {
                id: keys

                visible: Album.one !== null
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                TextKey {
                    visible: window.sure
                    text: qsTr("Keep it")
                    onUsed: window.sure = false
                }

                TextKey {
                    visible: window.sure
                    text: qsTr("To the bin")
                    chosen: true
                    onUsed: {
                        window.sure = false;
                        Album.bin();
                    }
                }

                TextKey {
                    visible: !window.sure
                    text: qsTr("Change")
                    chosen: window.change
                    onUsed: {
                        window.change = !window.change;
                        window.info = false;
                        stage.zoom = 1;
                        window.asNew();
                    }
                }

                TextKey {
                    visible: !window.sure && !window.change
                    text: qsTr("Show all")
                    onUsed: {
                        window.show = true;
                        window.info = false;
                        stage.forceActiveFocus();
                    }
                }

                TextKey {
                    visible: !window.sure && !window.change
                    text: qsTr("About it")
                    chosen: window.info
                    onUsed: window.info = !window.info
                }

                RoundKey {
                    visible: !window.sure && !window.change
                    name: qsTr("Delete")
                    sign: "user-trash"
                    onUsed: window.sure = true
                }
            }
        }

        // At the side: changing it, or what is known of it.
        Rectangle {
            id: tools

            visible: (window.change || window.info) && !window.show && Album.one !== null
            anchors.right: parent.right
            anchors.rightMargin: Theme.horizon ? 10 : 0
            anchors.top: bar.bottom
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.horizon ? 10 : 0
            width: 250
            radius: Theme.horizon ? 20 : 0
            color: Theme.dip

            Column {
                visible: window.change
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10

                Row {
                    spacing: 4

                    TextKey {
                        text: qsTr("Turn")
                        onUsed: window.rotate()
                    }

                    TextKey {
                        text: qsTr("Mirror")
                        chosen: window.mirror
                        onUsed: {
                            window.mirror = !window.mirror;
                            window.cut = Qt.rect(1 - window.cut.x - window.cut.width, window.cut.y, window.cut.width, window.cut.height);
                        }
                    }
                }

                // From 0.5 to 1.5; the middle is the picture as it was.
                LevelSlider {
                    width: parent.width
                    text: qsTr("Light")
                    level: window.light - 0.5
                    onMoved: to => window.light = 0.5 + Math.max(0, Math.min(1, to))
                }

                LevelSlider {
                    width: parent.width
                    text: qsTr("Contrast")
                    level: window.contrast - 0.5
                    onMoved: to => window.contrast = 0.5 + Math.max(0, Math.min(1, to))
                }

                LevelSlider {
                    width: parent.width
                    text: qsTr("Colour")
                    level: window.colour / 2
                    onMoved: to => window.colour = Math.max(0.2, Math.min(2, to * 2))
                }

                Words {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: qsTr("Pull the corners to cut it. It is saved as a new picture; this one stays as it is. Where it was taken is left out.")
                    color: Theme.soft
                    font.pixelSize: 12
                }

                TextKey {
                    width: parent.width
                    height: 42
                    enabled: window.words.length > 0 && !Album.busy
                    chosen: enabled
                    text: Album.busy ? qsTr("Saving…") : qsTr("Save a copy")
                    onUsed: Album.save(window.words)
                }

                TextKey {
                    width: parent.width
                    enabled: window.words.length > 0
                    text: qsTr("As it was")
                    onUsed: window.asNew()
                }
            }

            Column {
                visible: window.info && !window.change
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 8

                Words {
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.3
                    text: {
                        const one = Album.about;
                        if (!one)
                            return "";
                        return [one.wide ? qsTr("%1 × %2 pixels").arg(one.wide).arg(one.high) : "", Places.size(one.bytes), one.taken ? qsTr("Taken %1").arg(one.taken.replace(":", "-").replace(":", "-")) : qsTr("Changed %1").arg(new Date(one.changed).toLocaleDateString(Qt.locale(), Locale.ShortFormat)), one.camera, one.place ? qsTr("It says where it was taken.") : ""].filter(text => text).join("\n");
                    }
                    color: Theme.soft
                }

                TextKey {
                    text: qsTr("Use as wallpaper")
                    onUsed: Picture.use(Album.one.path)
                }

                TextKey {
                    text: qsTr("Show its folder")
                    onUsed: Album.folder()
                }
            }
        }

        // Below: the others in this folder.
        ListView {
            id: strip

            visible: !window.show && !window.change && Album.all.length > 1
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            anchors.left: parent.left
            anchors.right: tools.visible ? tools.left : parent.right
            anchors.margins: 12
            height: 66
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            model: Album.all
            currentIndex: Album.place
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: width / 2 - 33
            preferredHighlightEnd: width / 2 + 33
            highlightMoveDuration: Theme.quick

            delegate: Rectangle {
                id: small

                required property var modelData
                required property int index

                width: 66
                height: 66
                radius: 10
                color: Theme.dip
                border.width: index === Album.place ? 3 : 0
                border.color: Theme.sun
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData.name
                Accessible.onPressAction: Album.place = index

                Image {
                    anchors.fill: parent
                    anchors.margins: 4
                    source: small.modelData.url
                    sourceSize: Qt.size(116, 116)
                    asynchronous: true
                    autoTransform: true
                    fillMode: Image.PreserveAspectCrop
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: Album.place = small.index
                }
            }
        }

        IpcHandler {
            target: "program"

            function open(path: string): void {
                Album.open(path);
            }

            function change(words: string): void {
                window.change = true;
                window.light = 1.3;
                window.rotate();
            }

            function save(): void {
                Album.save(window.words);
            }

            function state(): string {
                return `${Album.all.length} ${Album.one?.name ?? "-"} ${photo.status === Image.Ready ? "shown" : "-"}`;
            }
        }
    }
}
