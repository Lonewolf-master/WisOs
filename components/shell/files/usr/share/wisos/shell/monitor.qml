//@ pragma UseQApplication
//@ pragma AppId wisos-monitor
// Wis Monitor: what runs, what it uses, and ending what hangs.
import QtQuick
import Quickshell
import Quickshell.Io
import org.kde.kirigami as Kirigami

ShellRoot {
    FloatingWindow {
        id: window

        property string by: "cpu"
        property bool system: false
        property string chosen: ""
        // Ending is asked twice, because what is not saved is lost.
        property bool sure: false
        readonly property var now: Running.now
        readonly property var rows: {
            const words = search.text.toLowerCase();
            const all = (now?.rows ?? []).filter(one => one.mine !== system).map(one => Object.assign({
                    entry: one.mine ? Running.entry(one.name) : null
                }, one));
            return all.filter(one => !words || (one.entry?.name ?? "").toLowerCase().includes(words) || one.name.toLowerCase().includes(words)).sort((a, b) => by === "name" ? (a.entry?.name ?? a.name).localeCompare(b.entry?.name ?? b.name) : b[by] - a[by]);
        }
        readonly property var picked: rows.find(one => one.name === chosen) ?? null

        title: qsTr("Monitor")
        implicitWidth: 820
        implicitHeight: 640
        minimumSize: Qt.size(520, 420)
        color: Theme.water
        onChosenChanged: sure = false
        onVisibleChanged: if (!visible)
            Qt.quit()
        Component.onCompleted: Running.wanted = true

        Row {
            id: curves

            x: 16
            y: 16
            width: parent.width - 32
            spacing: 10

            Curve {
                width: (curves.width - 30) / 4
                name: qsTr("Processor")
                value: window.now ? `${Math.round(window.now.cpu)} %` : "…"
                points: Running.past.map(one => one.cpu)
                most: 100
            }

            Curve {
                width: (curves.width - 30) / 4
                name: qsTr("Memory")
                value: window.now ? qsTr("%1 of %2").arg(Places.size(window.now.memory)).arg(Places.size(window.now.room)) : "…"
                points: Running.past.map(one => one.memory)
                most: window.now?.room ?? 1
            }

            Curve {
                width: (curves.width - 30) / 4
                name: qsTr("Disk")
                value: window.now ? qsTr("%1 a second").arg(Places.size(window.now.disk)) : "…"
                points: Running.past.map(one => one.disk)
            }

            Curve {
                width: (curves.width - 30) / 4
                name: qsTr("Internet")
                value: window.now ? qsTr("%1 a second").arg(Places.size(window.now.down + window.now.up)) : "…"
                points: Running.past.map(one => one.down + one.up)
            }
        }

        Row {
            id: tools

            anchors.top: curves.bottom
            anchors.topMargin: 12
            x: 16
            spacing: 6

            TextKey {
                text: qsTr("My programs")
                chosen: !window.system
                onUsed: window.system = false
            }

            TextKey {
                text: qsTr("The system")
                chosen: window.system
                onUsed: window.system = true
            }

            Field {
                id: search

                width: Math.max(120, window.width - 330)
                height: 36
                hint: qsTr("Find a program")
            }
        }

        Row {
            id: heads

            anchors.top: tools.bottom
            anchors.topMargin: 8
            x: 16
            width: parent.width - 32

            Repeater {
                model: [["name", qsTr("Name"), 0.56], ["cpu", qsTr("Processor"), 0.22], ["memory", qsTr("Memory"), 0.22]]

                TextKey {
                    required property var modelData

                    width: heads.width * modelData[2]
                    height: 30
                    text: modelData[1] + (window.by === modelData[0] ? " ↓" : "")
                    onUsed: window.by = modelData[0]
                }
            }
        }

        ListView {
            id: list

            anchors.top: heads.bottom
            anchors.bottom: foot.top
            x: 16
            width: parent.width - 32
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Only the numbers change most of the time, so the place in the list is kept.
            model: window.rows.length

            delegate: Rectangle {
                id: row

                required property int index
                readonly property var one: window.rows[index] ?? null

                width: list.width
                height: 40
                radius: 10
                color: one && one.name === window.chosen ? Qt.alpha(Theme.accent, 0.28) : at.containsMouse ? Theme.dip : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: title.text
                Accessible.onPressAction: window.chosen = one.name

                Kirigami.Icon {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    source: row.one?.entry?.icon || "application-x-executable"
                }

                Words {
                    id: title

                    x: 44
                    width: parent.width * 0.56 - 50
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.one?.entry?.name ?? row.one?.name ?? ""
                }

                Words {
                    x: parent.width * 0.56
                    width: parent.width * 0.2
                    horizontalAlignment: Text.AlignHCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: `${(row.one?.cpu ?? 0).toFixed(1)} %`
                    color: (row.one?.cpu ?? 0) > 50 ? Theme.sun : Theme.text
                }

                Words {
                    x: parent.width * 0.78
                    width: parent.width * 0.22
                    horizontalAlignment: Text.AlignHCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: Places.size(row.one?.memory ?? 0)
                }

                MouseArea {
                    id: at

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: window.chosen = row.one.name
                }
            }
        }

        Item {
            id: foot

            anchors.bottom: parent.bottom
            x: 16
            width: parent.width - 32
            height: 56

            Words {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - keys.width - 10
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: !window.picked ? qsTr("Choose a program to end it.") : window.picked.locked ? qsTr("WisOs needs this to run, so it cannot be ended here.") : window.sure ? qsTr("What is not saved in it will be lost.") : ""
                color: Theme.soft
            }

            Row {
                id: keys

                visible: window.picked !== null && !window.picked.locked
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                TextKey {
                    visible: window.sure
                    text: qsTr("Keep it")
                    onUsed: window.sure = false
                }

                TextKey {
                    text: qsTr("End")
                    onUsed: Running.end(window.picked.pids, false)
                }

                TextKey {
                    text: window.sure ? qsTr("End at once") : qsTr("It hangs…")
                    chosen: window.sure
                    onUsed: {
                        if (window.sure)
                            Running.end(window.picked.pids, true);
                        window.sure = !window.sure;
                    }
                }
            }
        }

        IpcHandler {
            target: "program"

            function choose(name: string): void {
                window.chosen = name;
            }

            function end(): void {
                if (window.picked && !window.picked.locked)
                    Running.end(window.picked.pids, false);
            }

            function state(): string {
                return `${window.rows.length} ${window.picked ? window.picked.locked ? "locked" : "free" : "-"}`;
            }
        }
    }
}
