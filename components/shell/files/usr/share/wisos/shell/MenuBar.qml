import QtQuick
import Quickshell
import Quickshell.Wayland

// The bar on top: the PC's own menu, the menus of the program in front, and on the
// right what runs in the background and the desktops. In Horizon it stands left and
// right of the Island, and so in Waterline when the Island stands on top; otherwise it is
// a strip of its own there, when the user wants it.
PanelWindow {
    id: bar

    // "", "system", "window" or the number of a menu of the program.
    property string open: ""
    property real at: 0
    readonly property var front: Windows.front
    // The Island in the middle needs its room.
    readonly property real room: (Desk.islandOnTop ? width / 2 - 215 : width - endPart.width - 40) - 20

    function drop(what: string, item: Item): void {
        if (open === what) {
            open = "";
            return;
        }
        at = item.mapToItem(null, 0, 0).x;
        open = what;
        if (/^[0-9]+$/.test(what))
            Menus.read(Number(what));
    }

    onFrontChanged: if (open !== "system")
        open = ""

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: Desk.islandOnTop ? 54 : 30
    // The Island keeps this height free already.
    // No zone of our own here: setting one would undo "Ignore", and the bar would stand below the Island.
    exclusionMode: Desk.islandOnTop ? ExclusionMode.Ignore : ExclusionMode.Auto
    color: "transparent"
    WlrLayershell.namespace: "wisos-bar"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {
        item: Desk.islandOnTop ? startPart : strip

        Region {
            item: endPart
        }
    }

    component Title: Rectangle {
        id: title

        property alias text: words.text
        property alias strong: words.font.bold
        property string what: ""
        property bool chosen: bar.open === what
        signal used

        height: 28
        width: words.implicitWidth + 18
        radius: 9
        anchors.verticalCenter: parent?.verticalCenter
        color: chosen || area.containsMouse ? Theme.dip : "transparent"
        Accessible.role: Accessible.MenuItem
        Accessible.name: text
        Accessible.onPressAction: used()
        onUsed: bar.drop(what, title)

        Words {
            id: words

            anchors.centerIn: parent
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            // With one menu open, the mouse only has to come over the next one.
            onEntered: if (bar.open !== "" && title.what && bar.open !== title.what)
                title.used()
            onClicked: title.used()
        }
    }

    Rectangle {
        id: strip

        visible: !Desk.islandOnTop
        anchors.fill: parent
        color: Theme.glass

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Theme.edge
        }
    }

    Rectangle {
        id: startPart

        x: Desk.islandOnTop ? 12 : 4
        y: Desk.islandOnTop ? 10 : 0
        width: names.width + 12
        height: Desk.islandOnTop ? 38 : 30
        radius: 19
        color: Desk.islandOnTop ? Theme.glass : "transparent"
        border.color: Theme.edge
        border.width: Desk.islandOnTop ? 1 : 0

        Row {
            id: names

            // Without room for all of them, one word opens them all.
            // Counted, not measured: what is hidden has no width.
            readonly property bool tight: Menus.titles.reduce((sum, one) => sum + one.text.length * 8 + 18, 170) > bar.room

            x: 6
            height: parent.height

            Title {
                text: "W"
                strong: true
                what: "system"
                Accessible.name: qsTr("This PC")
            }

            Title {
                visible: bar.front !== null
                text: (bar.front?.name ?? "").slice(0, 24)
                strong: true
                what: "window"
            }

            Row {
                visible: !names.tight
                height: parent.height

                Repeater {
                    model: Menus.titles

                    Title {
                        required property var modelData

                        text: modelData.text
                        what: String(modelData.id)
                    }
                }
            }

            Title {
                visible: names.tight && Menus.titles.length > 0
                text: qsTr("Menu")
                what: "all"
            }
        }
    }

    Rectangle {
        id: endPart

        anchors.right: parent.right
        anchors.rightMargin: Desk.islandOnTop ? 12 : 4
        y: startPart.y
        visible: signs.width > 0
        width: signs.width + 24
        height: startPart.height
        radius: 19
        color: startPart.color
        border.color: Theme.edge
        border.width: startPart.border.width

        Row {
            id: signs

            anchors.centerIn: parent
            spacing: 12

            Tray {
                anchors.verticalCenter: parent.verticalCenter
                window: bar
            }

            Row {
                visible: Desk.desktops.length > 1
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Repeater {
                    model: Desk.desktops

                    Title {
                        required property var modelData

                        text: String(modelData.index + 1)
                        chosen: modelData.here
                        Accessible.name: modelData.name
                        onUsed: {
                            bar.open = "";
                            Desk.go(modelData.id);
                        }
                    }
                }
            }
        }
    }

    // Only made while a menu is open. It begins below the bar, so the bar still answers.
    LazyLoader {
        active: bar.open !== ""

        PanelWindow {
            id: below

            screen: bar.screen
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.top: bar.implicitHeight
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "wisos-menu"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            MouseArea {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: bar.open = ""
                onClicked: bar.open = ""
            }

            Rectangle {
                x: Math.max(8, Math.min(parent.width - width - 8, bar.at))
                y: 4
                width: 290
                height: Math.min(list.contentHeight + 16, parent.height - 110)
                radius: 16
                color: Theme.water
                border.color: Theme.edge
                border.width: 1

                MouseArea {
                    anchors.fill: parent
                }

                Flickable {
                    id: list

                    anchors.fill: parent
                    anchors.margins: 8
                    contentHeight: what.height
                    clip: true

                    Loader {
                        id: what

                        width: list.width
                        sourceComponent: bar.open === "system" ? system : bar.open === "window" ? window : program
                    }
                }
            }

            Component {
                id: system

                SystemMenu {
                    onDone: bar.open = ""
                }
            }

            Component {
                id: window

                WindowMenu {
                    onDone: bar.open = ""
                }
            }

            Component {
                id: program

                Column {
                    id: entries

                    // The way into a menu inside a menu, and back.
                    property var way: []
                    readonly property bool first: bar.open === "all" && !way.length

                    Connections {
                        target: bar

                        function onOpenChanged(): void {
                            entries.way = [];
                        }
                    }

                    MenuLine {
                        visible: entries.way.length > 0
                        text: qsTr("‹ Back")
                        onUsed: {
                            entries.way = entries.way.slice(0, -1);
                            const last = entries.way[entries.way.length - 1] ?? bar.open;
                            if (last !== "all")
                                Menus.read(Number(last));
                        }
                    }

                    Repeater {
                        model: entries.first ? Menus.titles : Menus.page

                        Loader {
                            id: entry

                            required property var modelData

                            width: entries.width
                            sourceComponent: modelData.line ? gap : choice

                            Component {
                                id: gap

                                MenuGap {}
                            }

                            Component {
                                id: choice

                                MenuLine {
                                    text: entry.modelData.text
                                    keys: entry.modelData.keys
                                    ticked: entry.modelData.ticked
                                    more: entry.modelData.more
                                    enabled: entry.modelData.on
                                    onUsed: {
                                        const id = entry.modelData.id;
                                        if (entry.modelData.more) {
                                            entries.way = [...entries.way, id];
                                            Menus.read(id);
                                        } else {
                                            Menus.use(id);
                                            bar.open = "";
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
