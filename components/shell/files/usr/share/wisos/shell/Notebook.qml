// Notes and tasks, for every design: plain text files in Documents/Notes.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: book

    readonly property string tool: "/usr/lib/wisos/shell-notes"
    property var all: []
    property var tasks: []
    property string name: ""
    property string text: ""
    property string stamp: ""
    // What is in the file; anything else still has to be saved.
    property string kept: ""
    readonly property bool dirty: name !== "" && text !== kept
    property string trouble: ""
    property var next: null

    signal opened
    signal saved(bool good)

    function refresh(): void {
        listing.running = true;
        tasking.running = true;
    }

    function write(what: string): void {
        text = what;
        soon.restart();
    }

    // First what is open is saved; only then something else happens.
    function after(what: var): void {
        next = what;
        if (writing.running)
            return;
        if (dirty)
            save();
        else
            goOn();
    }

    function goOn(): void {
        const what = next;
        next = null;
        what?.();
    }

    function open(note: string): void {
        after(() => {
            reading.what = note;
            reading.command = [tool, "read", note];
            reading.running = true;
        });
    }

    function save(): void {
        soon.stop();
        if (!dirty || writing.running)
            return;
        writing.what = text;
        writing.command = [tool, "write", name, stamp];
        writing.stdinEnabled = true;
        writing.running = true;
    }

    function create(): void {
        after(() => order(["new", qsTr("New note")], all => open(all.name)));
    }

    function rename(to: string): void {
        const wanted = to.trim().replace(/\//g, "-").replace(/^\.+/, "");
        if (!wanted || wanted === name)
            return;
        after(() => order(["rename", name, wanted], all => {
                name = all.name;
                refresh();
            }, qsTr("There is a note with this name already.")));
    }

    function bin(): void {
        after(() => order(["bin", name], () => {
                name = "";
                text = "";
                kept = "";
                refresh();
                opened();
            }));
    }

    function tick(task: var): void {
        after(() => order(["tick", task.note, String(task.line), task.text], () => {
                refresh();
                if (task.note === name)
                    open(name);
            }, qsTr("This note was changed meanwhile.")));
    }

    property var then: null

    function order(words: var, done: var, sorry: string): void {
        if (doing.running)
            return;
        then = done;
        doing.sorry = sorry || qsTr("This did not work.");
        doing.command = [tool, ...words];
        doing.running = true;
    }

    Component.onCompleted: refresh()

    Timer {
        id: soon

        interval: 900
        onTriggered: book.save()
    }

    Process {
        id: listing

        command: [book.tool, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    book.all = JSON.parse(text);
                } catch (error) {
                    // What is shown stays.
                }
            }
        }
    }

    Process {
        id: tasking

        command: [book.tool, "tasks"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    book.tasks = JSON.parse(text);
                } catch (error) {
                    // What is shown stays.
                }
            }
        }
    }

    Process {
        id: reading

        property string what: ""

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text);
                    book.name = reading.what;
                    book.stamp = all.stamp;
                    book.kept = all.text;
                    book.text = all.text;
                    book.trouble = "";
                    book.opened();
                } catch (error) {
                    book.trouble = qsTr("This note cannot be read.");
                    book.refresh();
                }
            }
        }
    }

    Process {
        id: writing

        property string what: ""

        onStarted: {
            write(what);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            id: written
        }
        onExited: code => {
            if (code === 0) {
                const all = JSON.parse(written.text);
                if (all.name !== book.name)
                    book.trouble = qsTr("This note was also changed elsewhere. Yours is kept as “%1”.").arg(all.name);
                else
                    book.trouble = "";
                book.name = all.name;
                book.stamp = all.stamp;
                book.kept = what;
                book.refresh();
                book.saved(true);
                if (book.next)
                    book.after(book.next);
                else if (book.dirty)
                    soon.restart();
            } else {
                // The words stay in the window; nothing else is opened over them.
                book.next = null;
                book.trouble = qsTr("Not saved. Is the disk full? Your words are still here; leave this window open.");
                book.saved(false);
                again.restart();
            }
        }
    }

    Timer {
        id: again

        interval: 10000
        onTriggered: book.save()
    }

    Process {
        id: doing

        property string sorry: ""

        stdout: StdioCollector {
            id: done
        }
        onExited: code => {
            const act = book.then;
            book.then = null;
            if (code !== 0) {
                book.trouble = sorry;
                return;
            }
            book.trouble = "";
            act?.(JSON.parse(done.text));
        }
    }
}
