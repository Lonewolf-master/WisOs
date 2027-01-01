import QtQuick
import Quickshell

// The opened Island, the same for every design: search, what is at hand, music, timers,
// work in progress, messages, and the month. While somebody searches, only what is found.
Column {
    id: happens

    required property var player
    required property date today
    property bool up: false
    readonly property alias titles: finder.titles

    signal done
    // To another panel, such as the copied texts.
    signal leads(string what)

    function begin(): void {
        finder.begin();
        Light.refresh();
        Quick.refresh();
        Alarms.refresh();
        month.look();
    }

    function length(seconds: real): string {
        return Alarms.length(Math.floor(seconds)).replace(/^0(?=\d:\d\d$)/, "");
    }

    spacing: 16

    SpeechCard {
        width: parent.width
        onDone: happens.done()
    }

    Programs {
        id: finder

        brief: true
        up: happens.up
        width: parent.width
        height: implicitHeight
        onDone: happens.done()
    }

    Column {
        visible: !finder.searching
        width: parent.width
        spacing: 16

        // What is at hand with one click.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            RoundKey {
                name: Notices.quiet ? qsTr("Messages are quiet: let them come") : qsTr("Do not disturb")
                sign: "notifications-disabled"
                strong: Notices.quiet
                onUsed: Notices.quiet = !Notices.quiet
            }

            RoundKey {
                visible: Light.nightThere
                name: qsTr("Night light")
                sign: "redshift-status-on"
                strong: Light.night
                onUsed: Light.toggleNight()
            }

            RoundKey {
                visible: Quick.airplaneThere
                name: qsTr("Airplane mode")
                sign: "network-flightmode-on"
                strong: Quick.airplane
                onUsed: Quick.toggleAirplane()
            }

            RoundKey {
                name: qsTr("Copied texts")
                sign: "edit-paste"
                onUsed: happens.leads("clipboard")
            }

            RoundKey {
                name: qsTr("Take a picture of the screen")
                sign: "camera-photo"
                onUsed: {
                    happens.done();
                    Actions.start("org.kde.spectacle");
                }
            }

            RoundKey {
                name: qsTr("Timer of 5 minutes")
                sign: "chronometer"
                onUsed: Alarms.order("timer", "300", "")
            }

            RoundKey {
                name: qsTr("Lock the screen")
                sign: "system-lock-screen"
                onUsed: {
                    happens.done();
                    Actions.lock();
                }
            }
        }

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

        // How far the song is; a click goes there.
        Item {
            id: song

            readonly property real all: happens.player?.lengthSupported && happens.player.length > 0 ? happens.player.length : 0
            readonly property real at: happens.player?.positionSupported ? Math.min(all, happens.player.position) : 0

            visible: all > 0
            width: parent.width
            height: 30
            Accessible.role: Accessible.ProgressBar
            Accessible.name: qsTr("%1 of %2").arg(happens.length(at)).arg(happens.length(all))

            // A player does not tell each second; it is asked only while somebody looks.
            Timer {
                interval: 1000
                running: happens.up && song.visible && (happens.player?.isPlaying ?? false)
                repeat: true
                onTriggered: happens.player.positionChanged()
            }

            Rectangle {
                width: parent.width
                height: 6
                radius: 3
                color: Theme.dip

                Rectangle {
                    width: song.all ? parent.width * song.at / song.all : 0
                    height: parent.height
                    radius: 3
                    color: Theme.accent
                }
            }

            Words {
                y: 11
                text: happens.length(song.at)
                color: Theme.soft
                font.pixelSize: 12
            }

            Words {
                y: 11
                anchors.right: parent.right
                text: happens.length(song.all)
                color: Theme.soft
                font.pixelSize: 12
            }

            MouseArea {
                width: parent.width
                height: 16
                y: -5
                enabled: happens.player?.canSeek ?? false
                onClicked: mouse => happens.player.position = song.all * mouse.x / width
            }
        }

        Repeater {
            model: Alarms.timers

            Item {
                id: timer

                required property var modelData

                width: happens.width
                height: 36

                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 130
                    text: timer.modelData.name || qsTr("Timer")
                    font.bold: true
                }

                Words {
                    anchors.right: end.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Alarms.length(timer.modelData.end - Alarms.now / 1000)
                }

                TextKey {
                    id: end

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "×"
                    Accessible.name: qsTr("End this timer")
                    onUsed: Alarms.order("stop", timer.modelData.id)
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
            id: month

            width: parent.width
            today: happens.today
            onUsed: happens.done()
        }
    }
}
