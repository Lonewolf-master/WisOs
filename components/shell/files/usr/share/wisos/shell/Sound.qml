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

    // Loudspeakers and headphones, without the programs that play something.
    readonly property var places: Pipewire.nodes.values.filter(one => one.isSink && !one.isStream && one.name !== "auto_null")

    // The rest is for Settings, and only listened to while that is open.
    property bool watching: false
    readonly property var microphone: Pipewire.defaultAudioSource
    readonly property var microphones: Pipewire.nodes.values.filter(one => one.audio && !one.isSink && !one.isStream && !one.name.endsWith(".monitor"))
    // Programs that play something now.
    readonly property var players: Pipewire.nodes.values.filter(one => one.audio && one.isSink && one.isStream)

    function nameOf(node: var): string {
        return (node.isStream && node.properties["application.name"]) || node.description || node.nickname || node.name;
    }

    // For one device or one program.
    property var levels: ({})

    function setFor(node: var, level: real): void {
        if (!node)
            return;
        levels[node.id] = Math.max(0, Math.min(1, level));
        if (!each.running)
            each.start();
    }

    function muteFor(node: var): void {
        if (node)
            Quickshell.execDetached(["wpctl", "set-mute", String(node.id), "toggle"]);
    }

    function test(): void {
        Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/complete.oga"]);
    }

    function choose(place: var): void {
        Quickshell.execDetached(["wpctl", "set-default", String(place.id)]);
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

    Timer {
        id: each

        interval: 60
        onTriggered: {
            for (const id of Object.keys(sound.levels))
                Quickshell.execDetached(["wpctl", "set-volume", id, sound.levels[id].toFixed(2)]);
            sound.levels = {};
        }
    }

    PwObjectTracker {
        objects: sound.watching ? [sound.speaker, sound.microphone, ...sound.players].filter(one => one) : [sound.speaker]
    }
}
