//@ pragma UseQApplication
//@ pragma AppId wisos-player
// The Wis player: music and films, in the Island and under the play keys.
import QtMultimedia
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import org.wisos.engine

ShellRoot {
    FloatingWindow {
        id: window

        property string part: "music"
        // What plays fills the window; otherwise the list stands there.
        property bool stage: false
        property bool awake: true
        readonly property bool film: player.hasVideo
        readonly property var list: {
            const asked = search.text.toLowerCase().trim();
            const all = part === "music" ? Jukebox.music : part === "films" ? Jukebox.films : Jukebox.queue;
            return asked ? all.filter(one => `${one.name} ${one.folder}`.toLowerCase().includes(asked)) : all;
        }
        readonly property string songName: words(MediaMetaData.Title) || Jukebox.one?.name || ""
        readonly property string singer: words(MediaMetaData.ContributingArtist) || words(MediaMetaData.AlbumArtist) || words(MediaMetaData.Author)

        function words(what: int): string {
            return String(player.metaData.stringValue(what) ?? "");
        }

        function length(ms: real): string {
            return Alarms.length(Math.floor(ms / 1000)).replace(/^0(?=\d:\d\d$)/, "");
        }

        function toggle(): void {
            if (player.playing)
                player.pause();
            else if (Jukebox.one)
                player.play();
            else
                Jukebox.play(list, 0);
        }

        function jump(to: real): void {
            if (!player.seekable)
                return;
            player.position = Math.max(0, Math.min(player.duration, to));
            keys.position = player.position;
            keys.jumped();
        }

        function setVolume(to: real): void {
            sound.muted = false;
            sound.volume = Math.max(0, Math.min(1, to));
        }

        function keep(): void {
            if (player.source != "")
                Jukebox.leave(String(player.source), player.position, player.duration);
        }

        function stir(): void {
            awake = true;
            resting.restart();
        }

        title: songName ? qsTr("%1 · Player").arg(songName) : qsTr("Player")
        implicitWidth: 960
        implicitHeight: 660
        minimumSize: Qt.size(480, 400)
        color: stage && film ? "black" : Theme.water
        onVisibleChanged: if (!visible) {
            keep();
            Qt.quit();
        }
        Component.onCompleted: {
            if (Quickshell.env("WISOS_FILE"))
                Jukebox.open(Quickshell.env("WISOS_FILE"));
        }

        Connections {
            target: Jukebox

            function onStart(): void {
                window.keep();
                player.stop();
                player.source = Jukebox.one.url;
                player.back = Jukebox.marks[Jukebox.one.url] ?? 0;
                player.play();
                if (Jukebox.one.film)
                    window.stage = true;
            }
        }

        MediaPlayer {
            id: player

            // Where it was left; known only once the file is read.
            property real back: 0

            audioOutput: AudioOutput {
                id: sound
            }
            videoOutput: screen
            onMediaStatusChanged: {
                if (mediaStatus === MediaPlayer.EndOfMedia) {
                    if (!Jukebox.next(true))
                        window.stage = window.stage && !window.film;
                } else if (back > 0 && seekable && [MediaPlayer.LoadedMedia, MediaPlayer.BufferedMedia].includes(mediaStatus)) {
                    const to = back;
                    back = 0;
                    window.jump(to);
                }
            }
            onErrorOccurred: (error, text) => {
                console.warn("player:", text);
                Jukebox.trouble = qsTr("“%1” cannot be played. It may be damaged, or its kind is not known here.").arg(Jukebox.one?.name ?? "");
            }
        }

        PlayKeys {
            id: keys

            playing: player.playing
            loaded: Jukebox.one !== null
            title: window.songName
            artist: window.singer
            album: window.words(MediaMetaData.AlbumTitle)
            cover: Jukebox.one?.cover ?? ""
            length: player.duration
            position: player.position
            volume: sound.volume
            more: Jukebox.more
            onAskPlay: player.play()
            onAskPause: player.pause()
            onAskToggle: window.toggle()
            onAskStop: player.stop()
            onAskNext: Jukebox.next(false)
            onAskPrevious: player.position > 4000 ? window.jump(0) : Jukebox.previous()
            onAskPosition: to => window.jump(to)
            onAskVolume: to => window.setVolume(to)
            onAskOpen: file => Jukebox.open(String(file))
            onAskWindow: window.minimized = false
            onAskEnd: window.visible = false
        }

        // A film keeps the screen on; music does not.
        IdleInhibitor {
            window: window
            enabled: player.playing && window.film && window.stage
        }

        Timer {
            id: resting

            interval: 3000
            running: true
            onTriggered: window.awake = false
        }

        Item {
            id: body

            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                window.stir();
                event.accepted = true;
                if ([Qt.Key_Space, Qt.Key_K].includes(event.key))
                    window.toggle();
                else if (event.key === Qt.Key_Left)
                    window.jump(player.position - 10000);
                else if (event.key === Qt.Key_Right)
                    window.jump(player.position + 10000);
                else if (event.key === Qt.Key_Up)
                    window.setVolume(sound.volume + 0.05);
                else if (event.key === Qt.Key_Down)
                    window.setVolume(sound.volume - 0.05);
                else if (event.key === Qt.Key_M)
                    sound.muted = !sound.muted;
                else if (event.key === Qt.Key_N)
                    Jukebox.next(false);
                else if (event.key === Qt.Key_P)
                    Jukebox.previous();
                else if ([Qt.Key_F, Qt.Key_F11].includes(event.key))
                    window.fullscreen = !window.fullscreen;
                else if (event.key === Qt.Key_Escape)
                    window.fullscreen ? window.fullscreen = false : window.stage = false;
                else
                    event.accepted = false;
            }

            VideoOutput {
                id: screen

                visible: window.stage && window.film
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectFit
            }

            // Music, large.
            Column {
                visible: window.stage && !window.film && Jukebox.one !== null
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -50
                width: Math.min(parent.width - 60, 560)
                spacing: 14

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(280, body.height - 300)
                    height: width
                    radius: Theme.horizon ? 36 : 20
                    color: Theme.dip
                    clip: true

                    Sign {
                        anchors.centerIn: parent
                        scale: 3
                        source: "audio-x-generic"
                    }

                    Image {
                        anchors.fill: parent
                        source: Jukebox.one?.cover ?? ""
                        sourceSize: Qt.size(560, 560)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                Words {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: window.songName
                    font.pixelSize: 26
                    font.bold: true
                }

                Words {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: [window.singer, window.words(MediaMetaData.AlbumTitle)].filter(one => one).join(", ")
                    color: Theme.soft
                    font.pixelSize: 16
                }
            }

            MouseArea {
                id: over

                anchors.fill: parent
                enabled: window.stage
                hoverEnabled: true
                cursorShape: window.film && !window.awake && player.playing ? Qt.BlankCursor : Qt.ArrowCursor
                onPositionChanged: window.stir()
                onClicked: {
                    body.forceActiveFocus();
                    if (window.film)
                        window.toggle();
                }
                onDoubleClicked: window.fullscreen = !window.fullscreen
                onWheel: event => window.setVolume(sound.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05))
            }

            // The list.
            Item {
                visible: !window.stage
                anchors.fill: parent
                anchors.margins: 20
                anchors.bottomMargin: deck.height + 10

                Row {
                    id: parts

                    spacing: 4

                    Repeater {
                        model: [["music", qsTr("Music")], ["films", qsTr("Films")], ["queue", qsTr("Coming up")]]

                        TextKey {
                            required property var modelData

                            text: modelData[1]
                            chosen: window.part === modelData[0]
                            onUsed: window.part = modelData[0]
                        }
                    }
                }

                Field {
                    id: search

                    anchors.right: parent.right
                    width: Math.min(260, parent.width - parts.width - 20)
                    hint: qsTr("Find")
                    onUsed: Jukebox.play(window.list, 0)
                }

                ListView {
                    id: rows

                    anchors.top: parts.bottom
                    anchors.topMargin: 16
                    anchors.bottom: parent.bottom
                    width: parent.width
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: window.list

                    delegate: Rectangle {
                        id: row

                        required property var modelData
                        required property int index
                        readonly property bool now: modelData.url === Jukebox.one?.url

                        width: rows.width
                        height: 48
                        radius: 12
                        color: now || on.containsMouse ? Theme.dip : "transparent"
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.name
                        Accessible.onPressAction: Jukebox.play(window.list, index)

                        Sign {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            source: row.now && player.playing ? "media-playback-start" : row.modelData.film ? "video-x-generic" : "audio-x-generic"
                        }

                        Words {
                            x: 50
                            width: parent.width * 0.6 - 50
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.name
                            font.bold: row.now
                        }

                        Words {
                            x: parent.width * 0.6 + 10
                            width: parent.width * 0.4 - 24
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: row.modelData.folder
                            color: Theme.soft
                            font.pixelSize: 13
                        }

                        MouseArea {
                            id: on

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                body.forceActiveFocus();
                                Jukebox.play(window.list, row.index);
                            }
                        }
                    }
                }

                Words {
                    visible: rows.count === 0
                    anchors.centerIn: parent
                    width: Math.min(420, parent.width)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Theme.soft
                    text: !Jukebox.looked ? qsTr("Looking…") : search.text ? qsTr("Nothing here is called that.") : window.part === "music" ? qsTr("Put songs into your Music folder, and they stand here.") : window.part === "films" ? qsTr("Put films into your Videos folder, and they stand here.") : qsTr("Nothing plays yet.")
                }
            }

            // Below: everything to steer with. In a film it goes away by itself.
            Rectangle {
                id: deck

                readonly property bool up: !window.stage || !window.film || window.awake || !player.playing

                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.horizon ? 12 : 0
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.horizon ? Math.min(parent.width - 24, 900) : parent.width
                height: 104
                radius: Theme.horizon ? 26 : 0
                color: window.stage && window.film ? Qt.alpha(Theme.water, 0.9) : Theme.dip
                opacity: up ? 1 : 0
                enabled: up

                Behavior on opacity {
                    enabled: Theme.moves

                    NumberAnimation {
                        duration: 200
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: window.stir()
                    onClicked: body.forceActiveFocus()
                }

                Words {
                    id: at

                    x: 20
                    y: 14
                    text: window.length(player.position)
                    color: Theme.soft
                    font.pixelSize: 12
                }

                Words {
                    id: whole

                    anchors.right: parent.right
                    anchors.rightMargin: 20
                    y: 14
                    text: window.length(player.duration)
                    color: Theme.soft
                    font.pixelSize: 12
                }

                Rectangle {
                    id: way

                    anchors.left: at.right
                    anchors.right: whole.left
                    anchors.margins: 12
                    y: 18
                    height: 8
                    radius: 4
                    color: Theme.edge
                    Accessible.role: Accessible.Slider
                    Accessible.name: qsTr("%1 of %2").arg(at.text).arg(whole.text)
                    Accessible.onIncreaseAction: window.jump(player.position + 10000)
                    Accessible.onDecreaseAction: window.jump(player.position - 10000)

                    Rectangle {
                        width: player.duration > 0 ? parent.width * player.position / player.duration : 0
                        height: parent.height
                        radius: 4
                        color: Theme.accent
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8
                        enabled: player.seekable
                        onPressed: mouse => window.jump((mouse.x - 8) / way.width * player.duration)
                        onPositionChanged: mouse => window.jump((mouse.x - 8) / way.width * player.duration)
                    }
                }

                Words {
                    x: 20
                    width: middle.x - 30
                    anchors.verticalCenter: middle.verticalCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    text: Jukebox.trouble || [window.songName, window.singer].filter(one => one).join("\n")
                    color: Jukebox.trouble ? Theme.sun : Theme.text
                    font.pixelSize: 13
                }

                Row {
                    id: middle

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    spacing: 4

                    RoundKey {
                        name: qsTr("Mixed order")
                        sign: "media-playlist-shuffle"
                        strong: Jukebox.mixed
                        onUsed: Jukebox.mix()
                    }

                    RoundKey {
                        name: qsTr("Back")
                        sign: "media-skip-backward"
                        enabled: Jukebox.one !== null
                        onUsed: player.position > 4000 ? window.jump(0) : Jukebox.previous()
                    }

                    RoundKey {
                        name: player.playing ? qsTr("Pause") : qsTr("Play")
                        sign: player.playing ? "media-playback-pause" : "media-playback-start"
                        strong: true
                        enabled: Jukebox.one !== null || window.list.length > 0
                        onUsed: window.toggle()
                    }

                    RoundKey {
                        name: qsTr("Next")
                        sign: "media-skip-forward"
                        enabled: Jukebox.more
                        onUsed: Jukebox.next(false)
                    }

                    RoundKey {
                        name: Jukebox.again === "one" ? qsTr("This one again and again") : Jukebox.again === "all" ? qsTr("All again and again") : qsTr("Once")
                        sign: Jukebox.again === "one" ? "media-playlist-repeat-song" : "media-playlist-repeat"
                        strong: Jukebox.again !== "none"
                        onUsed: Jukebox.again = ({
                                none: "all",
                                all: "one",
                                one: "none"
                            })[Jukebox.again]
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: middle.verticalCenter
                    spacing: 2

                    TextKey {
                        visible: player.subtitleTracks.length > 0
                        text: player.activeSubtitleTrack < 0 ? qsTr("No text") : qsTr("Text %1").arg(player.activeSubtitleTrack + 1)
                        chosen: player.activeSubtitleTrack >= 0
                        onUsed: player.activeSubtitleTrack = player.activeSubtitleTrack + 1 < player.subtitleTracks.length ? player.activeSubtitleTrack + 1 : -1
                    }

                    TextKey {
                        visible: player.audioTracks.length > 1
                        text: qsTr("Voice %1").arg(player.activeAudioTrack + 1)
                        onUsed: player.activeAudioTrack = (player.activeAudioTrack + 1) % player.audioTracks.length
                    }

                    TextKey {
                        visible: deck.width > 700
                        text: `${player.playbackRate} ×`
                        Accessible.name: qsTr("How fast")
                        chosen: player.playbackRate !== 1
                        onUsed: {
                            const steps = [1, 1.25, 1.5, 2, 0.75];
                            player.playbackRate = steps[(steps.indexOf(player.playbackRate) + 1) % steps.length];
                        }
                    }

                    RoundKey {
                        name: sound.muted ? qsTr("Sound on") : qsTr("Sound off")
                        sign: sound.muted ? "audio-volume-muted" : "audio-volume-high"
                        onUsed: sound.muted = !sound.muted
                    }

                    RoundKey {
                        name: window.stage ? qsTr("Show the list") : qsTr("Show what plays")
                        sign: window.stage ? "view-list-details" : "go-up"
                        enabled: window.stage || Jukebox.one !== null
                        onUsed: window.stage = !window.stage
                    }

                    RoundKey {
                        name: qsTr("Whole screen")
                        sign: "view-fullscreen"
                        onUsed: window.fullscreen = !window.fullscreen
                    }
                }
            }
        }

        IpcHandler {
            target: "program"

            function play(index: int): void {
                Jukebox.play(window.list, index);
            }

            function display(part: string): void {
                window.stage = part === "stage";
                if (!window.stage)
                    window.part = part;
            }

            function state(): string {
                return `${Jukebox.music.length} ${Jukebox.films.length} ${player.playing ? "plays" : "rests"} ${window.film ? "film" : "sound"} ${Math.floor(player.position / 1000)} ${keys.heard ? "heard" : "alone"} ${window.songName}`;
            }
        }
    }
}
