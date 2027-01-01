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
            source: "data:image/svg+xml;utf8," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path d="${key.shape}" fill="#eaf2ec"/></svg>`)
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
                    source: "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30"><path d="M11 23V7l13-3v16" fill="none" stroke="#3fb8a6" stroke-width="2.500"/><circle cx="8" cy="23" r="3.500" fill="#3fb8a6"/><circle cx="21" cy="20" r="3.500" fill="#3fb8a6"/></svg>')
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
                    shape: "M19 5v14L9 12ZM6 5h2.500v14H6Z"
                    enabled: card.model.canGoPrevious ?? false
                    onUsed: card.model.container.Previous()
                }

                Key {
                    name: qsTr("Play or pause")
                    shape: card.model.playbackStatus === Mpris.PlaybackStatus.Playing ? "M7 5h3.500v14H7ZM13.500 5H17v14h-3.500Z" : "M8 5v14l11-7Z"
                    enabled: card.model.canControl ?? false
                    onUsed: card.model.container.PlayPause()
                }

                Key {
                    name: qsTr("Next song")
                    shape: "M5 5v14l10-7ZM15.500 5H18v14h-2.500Z"
                    enabled: card.model.canGoNext ?? false
                    onUsed: card.model.container.Next()
                }
            }
        }
    }
}
