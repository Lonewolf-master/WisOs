// Headlines for the news widgets. No site is asked while no such widget is on the desktop.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: news

    readonly property string tool: "/usr/lib/wisos/shell-news"
    // For each category: how many widgets show it, its headlines, and how far somebody turned.
    property var wanted: ({})
    property var all: ({})
    property var turned: ({})
    property var waiting: []
    property string trouble: ""
    readonly property var shown: ({
            all,
            turned
        })
    readonly property var own: {
        try {
            return JSON.parse(saved.text()).filter(one => typeof one === "string");
        } catch (error) {
            return [];
        }
    }

    function changed(all: var, name: string, value: var): var {
        const copy = Object.assign({}, all);
        copy[name] = value;
        return copy;
    }

    function want(category: string, by: int): void {
        wanted = changed(wanted, category, Math.max(0, (wanted[category] ?? 0) + by));
        if (by > 0)
            ask(category);
    }

    function ask(category: string): void {
        if (!waiting.includes(category))
            waiting = [...waiting, category];
        next();
    }

    function next(): void {
        if (asking.running || !waiting.length)
            return;
        asking.category = waiting[0];
        waiting = waiting.slice(1);
        asking.running = true;
    }

    function turn(category: string, by: int): void {
        const many = all[category]?.length ?? 0;
        const at = (turned[category] ?? 0) + by;
        turned = changed(turned, category, at < many ? at : 0);
    }

    // Counted from the one that is on top now.
    function open(category: string, place: int): void {
        const link = all[category]?.[(turned[category] ?? 0) + place]?.link ?? "";
        if (/^https?:\/\//.test(link))
            Qt.openUrlExternally(link);
    }

    function setOwn(addresses: var): void {
        if (keeping.running)
            return;
        keeping.command = [tool, "own", ...addresses];
        keeping.running = true;
    }

    Timer {
        interval: 3600000
        running: Object.values(news.wanted).some(many => many > 0)
        repeat: true
        onTriggered: Object.keys(news.wanted).filter(one => news.wanted[one] > 0).forEach(one => news.ask(one))
    }

    Process {
        id: asking

        property string category: ""

        command: [news.tool, "get", category]
        onExited: Qt.callLater(news.next)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    news.all = news.changed(news.all, asking.category, JSON.parse(text));
                    news.turned = news.changed(news.turned, asking.category, 0);
                } catch (error) {
                    // What is shown stays.
                }
            }
        }
    }

    Process {
        id: keeping

        onExited: code => {
            news.trouble = code === 0 ? "" : qsTr("An address begins with https:// and leads to a feed.");
            saved.reload();
            if (code === 0 && news.wanted["My feeds"] > 0)
                news.ask("My feeds");
        }
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-news.json`
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
}
