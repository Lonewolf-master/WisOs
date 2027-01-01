// What a WisOs program asks, and the way back for the answer. The same for every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "ask.js" as Ask

Singleton {
    id: question

    readonly property var asked: Ask.read(Quickshell.env("WISOS_ASK") || "")
    readonly property string paper: file.text()

    // Which endings belong to which kind of file, for questions about files.
    readonly property var endings: asked.filter.some(one => one.includes("/")) ? Ask.endings(kinds.text()) : {}

    // Through a pipe: a password in the words of a command could be read by others.
    function answer(code: int, text: string): void {
        back.running = true;
        back.write(`${code}\n${text}`);
        back.stdinEnabled = false;
    }

    Process {
        id: back

        stdinEnabled: true
        command: ["sh", "-c", 'umask 077; cat >"$1.new" && mv "$1.new" "$1"', "sh", Quickshell.env("WISOS_ANSWER") || "/dev/null"]
        onExited: Qt.quit()
    }

    FileView {
        id: kinds

        path: question.asked.filter.length ? "/usr/share/mime/globs2" : ""
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: file

        path: question.asked.kind === "textbox" ? question.asked.text : ""
        blockLoading: true
        printErrors: false
    }
}
