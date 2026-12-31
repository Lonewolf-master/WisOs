import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

PanelWindow {
    id: island

    // The one that plays; otherwise one that waits.
    readonly property var player: Mpris.players.values.find(one => one.isPlaying) ?? Mpris.players.values[0] ?? null
    property bool open: false

    onPlayerChanged: if (!player)
        open = false

    anchors.top: true
    implicitWidth: 420
    implicitHeight: 150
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
        width: island.open ? 400 : island.player ? 260 : 96
        height: island.open ? 136 : 26
        radius: island.open ? 28 : 13
        color: "#0b0d12"
        clip: true
        Accessible.role: Accessible.Button
        Accessible.name: island.player ? qsTr("Playing: %1").arg(island.player.trackTitle) : qsTr("No activity")
        Accessible.onPressAction: island.open = !island.open && island.player !== null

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
            onClicked: island.open = !island.open && island.player !== null
        }

        Text {
            id: title

            anchors.horizontalCenter: parent.horizontalCenter
            y: island.open ? 22 : 5
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: island.player?.trackTitle ?? ""
            color: "white"
            font.pixelSize: island.open ? 16 : 12
        }

        Text {
            visible: island.open
            anchors.top: title.bottom
            anchors.topMargin: 4
            anchors.horizontalCenter: parent.horizontalCenter
            text: island.player?.trackArtist ?? ""
            color: "#a9b1c2"
            font.pixelSize: 12
        }

        Row {
            visible: island.open
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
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
