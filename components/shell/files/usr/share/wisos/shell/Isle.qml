import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import Quickshell.Wayland
import "island.js" as Islands

// The Dynamic Island in the shape that the user chose, for every design that has it on top: the time always, and beside it what goes on. A second
// thing splits off as a drop of its own, such as copying beside music.
PanelWindow {
    id: isle

    required property var shore
    readonly property alias titles: happens.titles
    readonly property var player: Mpris.players.values.find(one => one.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool open: shore.open === "happens"
    readonly property var message: shore.open === "" && !Speech.busy ? Notices.fresh[0] ?? null : null
    readonly property string work: Activities.news
    readonly property string music: player?.trackTitle ?? ""
    readonly property bool large: open || message !== null
    readonly property string shape: Desk.island
    readonly property bool dial: shape === "dial"
    readonly property bool bare: shape === "thread" && !large
    readonly property bool pearls: shape === "pearls" && !large
    readonly property real size: Desk.islandSize
    readonly property int gap: Islands.gaps[shape]
    readonly property int high: Math.round(Islands.highs[shape] * size)
    // Horizon's is black as the night, Waterline's is water. Without a surface the words are white.
    readonly property color ink: bare || Theme.horizon ? "white" : Theme.text
    readonly property color quiet: bare ? "white" : Theme.horizon ? "#b9c4d8" : Theme.soft
    readonly property color glow: Theme.horizon ? "#7fc0ff" : Theme.accent
    readonly property color skin: Theme.horizon ? "#05070c" : Theme.glass
    readonly property bool two: shape === "pebble" && work !== "" && music !== "" && !large
    // For the tests.
    readonly property string measure: `${shape} ${Math.round(pill.width)}x${Math.round(pill.height)}`

    anchors.top: true
    implicitWidth: 520
    implicitHeight: Math.min(660, (screen?.height ?? 800) - 110)
    // Windows begin below the Island, so that it never covers their titles.
    exclusiveZone: Math.max(54, gap + high + 6)
    color: "transparent"
    WlrLayershell.namespace: "wisos-island"
    // Above the surface that closes things with a click beside them.
    WlrLayershell.layer: WlrLayer.Overlay
    // Words typed while it is open are for its search.
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onOpenChanged: if (open)
        happens.begin()
    mask: Region {
        item: pill

        Region {
            item: bead
        }

        Region {
            item: pearl
        }

        Region {
            item: power
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    component Flow: SpringAnimation {
        spring: 4.5
        damping: 0.38
        epsilon: 0.3
    }

    component Pearl: Rectangle {
        id: one

        property string sign: ""
        property string word: ""
        property string what: "happens"

        y: pill.y
        width: isle.high
        height: isle.high
        radius: height / 2
        color: isle.skin
        border.color: Theme.edge
        border.width: Theme.horizon ? 0 : 1
        visible: isle.pearls
        Accessible.role: Accessible.Button
        Accessible.name: word || (what === "controls" ? qsTr("Controls") : qsTr("What happens now"))
        Accessible.onPressAction: isle.shore.show(what)

        Sign {
            visible: !one.word
            anchors.centerIn: parent
            source: one.sign
            color: isle.ink
        }

        Words {
            visible: one.word
            anchors.centerIn: parent
            text: one.word
            color: isle.ink
            font.pixelSize: Math.round(12 * isle.size)
            font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: isle.shore.show(one.what)
        }
    }

    // Left what goes on, right the battery or the sound.
    Pearl {
        id: pearl

        x: pill.x - width - 8
        sign: isle.work ? "view-refresh" : isle.music ? "media-playback-start" : Notices.quiet ? "notifications-disabled" : "notifications"
    }

    Pearl {
        id: power

        x: pill.x + pill.width + 8
        sign: "audio-volume-high"
        word: UPower.displayDevice?.isLaptopBattery ? String(Math.round(UPower.displayDevice.percentage * 100)) : ""
        what: "controls"
    }

    Rectangle {
        id: bead

        y: isle.gap
        x: isle.two ? pill.x + pill.width + 10 : pill.x + pill.width - isle.high - 4
        width: isle.high
        height: isle.high
        radius: height / 2
        color: isle.skin
        visible: isle.shape === "pebble"
        scale: isle.two ? 1 : 0.6

        Behavior on x {
            enabled: Theme.moves

            Flow {}
        }
        Behavior on scale {
            enabled: Theme.moves

            Flow {}
        }

        Sign {
            visible: isle.two
            anchors.centerIn: parent
            source: "media-playback-start"
            color: isle.ink
        }

        MouseArea {
            anchors.fill: parent
            enabled: isle.two
            onClicked: isle.shore.show("happens")
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: isle.large ? Theme.glass : isle.skin
            strokeColor: isle.large || !Theme.horizon ? Theme.edge : "transparent"
            strokeWidth: 1

            Behavior on fillColor {
                ColorAnimation {
                    duration: Theme.quick
                }
            }

            PathSvg {
                path: Islands.outline(isle.shape, isle.width, pill.width, pill.height, (pill.height - isle.high) / 110, isle.high)
            }
        }
    }

    Item {
        id: pill

        y: isle.gap
        x: (isle.width - width) / 2
        width: isle.open ? 440 : isle.message ? card.width + 36 : isle.dial ? Math.max(isle.high, now.implicitWidth + (now.more ? 22 : 0)) : Math.min(400, Math.max(Math.round(104 * isle.size), now.implicitWidth + 2 * Islands.sides[isle.shape]))
        height: isle.open ? Math.min(happens.implicitHeight + 44, isle.height - 20) : isle.message ? card.height + 36 : isle.high
        clip: true
        Keys.onEscapePressed: isle.shore.open = ""
        Accessible.role: Accessible.Button
        Accessible.name: [hour.text, isle.work, isle.music].filter(text => text).join(", ")
        Accessible.onPressAction: isle.shore.show("happens")

        Behavior on width {
            enabled: Theme.moves

            Flow {}
        }
        Behavior on height {
            enabled: Theme.moves

            Flow {}
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (!isle.open && !isle.message)
                isle.shore.show("happens")
        }

        Row {
            id: now

            // Something stands beside the time.
            readonly property bool more: Charging.on || Speech.busy || Speech.phase === "offer" || what.text !== ""

            visible: !isle.large
            x: isle.dial ? 0 : Math.round((parent.width - width) / 2)
            anchors.verticalCenter: parent.verticalCenter
            // A half sun has its room near the edge.
            anchors.verticalCenterOffset: isle.shape === "sunrise" ? -4 : isle.shape === "thread" ? -2 : 0
            spacing: 10

            Words {
                id: hour

                readonly property string full: clock.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)

                // The round clock has no room for "AM" and "PM".
                text: isle.dial ? full.replace(/[^0-9:.]+/g, "") : full
                width: isle.dial ? isle.high : implicitWidth
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                color: isle.ink
                style: isle.bare ? Text.Outline : Text.Normal
                styleColor: "#99000000"
                font.pixelSize: Math.round(15 * isle.size)
                font.bold: true
            }

            Charge {
                anchors.verticalCenter: parent.verticalCenter
                ink: isle.ink
                glow: isle.glow
            }

            SpeechWave {
                anchors.verticalCenter: parent.verticalCenter
                ink: isle.ink
                glow: isle.glow
            }

            // Music: the desktop is not told how loud a song is, so these only show that it plays.
            Bars {
                id: beat

                visible: isle.music !== "" && !isle.work && !Speech.busy
                anchors.verticalCenter: parent.verticalCenter
                glow: isle.glow
                levels: [0.3, 0.7, 0.45, 0.85, 0.4]

                Timer {
                    interval: 180
                    repeat: true
                    running: beat.visible && Theme.moves && isle.player?.isPlaying === true
                    onTriggered: beat.levels = beat.levels.map(() => 0.15 + Math.random() * 0.85)
                }
            }

            Words {
                id: what

                visible: text && !Speech.busy
                width: Math.min(Charging.on ? 150 : 230, implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: isle.work || isle.music
                color: isle.quiet
                style: isle.bare ? Text.Outline : Text.Normal
                styleColor: "#99000000"
                font.pixelSize: Math.round(15 * isle.size)
            }
        }

        Flickable {
            visible: isle.open
            anchors.fill: parent
            anchors.margins: 22
            contentHeight: happens.implicitHeight
            clip: true

            Happens {
                id: happens

                width: 396
                up: isle.open
                player: isle.player
                today: clock.date
                onDone: isle.shore.open = ""
                onLeads: what => isle.shore.show(what)
            }
        }

        NoticeCard {
            id: card

            visible: isle.message !== null
            x: 18
            y: 18
            notice: isle.message
        }

        HoverHandler {
            id: reading
        }

        Timer {
            interval: 6000
            running: isle.message !== null && !reading.hovered && isle.message.urgency !== NotificationUrgency.Critical
            onTriggered: Notices.hide(isle.message)
        }
    }
}
