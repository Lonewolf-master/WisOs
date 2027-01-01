// What widgets show about this PC. Nothing is read while no widget needs it.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.UPower

Singleton {
    id: values

    // How many widgets on the screen want the processor, memory and disk.
    property int wanted: 0
    readonly property var player: Mpris.players.values.find(one => one.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property var all: ({
            battery: UPower.displayDevice?.isLaptopBattery ? Math.round(UPower.displayDevice.percentage * 100) : -1,
            charging: !UPower.onBattery,
            cpu: cpu,
            used: used,
            memory: memory,
            free: free,
            disk: disk,
            news: News.shown,
            title: player?.trackTitle ?? "",
            artist: player?.trackArtist ?? "",
            playing: player?.isPlaying ?? false,
            player: player?.identity ?? "",
            at: at,
            length: player?.lengthSupported ? player.length : 0
        })
    // How many show how far the song is. Players do not tell that by themselves.
    property int timing: 0
    property real at: 0
    property var cpu: []

    onPlayerChanged: time()

    function time(): void {
        at = player?.positionSupported ? Math.max(0, player.position) : 0;
    }

    // What a place on a widget does; "part" is how far along it was clicked.
    function press(what: string, part: real): void {
        if (!player)
            return;
        if (what === "play" && player.canTogglePlaying)
            player.togglePlaying();
        else if (what === "previous" && player.canGoPrevious)
            player.previous();
        else if (what === "next" && player.canGoNext)
            player.next();
        else if (what === "seek" && player.canSeek && player.lengthSupported)
            player.position = player.length * part;
        soon.restart();
    }

    Timer {
        id: soon

        interval: 400
        onTriggered: values.time()
    }

    Connections {
        target: values.player

        function onTrackTitleChanged(): void {
            values.time();
        }
    }

    // Every five seconds: a picture each second would cost power for very little.
    Timer {
        interval: 5000
        running: values.timing > 0 && (values.player?.isPlaying ?? false)
        repeat: true
        triggeredOnStart: true
        onTriggered: values.time()
    }
    property real used: 0
    property real memory: 0
    property real free: 0
    property real disk: 0
    property var before: null

    function read(): void {
        stat.reload();
        info.reload();
        const ticks = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        if (ticks.length > 4) {
            const all = ticks.slice(0, 8).reduce((a, b) => a + b, 0);
            const idle = ticks[3] + ticks[4];
            if (before && all > before.all)
                cpu = [...cpu, Math.round(100 * (1 - (idle - before.idle) / (all - before.all)))].slice(-30);
            before = {
                all,
                idle
            };
        }
        const size = name => Number(info.text().match(new RegExp(name + ":\\s+(\\d+)"))?.[1] ?? 0) / 1048576;
        memory = size("MemTotal");
        used = memory - size("MemAvailable");
    }

    FileView {
        id: stat

        path: "/proc/stat"
        blockLoading: true
        preload: false
    }

    FileView {
        id: info

        path: "/proc/meminfo"
        blockLoading: true
        preload: false
    }

    Timer {
        interval: 4000
        running: values.wanted > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: values.read()
    }

    Timer {
        interval: 300000
        running: values.wanted > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: room.running = true
    }

    Process {
        id: room

        command: ["df", "--output=size,avail", "-B1", Quickshell.env("HOME")]
        stdout: StdioCollector {
            onStreamFinished: {
                const sizes = text.trim().split("\n").pop().trim().split(/\s+/).map(Number);
                values.disk = sizes[0] / 1e9;
                values.free = sizes[1] / 1e9;
            }
        }
    }
}
