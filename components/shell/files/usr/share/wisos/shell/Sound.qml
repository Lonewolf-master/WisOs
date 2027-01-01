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

    // Asked of the sound system's own command. Setting it through Quickshell showed
    // the new level here, while the sound system never got it.
    property real wanted: 0

    function set(level: real): void {
        if (!there)
            return;
        wanted = Math.max(0, Math.min(1, level));
        if (!soon.running)
            soon.start();
    }

    function toggleMute(): void {
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
    }

    // While the slider moves, not more than one command in this time.
    Timer {
        id: soon

        interval: 60
        onTriggered: Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", sound.wanted.toFixed(2)])
    }

    PwObjectTracker {
        objects: [sound.speaker]
    }
}
