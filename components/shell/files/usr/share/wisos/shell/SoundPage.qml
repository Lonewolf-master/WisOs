import QtQuick
import Quickshell

// Settings, Sound: where it comes out, which microphone hears, and how loud each program is.
Column {
    id: page

    spacing: 4
    Component.onCompleted: Sound.watching = true
    Component.onDestruction: Sound.watching = false

    component Title: Words {
        width: page.width
        topPadding: 14
        font.pixelSize: 17
        font.bold: true
    }

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    // One of several devices; a click takes it.
    component Device: TextKey {
        required property var modelData

        text: Sound.nameOf(modelData)
        implicitHeight: 40
    }

    Title {
        text: qsTr("Sound comes out of")
    }

    Note {
        visible: !Sound.places.length
        text: qsTr("No loudspeaker or headphones found.")
    }

    Repeater {
        model: ScriptModel {
            values: Sound.places
        }

        Device {
            chosen: modelData === Sound.speaker
            onUsed: Sound.choose(modelData)
        }
    }

    LevelSlider {
        width: page.width
        text: Sound.text
        there: Sound.there
        level: Sound.muted ? 0 : Sound.volume
        onMoved: to => Sound.set(to)
    }

    Row {
        spacing: 4

        TextKey {
            enabled: Sound.there
            text: Sound.muted ? qsTr("Sound on") : qsTr("Mute")
            onUsed: Sound.toggleMute()
        }

        TextKey {
            enabled: Sound.there
            text: qsTr("Play a test sound")
            onUsed: Sound.test()
        }
    }

    Title {
        text: qsTr("Microphone")
    }

    Note {
        visible: !Sound.microphones.length
        text: qsTr("No microphone found.")
    }

    Repeater {
        model: ScriptModel {
            values: Sound.microphones
        }

        Device {
            chosen: modelData === Sound.microphone
            onUsed: Sound.choose(modelData)
        }
    }

    LevelSlider {
        readonly property var audio: Sound.microphone?.audio ?? null

        visible: Sound.microphones.length > 0
        width: page.width
        text: audio?.muted ? qsTr("Nobody hears you") : qsTr("It hears at %1 %").arg(Math.round((audio?.volume ?? 0) * 100))
        there: audio !== null
        level: audio?.muted ? 0 : audio?.volume ?? 0
        onMoved: to => Sound.setFor(Sound.microphone, to)
    }

    TextKey {
        visible: Sound.microphones.length > 0
        text: Sound.microphone?.audio?.muted ? qsTr("Microphone on") : qsTr("Microphone off")
        onUsed: Sound.muteFor(Sound.microphone)
    }

    Title {
        text: qsTr("Programs")
    }

    Note {
        text: Sound.players.length ? qsTr("Only for this program. The others stay as they are.") : qsTr("No program plays anything now. Each one appears here while it does.")
    }

    Repeater {
        model: ScriptModel {
            values: Sound.players
        }

        LevelSlider {
            required property var modelData

            width: page.width
            text: `${Sound.nameOf(modelData)}: ${Math.round((modelData.audio?.volume ?? 0) * 100)} %`
            there: modelData.audio !== null
            level: modelData.audio?.volume ?? 0
            onMoved: to => Sound.setFor(modelData, to)
        }
    }
}
