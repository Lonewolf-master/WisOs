// The loudspeaker in use, for every part of the shell.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: sound

    readonly property var speaker: Pipewire.defaultAudioSink
    readonly property var audio: speaker?.audio ?? null
    // Without a sound card, PipeWire offers a pretend one with this name.
    readonly property bool there: audio !== null && speaker.name !== "auto_null"
    readonly property bool muted: audio?.muted ?? false
    readonly property real volume: audio?.volume ?? 0
    readonly property string text: !there ? qsTr("No sound") : muted ? qsTr("Muted") : qsTr("Sound %1 %").arg(Math.round(volume * 100))

    function set(level: real): void {
        if (there)
            audio.volume = Math.max(0, Math.min(1, level));
    }

    PwObjectTracker {
        objects: [sound.speaker]
    }
}
