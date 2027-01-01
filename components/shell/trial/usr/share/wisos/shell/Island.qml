import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

PanelWindow {
    id: island

    // The one that plays; otherwise one that waits.
    readonly property var player: Mpris.players.values.find(one => one.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property var tasks: Activities.all
    readonly property bool busy: player !== null || tasks.length > 0
    // What the closed pill says: news first, then work, then music.
    readonly property string words: Activities.brief || (tasks.length > 1 ? qsTr("%1 activities").arg(tasks.length) : tasks[0]?.title) || player?.trackTitle || ""
    property bool open: false

    onBusyChanged: if (!busy)
        open = false

    anchors.top: true
    implicitWidth: 420
    implicitHeight: 360
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "wisos-island"
    WlrLayershell.layer: WlrLayer.Overlay
    // Beside the pill, clicks go to what lies below.
    mask: Region {
        item: pill
    }

    Rectangle {
        id: pill

        y: 3
        anchors.horizontalCenter: parent.horizontalCenter
        width: island.open ? 400 : island.words ? 260 : 96
        height: island.open ? (island.player ? 136 : 20) + 50 * island.tasks.length : 26
        radius: island.open ? 28 : 13
        color: "#0b0d12"
        clip: true
        Accessible.role: Accessible.Button
        Accessible.name: island.words || qsTr("No activity")
        Accessible.onPressAction: island.open = !island.open && island.busy

        Behavior on width {
            NumberAnimation {
                duration: Theme.moves ? 260 : 0
                easing.type: Easing.OutBack
                easing.overshoot: 0.8
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: Theme.moves ? 260 : 0
                easing.type: Easing.OutCubic
            }
        }

        HoverHandler {
            id: pointer
        }

        // It must not stay in front of the windows.
        Timer {
            interval: 3000
            running: island.open && !pointer.hovered
            onTriggered: island.open = false
        }

        MouseArea {
            anchors.fill: parent
            onClicked: island.open = !island.open && island.busy
        }

        Text {
            id: title

            anchors.horizontalCenter: parent.horizontalCenter
            y: island.open ? 22 : 5
            visible: !island.open || island.player !== null
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: island.open ? island.player?.trackTitle ?? "" : island.words
            textFormat: Text.PlainText
            color: "white"
            font.pixelSize: island.open ? 16 : 12
        }

        // How far the closed pill's only activity is.
        Rectangle {
            visible: !island.open && !Activities.brief && island.tasks.length === 1 && island.tasks[0].percent >= 0
            anchors.bottom: parent.bottom
            width: parent.width * (island.tasks[0]?.percent ?? 0) / 100
            height: 3
            color: Theme.accent
        }

        Column {
            visible: island.open
            x: 24
            y: island.player ? 130 : 12
            width: parent.width - 48

            Repeater {
                model: island.tasks

                Item {
                    id: task

                    required property var modelData

                    width: parent.width
                    height: 50
                    Accessible.role: Accessible.ProgressBar
                    Accessible.name: [modelData.title, modelData.detail, modelData.percent >= 0 ? modelData.percent + " %" : ""].filter(text => text).join(", ")

                    Text {
                        width: parent.width - 50
                        elide: Text.ElideRight
                        text: task.modelData.title
                        textFormat: Text.PlainText
                        color: "white"
                        font.pixelSize: 13
                    }

                    Text {
                        anchors.right: parent.right
                        text: task.modelData.percent >= 0 ? task.modelData.percent + " %" : ""
                        color: "#a9b1c2"
                        font.pixelSize: 12
                    }

                    Text {
                        y: 17
                        width: parent.width
                        elide: Text.ElideRight
                        text: task.modelData.detail
                        textFormat: Text.PlainText
                        color: "#a9b1c2"
                        font.pixelSize: 11
                    }

                    Rectangle {
                        visible: task.modelData.percent >= 0
                        y: 35
                        width: parent.width
                        height: 4
                        radius: 2
                        color: "#262b36"

                        Rectangle {
                            width: parent.width * task.modelData.percent / 100
                            height: parent.height
                            radius: 2
                            color: Theme.accent
                        }
                    }
                }
            }
        }

        Text {
            visible: island.open && island.player !== null
            anchors.top: title.bottom
            anchors.topMargin: 4
            anchors.horizontalCenter: parent.horizontalCenter
            text: island.player?.trackArtist ?? ""
            color: "#a9b1c2"
            font.pixelSize: 12
        }

        Row {
            visible: island.open && island.player !== null
            y: 86
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14

            IslandButton {
                text: qsTr("Back")
                enabled: island.player?.canGoPrevious ?? false
                onUsed: island.player.previous()
            }

            IslandButton {
                text: island.player?.isPlaying ? qsTr("Pause") : qsTr("Play")
                enabled: island.player?.canTogglePlaying ?? false
                onUsed: island.player.togglePlaying()
            }

            IslandButton {
                text: qsTr("Next")
                enabled: island.player?.canGoNext ?? false
                onUsed: island.player.next()
            }
        }
    }
}
