import QtQuick
import org.kde.plasma.private.mpris as Mpris
import "file:///usr/share/wisos/start"

// The song that plays, with its three buttons. They work while the PC stays locked.
Item {
    width: 380
    height: 84
    visible: songs.count > 0

    component Key: Rectangle {
        id: key

        required property string name
        // A file beside this one: KDE's program shows no drawing that is written in the code.
        required property string shape
        signal used

        width: 40
        height: 40
        radius: 20
        opacity: enabled ? 1 : 0.4
        color: area.containsMouse || activeFocus ? "#2a5a60" : "transparent"
        border.color: activeFocus ? "#ffc061" : "transparent"
        border.width: 2
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: name
        Accessible.onPressAction: used()
        Keys.onReturnPressed: used()
        Keys.onEnterPressed: used()
        Keys.onSpacePressed: used()

        Image {
            anchors.centerIn: parent
            source: key.shape + ".svg"
        }

        // The password keeps the keyboard: a click here takes nothing away from it.
        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            onClicked: key.used()
        }
    }

    Repeater {
        id: songs

        model: Mpris.MultiplexerModel {}

        Rectangle {
            id: card

            required property var model

            width: 380
            height: 84
            radius: 22
            color: "#cc12363d"

            Rectangle {
                x: 12
                y: 12
                width: 60
                height: 60
                radius: 12
                color: "#1d4e55"

                Image {
                    visible: cover.status !== Image.Ready
                    anchors.centerIn: parent
                    source: "song.svg"
                }

                // Only a picture on this PC: a locked PC asks the internet for nothing.
                Image {
                    id: cover

                    anchors.fill: parent
                    source: String(card.model.artUrl ?? "").startsWith("file://") ? card.model.artUrl : ""
                    sourceSize: Qt.size(120, 120)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            WaterWords {
                x: 86
                y: 20
                width: 158
                text: card.model.track || qsTr("Music")
                font.bold: true
            }

            WaterWords {
                x: 86
                y: 43
                width: 158
                text: card.model.artist || card.model.identity || ""
                color: "#b9d2cc"
                font.pixelSize: 14
            }

            Row {
                x: 248
                anchors.verticalCenter: parent.verticalCenter

                Key {
                    name: qsTr("Song before")
                    shape: "song-before"
                    enabled: card.model.canGoPrevious ?? false
                    onUsed: card.model.container.Previous()
                }

                Key {
                    name: qsTr("Play or pause")
                    shape: card.model.playbackStatus === Mpris.PlaybackStatus.Playing ? "song-pause" : "song-play"
                    enabled: card.model.canControl ?? false
                    onUsed: card.model.container.PlayPause()
                }

                Key {
                    name: qsTr("Next song")
                    shape: "song-next"
                    enabled: card.model.canGoNext ?? false
                    onUsed: card.model.container.Next()
                }
            }
        }
    }
}
