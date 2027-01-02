import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Wayland

// "Horizon": a Dock in the middle, with programs and controls above it, and an island at the top.
PanelWindow {
    id: shore

    // What is open: "", "programs", "controls", "wallpaper", "clipboard", "widgets", "task" (a program's menu), "happens" (in the island) or "still".
    property string open: ""
    readonly property string titles: open === "happens" ? island.titles : programs.titles
    readonly property alias choices: task.choices
    readonly property string measure: island.measure
    // What stands in the panel of the controls.
    readonly property var side: ({
            controls,
            wallpaper: pictures,
            clipboard: clips,
            networks,
            power,
            focus: focusing
        })[open] ?? (Quick.panels.includes(open) ? extras : null)
    // The middle of the program whose menu is open.
    property real taskAt: 0
    readonly property var battery: UPower.displayDevice

    function show(what: string): void {
        open = open === what ? "" : what;
        if (open === "programs")
            programs.begin();
        if (open === "system")
            taskAt = start.mapToItem(everything, start.width / 2, 0).x;
        if (open === "controls")
            Light.refresh();
        if (open === "clipboard") {
            everything.forceActiveFocus();
            Clipboard.refresh();
        }
    }

    function menu(index: int): void {
        const key = keys.itemAt(index);
        if (!key)
            return;
        taskAt = key.mapToItem(everything, key.width / 2, 0).x;
        task.begin(index);
        open = "task";
    }

    onOpenChanged: desk.still = open === "still"

    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    implicitHeight: Math.min(740, (screen?.height ?? 800) - 70)
    exclusiveZone: 84
    color: "transparent"
    WlrLayershell.namespace: "wisos-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open && !["still", "happens"].includes(open) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region {
        item: shore.open === "still" ? null : shore.open ? everything : dock
    }

    Isle {
        id: island

        shore: shore
        screen: shore.screen
        visible: shore.open !== "still"
    }

    // Stillness: all work sinks away, and only the time stays. Nothing is closed.
    QtObject {
        id: desk

        property bool still: false

        onStillChanged: {
            Desk.still = still;
            still ? Windows.putAway() : Windows.bringBack();
        }
    }

    LazyLoader {
        active: shore.open === "still"

        Stillness {
            screen: shore.screen
            onDone: shore.open = ""
        }
    }

    Item {
        id: everything

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: shore.open = ""
        Keys.onPressed: event => {
            if (shore.open === "clipboard" && event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
                clips.item?.use(event.key - Qt.Key_1);
        }

        MouseArea {
            anchors.fill: parent
            enabled: shore.open !== ""
            onClicked: shore.open = ""
        }

        Sheet {
            up: shore.open === "programs" || shore.open === "widgets"
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(860, parent.width - 32)
            height: programs.height + 44
            floor: dock.y

            Programs {
                id: programs

                visible: shore.open !== "widgets"
                up: shore.open === "programs"
                columns: 6
                x: 26
                y: 22
                width: parent.width - 52
                height: Math.min(566, dock.y - 70)
                onDone: shore.open = ""
            }

            Drawer {
                id: gallery

                shown: shore.open === "widgets"
                x: 26
                y: 22
                width: parent.width - 52
                height: programs.height
                sourceComponent: Gallery {
                    up: gallery.shown
                    onDone: shore.open = ""
                }
            }
        }

        Sheet {
            up: shore.side !== null
            x: Math.min(parent.width - width - 16, dock.x + dock.width - width)
            width: 392
            height: (shore.side ?? controls).implicitHeight + 40
            floor: dock.y

            Controls {
                id: controls

                visible: shore.side === null || shore.side === controls
                x: 22
                y: 20
                width: parent.width - 44
                window: shore
                onDone: shore.open = ""
                onWallpaper: shore.open = "wallpaper"
                onClipboard: shore.show("clipboard")
                onWidgets: shore.open = "widgets"
                onPanel: what => shore.open = what
            }

            Drawer {
                id: pictures

                shown: shore.open === "wallpaper"
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Pictures {
                    onDone: shore.open = ""
                }
            }

            Drawer {
                id: clips

                shown: shore.open === "clipboard"
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Clips {
                    onDone: shore.open = ""
                }
            }

            Drawer {
                id: networks

                shown: shore.open === "networks"
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Networks {
                    up: networks.shown
                    onDone: shore.open = ""
                }
            }

            Drawer {
                id: power

                shown: shore.side === power
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Power {}
            }

            Drawer {
                id: extras

                // The last one stays while the panel closes.
                property string what: ""

                shown: Quick.panels.includes(shore.open)
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Extras {
                    name: extras.what
                    onDone: shore.open = ""
                    onPanel: what => shore.open = what
                }

                Connections {
                    target: shore

                    function onOpenChanged(): void {
                        if (Quick.panels.includes(shore.open))
                            extras.what = shore.open;
                    }
                }
            }

            Drawer {
                id: focusing

                shown: shore.side === focusing
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Focus {
                    onDone: shore.open = ""
                }
            }
        }

        Sheet {
            up: shore.open === "task" || shore.open === "system"
            x: Math.max(16, Math.min(parent.width - width - 16, shore.taskAt - width / 2))
            width: 300
            height: (shore.open === "system" ? system.height : task.implicitHeight) + 24
            floor: dock.y

            Drawer {
                id: system

                shown: shore.open === "system"
                x: 12
                y: 12
                width: parent.width - 24
                sourceComponent: SystemMenu {
                    onDone: shore.open = ""
                }
            }

            TaskMenu {
                id: task

                visible: shore.open !== "system"
                x: 12
                y: 12
                width: parent.width - 24
                onDone: shore.open = ""
            }
        }

        Rectangle {
            id: dock

            anchors.horizontalCenter: parent.horizontalCenter
            y: shore.open === "still" ? parent.height : parent.height - height - 12
            width: row.width + 20
            height: 72
            radius: 24
            color: Theme.glass
            border.color: Theme.edge
            border.width: 1

            Behavior on y {
                NumberAnimation {
                    duration: Theme.moves ? 500 : 0
                    easing.type: Easing.OutCubic
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: shore.open = ""
            }

            Row {
                id: row

                x: 10
                height: parent.height
                spacing: 2

                DockKey {
                    id: start

                    name: qsTr("Programs")
                    sign: "wisos-start"
                    running: shore.open === "programs"
                    active: running
                    onUsed: shore.show("programs")
                    onMenu: shore.show("system")
                }

                Repeater {
                    id: keys

                    model: Windows.all

                    DockKey {
                        required property int index
                        required property var model

                        name: Windows.called(model.AppName, model.display)
                        sign: model.decoration
                        running: model.IsLauncher !== true
                        active: model.IsActive === true
                        badge: model.ChildCount > 1 ? model.ChildCount : 0
                        onUsed: {
                            shore.open = "";
                            Windows.use(index, active);
                        }
                        onAnother: Windows.another(index)
                        onMenu: shore.menu(index)
                    }
                }

                DockGap {}

                Repeater {
                    model: Desk.folders

                    DockKey {
                        required property string modelData

                        name: Desk.folderName(modelData)
                        sign: /download/i.test(modelData) ? "folder-download" : "folder"
                        running: shore.open === "stack" && Desk.folder === modelData
                        active: running
                        onUsed: {
                            const same = running;
                            Desk.folder = modelData;
                            shore.open = same ? "" : "stack";
                        }
                    }
                }

                DockKey {
                    name: qsTr("All windows")
                    sign: Qt.resolvedUrl("signs/windows.svg")
                    onUsed: {
                        shore.open = "";
                        Actions.allWindows();
                    }
                }

                DockKey {
                    name: qsTr("Widgets")
                    sign: Qt.resolvedUrl("signs/widgets.svg")
                    onUsed: shore.show("widgets")
                }

                DockKey {
                    name: qsTr("Stillness")
                    sign: Qt.resolvedUrl("signs/stillness.svg")
                    onUsed: shore.show("still")
                }

                DockKey {
                    name: qsTr("Bin")
                    sign: Qt.resolvedUrl("signs/bin.svg")
                    onUsed: {
                        shore.open = "";
                        Actions.bin();
                    }
                }

                DockGap {}

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: signs.width + 28
                    height: 48
                    radius: 16
                    color: point.hovered || shore.open === "controls" ? Theme.dip : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: [qsTr("Controls"), Sound.text, charge.visible ? charge.text : ""].filter(text => text).join(", ")
                    Accessible.onPressAction: shore.show("controls")

                    HoverHandler {
                        id: point
                    }

                    Row {
                        id: signs

                        // Above the button of the controls: a click on the layout changes only that.
                        z: 1
                        anchors.centerIn: parent
                        spacing: 12

                        KeySign {
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Sign {
                            visible: Notices.quiet
                            anchors.verticalCenter: parent.verticalCenter
                            source: "notifications-disabled"
                        }

                        Sign {
                            anchors.verticalCenter: parent.verticalCenter
                            source: Sound.muted || !Sound.there ? "audio-volume-muted" : "audio-volume-high"
                        }

                        Sign {
                            visible: !charge.visible
                            anchors.verticalCenter: parent.verticalCenter
                            source: "configure"
                        }

                        Words {
                            id: charge

                            visible: shore.battery?.isLaptopBattery ?? false
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("%1 %").arg(Math.round((shore.battery?.percentage ?? 0) * 100))
                            font.pixelSize: 15
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: shore.show("controls")
                    }
                }
            }
        }
    }
}
