import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import Quickshell.Wayland
import org.kde.kirigami as Kirigami

// "Waterline": one line along the bottom, and everything rises out of it.
PanelWindow {
    id: line

    // What has risen: "", "programs", "happens", "controls", "wallpaper", "clipboard", "widgets" or "task" (a program's menu).
    property string open: ""
    readonly property real top: height - Theme.line
    readonly property var player: Mpris.players.values.find(one => one.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property var battery: UPower.displayDevice
    // News first, then work, then music.
    readonly property string news: Activities.news || player?.trackTitle || ""
    // A new message rises by itself when nothing else is up.
    readonly property var message: !Desk.islandOnTop && open === "" && !Speech.busy ? Notices.fresh[0] ?? null : null
    readonly property bool risen: open === "happens" && !Desk.islandOnTop
    readonly property string titles: open === "happens" ? (isle.item?.titles ?? happens.titles) : programs.titles
    readonly property string measure: isle.item?.measure ?? `wave ${Math.round(middle.w)}x${Math.round(middle.h)}`
    readonly property alias choices: task.choices
    // What stands in the panel of the controls.
    readonly property var side: ({
            controls,
            wallpaper: pictures,
            clipboard: clips,
            networks,
            power,
            focus: focusing
        })[open] ?? (Quick.panels.includes(open) ? extras : null)
    // Where the program begins whose menu is open.
    property real taskAt: 20

    // The edge of the water: a level line, with a wave or a room at each swell.
    readonly property string outline: {
        let way = `M0 ${top}`;
        const swells = [mark, left, middle, right].filter(one => one.h > 0.3).sort((a, b) => a.x - b.x);
        for (const one of swells) {
            const {
                x,
                w,
                h,
                foot
            } = one;
            const up = top - h;
            const from = x - foot;
            const to = x + w + foot;
            if (h < 40) {
                // At rest: a soft wave without corners.
                const in_ = Math.min(w * 0.3, 70);
                const half = (foot + in_) / 2;
                way += `L${from} ${top}C${from + half} ${top} ${from + half} ${up} ${x + in_} ${up}L${x + w - in_} ${up}C${to - half} ${up} ${to - half} ${top} ${to} ${top}`;
                continue;
            }
            const r = 22;
            way += `L${from} ${top}Q${x} ${top} ${x} ${top - r}L${x} ${up + r}Q${x} ${up} ${x + r} ${up}L${x + w - r} ${up}Q${x + w} ${up} ${x + w} ${up + r}L${x + w} ${top - r}Q${x + w} ${top} ${to} ${top}`;
        }
        return way + `L${width} ${top}L${width} ${height}L0 ${height}Z`;
    }

    function show(what: string): void {
        // Only Horizon has that.
        if (what === "still")
            return;
        open = open === what ? "" : what;
        if (open === "programs")
            programs.begin();
        if (risen)
            happens.begin();
        if (open === "controls")
            Light.refresh();
        if (open === "clipboard") {
            everything.forceActiveFocus();
            Clipboard.refresh();
        }
    }

    function menu(index: int): void {
        const tab = tabList.itemAt(index);
        if (!tab)
            return;
        taskAt = Math.max(20, Math.min(width - 320, tabs.x + tab.x));
        task.begin(index);
        open = "task";
    }

    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    implicitHeight: Math.min(660, (screen?.height ?? 800) - 20)
    exclusiveZone: Theme.line
    color: "transparent"
    WlrLayershell.namespace: "wisos-line"
    WlrLayershell.layer: WlrLayer.Top
    // An Island on top takes the keyboard itself.
    WlrLayershell.keyboardFocus: open && (open !== "happens" || risen) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Closed, only the line and a risen message take clicks. Open, a click beside closes.
    mask: Region {
        item: line.open ? everything : bar

        Region {
            item: line.message ? middleRoom : time
        }
    }

    LazyLoader {
        id: isle

        active: Desk.islandOnTop

        Isle {
            shore: line
            screen: line.screen
        }
    }

    Swell {
        id: mark

        readonly property Item tab: tabs.current

        x: tab ? tabs.x + tab.x + 8 : 80
        w: tab ? tab.width - 16 : 60
        h: tab && !["programs", "widgets", "task", "system"].includes(line.open) ? 8 : 0
        foot: 16
    }

    Swell {
        id: left

        x: line.open === "task" ? line.taskAt : 20
        w: ["task", "system"].includes(line.open) ? 300 : Math.min(560, line.width - 40)
        h: line.open === "programs" ? programs.implicitHeight + 40 : line.open === "widgets" ? gallery.implicitHeight + 40 : line.open === "task" ? task.implicitHeight + 34 : line.open === "system" ? system.height + 34 : 0
    }

    Swell {
        id: middle

        readonly property real room: Math.min(line.risen ? 440 : line.message ? 388 : time.width, line.width - 40)

        x: (line.width - room) / 2
        w: room
        h: Desk.islandOnTop ? 0 : line.risen ? Math.min(happens.implicitHeight + 44, line.top - 10) : line.message ? card.height + 40 : line.news || Speech.busy ? 24 : 16
        foot: h < 40 ? 44 : 22
    }

    Swell {
        id: right

        x: line.width - w - 20
        w: 348
        h: line.side ? line.side.implicitHeight + 40 : 0
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Item {
        id: everything

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: line.open = ""
        Keys.onPressed: event => {
            if (line.open === "clipboard" && event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
                clips.item?.use(event.key - Qt.Key_1);
        }

        MouseArea {
            anchors.fill: parent
            enabled: line.open !== ""
            onClicked: line.open = ""
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.glass
                strokeColor: Theme.edge
                strokeWidth: 1

                PathSvg {
                    path: line.outline
                }
            }
        }

        Room {
            swell: left
            up: ["programs", "widgets", "task", "system"].includes(line.open)

            Programs {
                id: programs

                visible: !["widgets", "task", "system"].includes(line.open)
                up: line.open === "programs"
                x: 24
                y: 22
                width: parent.width - 48
                height: implicitHeight
                onDone: line.open = ""
            }

            Drawer {
                id: gallery

                shown: line.open === "widgets"
                x: 24
                y: 22
                width: parent.width - 48
                height: implicitHeight
                sourceComponent: Gallery {
                    up: gallery.shown
                    onDone: line.open = ""
                }
            }

            Drawer {
                id: system

                shown: line.open === "system"
                x: 12
                y: 14
                width: parent.width - 24
                sourceComponent: SystemMenu {
                    onDone: line.open = ""
                }
            }

            TaskMenu {
                id: task

                visible: line.open === "task"
                x: 12
                y: 14
                width: parent.width - 24
                onDone: line.open = ""
            }
        }

        Room {
            id: middleRoom

            swell: middle
            up: line.risen || line.message !== null

            Flickable {
                visible: line.risen
                anchors.fill: parent
                anchors.margins: 22
                anchors.bottomMargin: 10
                contentHeight: happens.implicitHeight
                clip: true

                Happens {
                    id: happens

                    width: parent.width
                    up: line.risen
                    player: line.player
                    today: clock.date
                    onDone: line.open = ""
                    onLeads: what => line.show(what)
                }
            }

            NoticeCard {
                id: card

                visible: line.message !== null
                x: (parent.width - width) / 2
                y: 16
                notice: line.message
            }

            HoverHandler {
                id: reading
            }

            Timer {
                interval: 6000
                running: line.message !== null && !reading.hovered && line.message.urgency !== NotificationUrgency.Critical
                onTriggered: Notices.hide(line.message)
            }
        }

        Room {
            swell: right
            up: line.side !== null

            Controls {
                id: controls

                visible: line.side === null || line.side === controls
                x: 22
                y: 18
                width: parent.width - 44
                window: line
                onDone: line.open = ""
                onWallpaper: line.open = "wallpaper"
                onClipboard: line.show("clipboard")
                onWidgets: line.open = "widgets"
                onPanel: what => line.open = what
            }

            Drawer {
                id: pictures

                shown: line.open === "wallpaper"
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Pictures {
                    onDone: line.open = ""
                }
            }

            Drawer {
                id: clips

                shown: line.open === "clipboard"
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Clips {
                    onDone: line.open = ""
                }
            }

            Drawer {
                id: networks

                shown: line.open === "networks"
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Networks {
                    up: networks.shown
                    onDone: line.open = ""
                }
            }

            Drawer {
                id: power

                shown: line.side === power
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Power {}
            }

            Drawer {
                id: extras

                // The last one stays while the panel closes.
                property string what: ""

                shown: Quick.panels.includes(line.open)
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Extras {
                    name: extras.what
                    onDone: line.open = ""
                    onPanel: what => line.open = what
                }

                Connections {
                    target: line

                    function onOpenChanged(): void {
                        if (Quick.panels.includes(line.open))
                            extras.what = line.open;
                    }
                }
            }

            Drawer {
                id: focusing

                shown: line.side === focusing
                x: 22
                y: 20
                width: parent.width - 44
                sourceComponent: Focus {
                    onDone: line.open = ""
                }
            }
        }

        Item {
            id: bar

            y: line.top
            width: parent.width
            height: Theme.line

            // The water itself is no place to click through.
            MouseArea {
                anchors.fill: parent
                onClicked: line.open = ""
            }

            Item {
                id: start

                x: 8
                width: 46
                height: parent.height
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Programs")
                Accessible.onPressAction: line.show("programs")

                Shape {
                    anchors.centerIn: parent
                    width: 28
                    height: 20
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Theme.accent
                        strokeWidth: 4
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin

                        PathSvg {
                            path: "M2 2L8 18L14 6L20 18L26 2"
                        }
                    }
                }

                // The right button: what concerns the whole PC.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => line.show(mouse.button === Qt.RightButton ? "system" : "programs")
                    onPressAndHold: line.show("system")
                }
            }

            Row {
                id: tabs

                property Item current: null
                readonly property real room: time.x - x - 50
                // Names go when there is no place for them. What they would need is
                // counted, not measured, or they would come and go without end.
                readonly property bool names: {
                    let needs = 0;
                    for (let i = 0; i < tabList.count; i++)
                        needs += tabList.itemAt(i)?.wanted ?? 0;
                    return needs < room;
                }

                x: 60
                height: parent.height

                Repeater {
                    id: tabList

                    model: Windows.all

                    Item {
                        id: tab

                        required property int index
                        required property var model
                        readonly property bool running: model.IsLauncher !== true
                        readonly property bool active: model.IsActive === true
                        readonly property string name: Windows.called(model.AppName, model.display)
                        readonly property real wanted: running ? 50 + Math.min(150, name_.implicitWidth) : 42

                        function use(): void {
                            line.open = "";
                            Windows.use(index, active);
                        }

                        width: tabs.names ? wanted : 42
                        height: tabs.height
                        onActiveChanged: {
                            if (active)
                                tabs.current = tab;
                            else if (tabs.current === tab)
                                tabs.current = null;
                        }
                        Component.onCompleted: if (active)
                            tabs.current = tab
                        Accessible.role: Accessible.Button
                        Accessible.name: name
                        Accessible.description: active ? qsTr("in use") : running ? qsTr("open") : ""
                        Accessible.onPressAction: use()

                        Kirigami.Icon {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 22
                            source: tab.model.decoration
                            scale: press.pressed ? 0.9 : 1
                        }

                        Words {
                            id: name_

                            visible: tab.running && tabs.names
                            x: 40
                            width: Math.min(150, implicitWidth)
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.name
                            color: tab.active ? Theme.text : Theme.soft
                            font.pixelSize: 15
                        }

                        // Without names a dot says that it is open.
                        Rectangle {
                            visible: tab.running && !tabs.names
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 4
                            width: 5
                            height: 5
                            radius: 3
                            color: Theme.accent
                        }

                        MouseArea {
                            id: press

                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            // For a finger, which has no right button.
                            onPressAndHold: line.menu(tab.index)
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    line.menu(tab.index);
                                else if (mouse.button === Qt.MiddleButton)
                                    Windows.another(tab.index);
                                else
                                    tab.use();
                            }
                        }
                    }
                }
            }

            Row {
                anchors.right: state.left
                height: parent.height

                Repeater {
                    model: Desk.folders

                    Item {
                        id: pile

                        required property string modelData

                        function use(): void {
                            const same = line.open === "stack" && Desk.folder === modelData;
                            Desk.folder = modelData;
                            line.open = same ? "" : "stack";
                        }

                        width: 38
                        height: parent.height
                        Accessible.role: Accessible.Button
                        Accessible.name: Desk.folderName(modelData)
                        Accessible.onPressAction: use()

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            source: /download/i.test(pile.modelData) ? "folder-download" : "folder"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: pile.use()
                        }
                    }
                }
            }

            Item {
                id: state

                anchors.right: parent.right
                anchors.rightMargin: 10
                width: signs.width + 20
                height: parent.height
                Accessible.role: Accessible.Button
                Accessible.name: [qsTr("Controls"), Sound.text, charge.visible ? charge.text : ""].filter(text => text).join(", ")
                Accessible.onPressAction: line.show("controls")

                Row {
                    id: signs

                    // Above the button of the controls: a click on the layout changes only that.
                    z: 1
                    anchors.centerIn: parent
                    spacing: 14

                    Words {
                        visible: Notices.all.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Messages: %1").arg(Notices.all.length)
                        color: Theme.soft
                    }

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

                    Words {
                        id: charge

                        visible: line.battery?.isLaptopBattery ?? false
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("%1 %").arg(Math.round((line.battery?.percentage ?? 0) * 100))
                        font.pixelSize: 15
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: line.show("controls")
                }
            }
        }

        // The time, and beside it what goes on. This is the Dynamic Island.
        Item {
            id: time

            visible: !Desk.islandOnTop
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: Math.max(130, now.width + 32)
            height: Theme.line + 14
            Accessible.role: Accessible.Button
            Accessible.name: [hour.text, line.news].filter(text => text).join(", ")
            Accessible.onPressAction: line.show("happens")

            Row {
                id: now

                anchors.centerIn: parent
                spacing: 12

                Words {
                    id: hour

                    anchors.verticalCenter: parent.verticalCenter
                    text: clock.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                    font.pixelSize: 19
                    font.bold: true
                }

                Charge {
                    anchors.verticalCenter: parent.verticalCenter
                }

                SpeechWave {
                    anchors.verticalCenter: parent.verticalCenter
                }

                // How far the only piece of work is.
                Rectangle {
                    readonly property int percent: !Activities.brief && Activities.all.length === 1 ? Activities.all[0].percent : -1

                    visible: percent >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 8
                    radius: 4
                    color: Theme.dip

                    Rectangle {
                        width: parent.width * parent.percent / 100
                        height: parent.height
                        radius: 4
                        color: Theme.accent
                    }
                }

                Words {
                    visible: text && !Speech.busy
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(190, implicitWidth)
                    text: line.news
                    color: Theme.soft
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: line.show("happens")
            }
        }
    }
}
