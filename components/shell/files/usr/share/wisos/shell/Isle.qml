import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Wayland

// Horizon's Dynamic Island: the time always, and beside it what goes on. A second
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
    readonly property bool two: work !== "" && music !== "" && !open && !message

    anchors.top: true
    implicitWidth: 520
    implicitHeight: Math.min(660, (screen?.height ?? 800) - 110)
    // Windows begin below the Island, so that it never covers their titles.
    exclusiveZone: 54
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

    Rectangle {
        id: bead

        y: 10
        x: isle.two ? pill.x + pill.width + 10 : pill.x + pill.width - 42
        width: 38
        height: 38
        radius: 19
        color: "#05070c"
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
            color: "white"
        }

        MouseArea {
            anchors.fill: parent
            enabled: isle.two
            onClicked: isle.shore.show("happens")
        }
    }

    Rectangle {
        id: pill

        y: 10
        x: (isle.width - width) / 2
        width: isle.open ? 440 : isle.message ? card.width + 36 : Math.min(400, Math.max(150, now.implicitWidth + 40))
        height: isle.open ? Math.min(happens.implicitHeight + 44, isle.height - 20) : isle.message ? card.height + 36 : 38
        radius: isle.open || isle.message ? 30 : 19
        // Opened it is a panel like the others, so everything in it can be read.
        color: isle.open || isle.message ? Theme.glass : "#05070c"
        border.color: Theme.edge
        border.width: isle.open || isle.message ? 1 : 0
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
        Behavior on color {
            ColorAnimation {
                duration: Theme.quick
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (!isle.open && !isle.message)
                isle.shore.show("happens")
        }

        Row {
            id: now

            visible: !isle.open && !isle.message
            anchors.centerIn: parent
            spacing: 10

            Words {
                id: hour

                text: clock.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                color: "white"
                font.pixelSize: 15
                font.bold: true
            }

            // On the black of the Island, in light and dark.
            Charge {
                anchors.verticalCenter: parent.verticalCenter
                ink: "white"
                glow: "#7fc0ff"
            }

            SpeechWave {
                anchors.verticalCenter: parent.verticalCenter
                ink: "white"
                glow: "#7fc0ff"
            }

            Words {
                visible: text && !Speech.busy
                width: Math.min(Charging.on ? 150 : 230, implicitWidth)
                text: isle.work || isle.music
                color: "#b9c4d8"
                font.pixelSize: 15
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
