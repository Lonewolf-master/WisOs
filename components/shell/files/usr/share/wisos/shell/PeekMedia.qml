import QtQuick
import QtMultimedia

// A film or a song in the quick look. It plays at once, and ends with the look.
Item {
    id: media

    property string url: ""
    property bool film: false
    // Without a graphics card the files window is drawn in the plain way, which knows no films.
    readonly property bool drawn: film && GraphicsInfo.api !== GraphicsInfo.Software
    property string trouble: ""

    function toggle(): void {
        player.playing ? player.pause() : player.play();
    }

    function clock(time: real): string {
        const all = Math.floor(time / 1000);
        return `${Math.floor(all / 60)}:${String(all % 60).padStart(2, "0")}`;
    }

    MediaPlayer {
        id: player

        source: media.url
        videoOutput: media.drawn ? screen : null
        audioOutput: AudioOutput {}
        onErrorOccurred: media.trouble = qsTr("This cannot be played here.")
        Component.onCompleted: play()
        Component.onDestruction: stop()
    }

    VideoOutput {
        id: screen

        visible: media.drawn
        anchors.fill: parent
        anchors.bottomMargin: 52
        fillMode: VideoOutput.PreserveAspectFit
    }

    Words {
        visible: text
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: keys.top
        anchors.bottomMargin: 10
        text: media.trouble || (media.film && !media.drawn ? qsTr("Only the sound plays here. Open it to see the film.") : "")
        color: Theme.soft
    }

    MouseArea {
        anchors.fill: parent
        anchors.bottomMargin: 52
        onClicked: media.toggle()
    }

    Row {
        id: keys

        visible: !media.trouble
        anchors.bottom: parent.bottom
        width: parent.width
        spacing: 12

        RoundKey {
            name: player.playing ? qsTr("Pause") : qsTr("Play")
            sign: player.playing ? "media-playback-pause" : "media-playback-start"
            strong: true
            onUsed: media.toggle()
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 42 - times.width - 24
            height: 6
            radius: 3
            color: Theme.dip

            Rectangle {
                width: parent.width * (player.duration > 0 ? Math.min(1, player.position / player.duration) : 0)
                height: 6
                radius: 3
                color: Theme.accent
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -10
                enabled: player.seekable
                onClicked: mouse => player.position = player.duration * Math.max(0, Math.min(1, (mouse.x - 10) / (width - 20)))
            }
        }

        Words {
            id: times

            anchors.verticalCenter: parent.verticalCenter
            width: 96
            horizontalAlignment: Text.AlignRight
            text: `${media.clock(player.position)} / ${media.clock(player.duration)}`
            color: Theme.soft
            font.pixelSize: 13
        }
    }
}
