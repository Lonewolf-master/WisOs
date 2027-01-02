// The texts that are open in Wis Text, and where they are saved. The same for every design.
// What is not saved yet is kept beside, so it is there again after a crash.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: scribe

    readonly property string tool: "/usr/lib/wisos/shell-text"
    property list<var> pages: []
    property var page: null
    property string trouble: ""
    property var waiting: []
    // Everything is written; the window may go.
    readonly property bool idle: !waiting.length && !doing.running

    component Page: QtObject {
        property string key: ""
        property string path: ""
        property string stamp: "0"
        property string coding: "utf-8"
        property string ends: "lf"
        property bool locked: false
        // What stands in it when it is opened.
        property string first: ""
        // Counts up with each change; what was saved has the other number.
        property int now: 0
        property int saved: 0
        property int guarded: 0
        // Somebody else changed the file.
        property bool clash: false
        readonly property bool dirty: now !== saved
        readonly property string name: path ? path.split("/").pop() : qsTr("New text")
    }

    Component {
        id: paper

        Page {}
    }

    function add(what: var): void {
        const one = paper.createObject(scribe, Object.assign({
            key: Date.now().toString(36) + Math.floor(Math.random() * 46656).toString(36)
        }, what));
        // An empty page that nobody wrote on makes room.
        const empty = pages.find(other => !other.path && !other.dirty && !other.first);
        pages = [...pages.filter(other => other !== empty), one];
        page = one;
        if (empty)
            empty.destroy(1000);
    }

    function open(address: string): void {
        const path = address.startsWith("file://") ? decodeURIComponent(address.slice(7)) : address;
        const there = pages.find(one => one.path === path);
        if (there) {
            page = there;
            return;
        }
        order(["read", path], "", (code, all) => {
            if (code !== 0) {
                trouble = code === 5 ? qsTr("“%1” is not a text.").arg(path.split("/").pop()) : code === 6 ? qsTr("“%1” is too large for this program.").arg(path.split("/").pop()) : qsTr("“%1” cannot be read.").arg(path.split("/").pop());
                return;
            }
            const same = pages.find(one => one.path === all.path);
            if (same)
                page = same;
            else
                add({
                    path: all.path,
                    stamp: all.stamp,
                    coding: all.coding,
                    ends: all.ends,
                    locked: all.locked,
                    first: all.text
                });
        });
    }

    function save(one: var, text: string, path: string, anyway: bool): void {
        const now = one.now;
        order(["write", path, anyway ? "any" : one.stamp, one.coding, one.ends], text, (code, all) => {
            if (code === 3) {
                one.clash = true;
                return;
            }
            if (code !== 0) {
                trouble = qsTr("Not saved. Is the disk full, or is this place not yours? Your words are still here.");
                return;
            }
            if (all.coding !== one.coding)
                trouble = qsTr("Saved in the newer way (UTF-8), because the old one does not have all of these letters.");
            one.path = all.path;
            one.stamp = all.stamp;
            one.coding = all.coding;
            one.locked = false;
            one.clash = false;
            one.saved = now;
            drop(one);
        });
    }

    // Beside the file, never over it.
    function guard(one: var, text: string): void {
        if (one.guarded === one.now || !one.dirty)
            return;
        one.guarded = one.now;
        order(["keep", one.key, one.path, one.stamp, one.coding, one.ends], text, code => {
            if (code !== 0)
                trouble = qsTr("The disk takes nothing more. Save this text somewhere else.");
        });
    }

    function drop(one: var): void {
        one.guarded = 0;
        order(["drop", one.key], "", () => {});
    }

    function close(one: var): void {
        if (one.dirty)
            drop(one);
        const at = pages.indexOf(one);
        pages = pages.filter(other => other !== one);
        if (page === one)
            page = pages[Math.min(at, pages.length - 1)] ?? null;
        if (!pages.length)
            add({});
        one.destroy(1000);
    }

    // What the other wrote, in place of mine.
    function takeTheirs(one: var): void {
        const path = one.path;
        drop(one);
        pages = pages.filter(other => other !== one);
        one.destroy(1000);
        open(path);
    }

    function choose(): void {
        asking.save = null;
        asking.command = ["kdialog", "--title", qsTr("Open a text"), "--getopenfilename", folder()];
        asking.running = true;
    }

    function saveAs(one: var, text: string): void {
        asking.save = one;
        asking.text = text;
        asking.command = ["kdialog", "--title", qsTr("Save the text"), "--getsavefilename", one.path || `${folder()}/${qsTr("New text")}.txt`];
        asking.running = true;
    }

    function folder(): string {
        return page?.path ? page.path.replace(/\/[^/]*$/, "") || "/" : Quickshell.env("HOME") + "/Documents";
    }

    // One after the other, so that an older text never lands on a newer one.
    function order(words: var, text: string, done: var): void {
        waiting = [...waiting, {
                words,
                text,
                done
            }];
        next();
    }

    function next(): void {
        if (doing.running || !waiting.length)
            return;
        doing.job = waiting[0];
        waiting = waiting.slice(1);
        doing.command = [tool, ...doing.job.words];
        doing.stdinEnabled = true;
        doing.running = true;
    }

    Component.onCompleted: {
        order(["kept"], "", (code, all) => {
            for (const one of code === 0 ? all : []) {
                add({
                    key: one.id,
                    path: one.path,
                    stamp: one.stamp,
                    coding: one.coding,
                    ends: one.ends,
                    first: one.text
                });
                page.now = 1;
                page.guarded = 1;
            }
            if (!pages.length)
                add({});
        });
        if (Quickshell.env("WISOS_FILE"))
            open(Quickshell.env("WISOS_FILE"));
    }

    Process {
        id: doing

        property var job: null

        onStarted: {
            write(job.text);
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            id: answer
        }
        onExited: code => {
            const what = job;
            job = null;
            let all = null;
            try {
                all = JSON.parse(answer.text);
            } catch (error) {
                // Then the number says what was wrong.
            }
            what.done(code === 0 && all === null ? 4 : code, all);
            scribe.next();
        }
    }

    Process {
        id: asking

        property var save: null
        property string text: ""

        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.replace(/\n$/, "");
                if (!path)
                    return;
                // The window for choosing has asked already when there is such a file.
                if (asking.save)
                    scribe.save(asking.save, asking.text, path, true);
                else
                    scribe.open(path);
            }
        }
    }
}
