import QtQuick
import Quickshell

// What happens now: music, work in progress, messages, and the month.
Column {
    id: happens

    required property var player
    required property date today

    spacing: 16

    Item {
        visible: happens.player !== null
        width: parent.width
        height: 64

        Image {
            id: cover

            // Only pictures that lie on this PC: a song must not call the internet.
            readonly property string art: happens.player?.trackArtUrl ?? ""

            visible: status === Image.Ready
            width: visible ? 64 : 0
            height: 64
            source: art.startsWith("file:") ? art : ""
            sourceSize: Qt.size(128, 128)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        Column {
            anchors.left: cover.right
            anchors.leftMargin: cover.visible ? 14 : 0
            anchors.right: keys.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter

            Words {
                width: parent.width
                text: happens.player?.trackTitle ?? ""
                font.pixelSize: 16
                font.bold: true
            }

            Words {
                width: parent.width
                text: happens.player?.trackArtist ?? ""
                color: Theme.soft
            }
        }

        Row {
            id: keys

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            RoundKey {
                name: qsTr("Back")
                sign: "media-skip-backward"
                enabled: happens.player?.canGoPrevious ?? false
                onUsed: happens.player.previous()
            }

            RoundKey {
                name: happens.player?.isPlaying ? qsTr("Pause") : qsTr("Play")
                sign: happens.player?.isPlaying ? "media-playback-pause" : "media-playback-start"
                strong: true
                enabled: happens.player?.canTogglePlaying ?? false
                onUsed: happens.player.togglePlaying()
            }

            RoundKey {
                name: qsTr("Next")
                sign: "media-skip-forward"
                enabled: happens.player?.canGoNext ?? false
                onUsed: happens.player.next()
            }
        }
    }

    Repeater {
        model: Activities.all

        Column {
            id: work

            required property var modelData

            width: happens.width
            spacing: 6
            Accessible.role: Accessible.ProgressBar
            Accessible.name: [modelData.title, modelData.detail, modelData.percent >= 0 ? modelData.percent + " %" : ""].filter(text => text).join(", ")

            Item {
                width: parent.width
                height: 20

                Words {
                    width: parent.width - amount.width - 10
                    text: work.modelData.title
                    font.bold: true
                }

                Words {
                    id: amount

                    anchors.right: parent.right
                    text: work.modelData.detail || (work.modelData.percent >= 0 ? work.modelData.percent + " %" : "")
                    color: Theme.soft
                }
            }

            Rectangle {
                visible: work.modelData.percent >= 0
                width: parent.width
                height: 8
                radius: 4
                color: Theme.dip

                Rectangle {
                    width: parent.width * work.modelData.percent / 100
                    height: parent.height
                    radius: 4
                    color: Theme.accent
                }
            }
        }
    }

    ListView {
        visible: count > 0
        width: parent.width
        height: Math.min(contentHeight, 220)
        spacing: 8
        clip: true
        model: ScriptModel {
            values: Notices.all
        }

        delegate: NoticeCard {
            required property var modelData

            width: ListView.view.width
            notice: modelData
        }
    }

    TextKey {
        visible: Notices.all.length > 1
        text: qsTr("Clear all messages")
        onUsed: Notices.clear()
    }

    Month {
        width: parent.width
        today: happens.today
    }
}
