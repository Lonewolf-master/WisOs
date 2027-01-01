// Speaking instead of typing, for every design. Hold Ctrl for five seconds, speak, and let
// go. It is understood on this PC; nothing is typed or sent, the words are only offered.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import org.wisos.engine

Singleton {
    id: speech

    readonly property string tool: "/usr/lib/wisos/shell-speech"
    // "", soon, listen, think, offer, setup, fetch or trouble.
    property string phase: ""
    readonly property bool busy: ["soon", "listen", "think"].includes(phase)
    readonly property bool there: key.there && engine
    property bool engine: false
    property bool file: false
    property int countdown: 0
    property int waited: 0
    property int seconds: 0
    property var levels: []
    property string text: ""
    property string trouble: ""
    // Only for our tests.
    property bool pretended: false
    // Asked once after each start, not every time somebody holds Ctrl.
    property bool asked: false
    readonly property bool held: pretended || (Desk.speech && engine && key.control && !key.others)

    signal offered

    onHeldChanged: {
        if (held) {
            waited = 0;
            if (["", "offer", "trouble"].includes(phase))
                wait.restart();
            return;
        }
        wait.stop();
        if (phase === "soon")
            phase = text ? "offer" : "";
        else if (phase === "listen")
            hearing.write("stop\n");
    }

    function begin(): void {
        if (!file) {
            if (!asked) {
                asked = true;
                phase = "setup";
                offered();
            }
            return;
        }
        text = "";
        trouble = "";
        levels = [];
        seconds = 0;
        phase = "listen";
        hearing.running = true;
    }

    function hear(line: string): void {
        const [word, ...rest] = line.split(" ");
        const more = rest.join(" ");
        if (word === "level" && phase === "listen") {
            levels = [...levels, Number(more)].slice(-22);
        } else if (word === "thinking") {
            phase = "think";
        } else if (word === "nothing") {
            phase = "";
            Activities.tell(qsTr("No words were heard"));
        } else if (word === "text") {
            try {
                text = JSON.parse(more);
            } catch (error) {
                text = more;
            }
            phase = "offer";
            offered();
        } else if (word === "trouble") {
            wrong(more);
        }
    }

    function wrong(what: string): void {
        trouble = {
            microphone: qsTr("No microphone was heard. Look in Settings, under Sound."),
            network: qsTr("The speech file did not arrive. Is there a network? It goes on where it stopped."),
            disk: qsTr("There is no room on the disk."),
            file: qsTr("The speech file is not right. Get it again."),
            locked: qsTr("The screen was locked.")
        }[what] ?? qsTr("This did not work.");
        if (what === "file")
            file = false;
        // Words that are there already are not lost.
        phase = text ? "offer" : ["network", "disk", "file"].includes(what) ? "setup" : "trouble";
        offered();
    }

    function fetch(): void {
        trouble = "";
        phase = "fetch";
        fetching.running = true;
    }

    function keep(kind: string): void {
        if (keeping.running)
            return;
        keeping.kind = kind;
        keeping.command = kind === "copy" ? ["wl-copy", "--type", "text/plain;charset=utf-8"] : [tool, "keep", kind];
        keeping.stdinEnabled = true;
        keeping.running = true;
    }

    function forget(): void {
        text = "";
        trouble = "";
        phase = "";
    }

    HeldKey {
        id: key
    }

    Timer {
        id: wait

        interval: 1000
        repeat: true
        onTriggered: {
            speech.waited += 1;
            speech.countdown = 5 - speech.waited;
            if (speech.countdown <= 0) {
                stop();
                speech.begin();
            } else if (speech.countdown <= 3 && speech.file) {
                // Two quiet seconds first: Ctrl is held for many other things.
                speech.phase = "soon";
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: speech.phase === "listen"
        onTriggered: speech.seconds += 1
    }

    // Its last words may arrive after its end.
    Timer {
        id: late

        interval: 600
        onTriggered: if (speech.phase === "listen" || speech.phase === "think")
            speech.wrong("engine")
    }

    Process {
        command: [speech.tool, "state"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const now = JSON.parse(text);
                    speech.engine = now.engine;
                    speech.file = now.file;
                } catch (error) {
                    speech.engine = false;
                }
            }
        }
    }

    Process {
        id: hearing

        command: [speech.tool, "listen"]
        stdinEnabled: true
        // Ctrl may have been let go while it started.
        onStarted: if (!speech.held)
            write("stop\n")
        onExited: late.restart()
        stdout: SplitParser {
            onRead: line => speech.hear(line)
        }
    }

    Process {
        id: fetching

        command: [speech.tool, "fetch"]
        onExited: {
            Activities.end("speech");
            if (speech.phase === "fetch")
                speech.wrong("network");
        }
        stdout: SplitParser {
            onRead: line => {
                const [word, more] = line.split(" ");
                if (word === "percent") {
                    Activities.show("speech", qsTr("Getting the speech file"), "", Number(more));
                } else if (word === "ready") {
                    speech.file = true;
                    speech.phase = "";
                    Activities.tell(qsTr("Ready: hold Ctrl and speak"));
                } else if (word === "trouble") {
                    speech.wrong(more);
                }
            }
        }
    }

    Process {
        id: keeping

        property string kind: ""

        onStarted: {
            write(speech.text);
            stdinEnabled = false;
        }
        onExited: code => {
            if (kind !== "copy")
                return;
            if (code === 0) {
                speech.forget();
                Activities.tell(qsTr("Copied"));
            } else {
                speech.wrong("copy");
            }
        }
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("kept ")) {
                    const path = JSON.parse(line.slice(5));
                    const note = path.split("/").pop().replace(/\.md$/, "");
                    Quickshell.execDetached(keeping.kind === "notes" ? ["wisos-program", "notes", note] : ["wisos-program", "text", path]);
                    speech.forget();
                } else if (line.startsWith("trouble ")) {
                    speech.wrong(line.slice(8));
                }
            }
        }
    }

    IpcHandler {
        target: "speech"

        function pretend(held: bool): void {
            speech.pretended = held;
        }

        function state(): string {
            return `${speech.phase || "-"} ${speech.there} ${speech.file} ${speech.levels.length} ${speech.text}`;
        }

        function keep(kind: string): void {
            speech.keep(kind);
        }
    }
}
