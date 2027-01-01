//@ pragma UseQApplication
//@ pragma AppId wisos-clock
// Wis Clock: alarms, timers, a stopwatch and the time elsewhere.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        property string part: "alarms"
        property var days: []
        property date now: new Date()
        // The stopwatch: what ran before, and since when it runs now.
        property real before: 0
        property real since: 0
        property var laps: []
        readonly property real ran: before + (since ? now.getTime() - since : 0)
        readonly property var dayNames: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

        function two(number: int): string {
            return String(number).padStart(2, "0");
        }

        function length(seconds: real): string {
            const all = Math.max(0, Math.ceil(seconds));
            return (all >= 3600 ? `${Math.floor(all / 3600)}:` : "") + `${two(Math.floor(all / 60) % 60)}:${two(all % 60)}`;
        }

        function add(): void {
            const at = /^(\d{1,2})[:. ]?(\d{2})?$/.exec(time.text.trim());
            if (!at || Number(at[1]) > 23 || Number(at[2] ?? 0) > 59) {
                Alarms.trouble = qsTr("Write the time like 7:30 or 18:05.");
                return;
            }
            Alarms.order("add", `${two(Number(at[1]))}:${two(Number(at[2] ?? 0))}`, days.length ? dayNames.filter(one => days.includes(one)).join(",") : "once", name.text);
            time.text = "";
            name.text = "";
            days = [];
        }

        title: qsTr("Clock")
        implicitWidth: 640
        implicitHeight: 600
        minimumSize: Qt.size(430, 420)
        color: Theme.water
        onVisibleChanged: if (!visible)
            Qt.quit()

        // Quick only for the stopwatch; otherwise once a second is enough.
        Timer {
            interval: window.part === "watch" && window.since ? 50 : 1000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                window.now = new Date();
                if (Alarms.timers.some(one => one.end * 1000 < window.now.getTime()))
                    Alarms.refresh();
            }
        }

        Words {
            id: big

            y: 22
            anchors.horizontalCenter: parent.horizontalCenter
            text: window.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
            font.pixelSize: 64
        }

        Words {
            id: date

            anchors.top: big.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            text: window.now.toLocaleDateString(Qt.locale(), Locale.LongFormat)
            color: Theme.soft
        }

        Row {
            id: parts

            anchors.top: date.bottom
            anchors.topMargin: 16
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

            Repeater {
                model: [["alarms", qsTr("Alarms")], ["timer", qsTr("Timer")], ["watch", qsTr("Stopwatch")], ["world", qsTr("Elsewhere")]]

                TextKey {
                    required property var modelData

                    text: modelData[1]
                    chosen: window.part === modelData[0]
                    onUsed: window.part = modelData[0]
                }
            }
        }

        Item {
            id: body

            anchors.top: parts.bottom
            anchors.topMargin: 16
            anchors.bottom: foot.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 40, 560)
            clip: true

            // Alarms
            Column {
                visible: window.part === "alarms"
                anchors.fill: parent
                spacing: 8

                Row {
                    spacing: 8

                    Field {
                        id: time

                        width: 110
                        hint: "7:30"
                        onUsed: window.add()
                    }

                    Field {
                        id: name

                        width: body.width - 110 - 16 - put.width
                        hint: qsTr("What for? (not needed)")
                        onUsed: window.add()
                    }

                    TextKey {
                        id: put

                        height: 40
                        text: qsTr("Add")
                        onUsed: window.add()
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: window.dayNames

                        TextKey {
                            required property string modelData
                            required property int index

                            text: Qt.locale().dayName((index + 1) % 7, Locale.ShortFormat)
                            chosen: window.days.includes(modelData)
                            onUsed: window.days = chosen ? window.days.filter(one => one !== modelData) : [...window.days, modelData]
                        }
                    }

                    Words {
                        height: 36
                        leftPadding: 8
                        verticalAlignment: Text.AlignVCenter
                        text: window.days.length ? "" : qsTr("No day chosen: it rings once.")
                        color: Theme.soft
                        font.pixelSize: 12
                    }
                }

                ListView {
                    width: parent.width
                    height: parent.height - y
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: Alarms.all

                    delegate: Rectangle {
                        id: alarm

                        required property var modelData

                        width: ListView.view.width
                        height: 64
                        radius: Theme.horizon ? 20 : 12
                        color: Theme.dip

                        Words {
                            id: at

                            x: 16
                            anchors.verticalCenter: parent.verticalCenter
                            text: alarm.modelData.time
                            font.pixelSize: 28
                            color: alarm.modelData.on ? Theme.text : Theme.soft
                        }

                        Words {
                            anchors.left: at.right
                            anchors.leftMargin: 16
                            anchors.right: keys.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: [alarm.modelData.name, alarm.modelData.days.length === 7 ? qsTr("every day") : alarm.modelData.days.map(one => Qt.locale().dayName((window.dayNames.indexOf(one) + 1) % 7, Locale.ShortFormat)).join(" ") || qsTr("once")].filter(one => one).join("\n")
                            color: Theme.soft
                            font.pixelSize: 13
                        }

                        Row {
                            id: keys

                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter

                            TextKey {
                                text: alarm.modelData.on ? qsTr("On") : qsTr("Off")
                                chosen: alarm.modelData.on
                                onUsed: Alarms.order(alarm.modelData.on ? "off" : "on", alarm.modelData.id)
                            }

                            TextKey {
                                text: "×"
                                Accessible.name: qsTr("Remove this alarm")
                                onUsed: Alarms.order("remove", alarm.modelData.id)
                            }
                        }
                    }
                }
            }

            // Timers
            Column {
                visible: window.part === "timer"
                anchors.fill: parent
                spacing: 10

                Flow {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: [1, 3, 5, 10, 15, 25, 45, 60]

                        TextKey {
                            required property int modelData

                            text: qsTr("%1 min").arg(modelData)
                            onUsed: Alarms.order("timer", String(modelData * 60))
                        }
                    }
                }

                Field {
                    width: parent.width
                    hint: qsTr("Or write the minutes and what for: 12 pasta")
                    onUsed: {
                        const found = /^(\d+(?:[.,]\d+)?)\s*(.*)$/.exec(text.trim());
                        const seconds = found ? Math.round(Number(found[1].replace(",", ".")) * 60) : 0;
                        if (seconds > 0 && seconds < 360000) {
                            Alarms.order("timer", String(seconds), found[2]);
                            text = "";
                        }
                    }
                }

                Repeater {
                    model: Alarms.timers

                    Rectangle {
                        id: timer

                        required property var modelData
                        readonly property real remains: modelData.end - window.now.getTime() / 1000

                        width: body.width
                        height: 64
                        radius: Theme.horizon ? 20 : 12
                        color: Theme.dip
                        clip: true

                        // The water sinks while the time runs out.
                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            width: parent.width * Math.max(0, Math.min(1, timer.remains / timer.modelData.all))
                            color: Qt.alpha(Theme.accent, 0.3)
                        }

                        Words {
                            x: 16
                            anchors.verticalCenter: parent.verticalCenter
                            text: window.length(timer.remains)
                            font.pixelSize: 28
                        }

                        Words {
                            x: 150
                            width: parent.width - 220
                            anchors.verticalCenter: parent.verticalCenter
                            text: timer.modelData.name
                            color: Theme.soft
                        }

                        TextKey {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "×"
                            Accessible.name: qsTr("End this timer")
                            onUsed: Alarms.order("stop", timer.modelData.id)
                        }
                    }
                }
            }

            // Stopwatch
            Column {
                visible: window.part === "watch"
                anchors.fill: parent
                spacing: 12

                Words {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: `${Math.floor(window.ran / 60000)}:${window.two(Math.floor(window.ran / 1000) % 60)}.${window.two(Math.floor(window.ran / 10) % 100)}`
                    font.pixelSize: 52
                    // Numbers of the same width do not jump.
                    font.features: ({
                            tnum: 1
                        })
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    TextKey {
                        text: window.since ? qsTr("Stop") : qsTr("Start")
                        chosen: true
                        onUsed: {
                            const at = Date.now();
                            if (window.since)
                                window.before += at - window.since;
                            window.since = window.since ? 0 : at;
                            window.now = new Date(at);
                        }
                    }

                    TextKey {
                        text: window.since ? qsTr("Round") : qsTr("Set to zero")
                        enabled: window.ran > 0
                        onUsed: {
                            if (window.since) {
                                window.laps = [window.ran, ...window.laps];
                            } else {
                                window.before = 0;
                                window.laps = [];
                            }
                        }
                    }
                }

                ListView {
                    width: parent.width
                    height: parent.height - y
                    clip: true
                    model: window.laps

                    delegate: Words {
                        required property real modelData
                        required property int index

                        width: ListView.view.width
                        height: 30
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Round %1:  %2 s").arg(window.laps.length - index).arg(((modelData - (window.laps[index + 1] ?? 0)) / 1000).toFixed(2))
                        color: Theme.soft
                    }
                }
            }

            // Elsewhere
            Column {
                visible: window.part === "world"
                anchors.fill: parent
                spacing: 6

                Field {
                    id: city

                    width: parent.width
                    hint: qsTr("Add a city: Lagos, London, Tokyo")
                    onTextChanged: Alarms.findZones(text)
                }

                Repeater {
                    model: Alarms.zones.length ? Alarms.findZones(city.text) : []

                    SettingsRow {
                        required property string modelData

                        text: `${Alarms.cityName(modelData)}, ${modelData.split("/")[0]}`
                        leads: false
                        onUsed: {
                            if (!Alarms.cities.includes(modelData))
                                Alarms.setCities([...Alarms.cities, modelData]);
                            city.text = "";
                        }
                    }
                }

                Repeater {
                    model: Alarms.cities.filter(one => Alarms.offsets[one] !== undefined)

                    Rectangle {
                        id: place

                        required property string modelData
                        // The PC's own minutes from UTC count the other way in JavaScript.
                        readonly property int ahead: Alarms.offsets[modelData] + window.now.getTimezoneOffset()
                        readonly property date there: new Date(window.now.getTime() + ahead * 60000)

                        width: body.width
                        height: 60
                        radius: Theme.horizon ? 20 : 12
                        color: Theme.dip

                        Words {
                            x: 16
                            y: 11
                            text: Alarms.cityName(place.modelData)
                            font.pixelSize: 16
                        }

                        Words {
                            x: 16
                            y: 34
                            text: place.ahead === 0 ? qsTr("The same time as here") : place.ahead > 0 ? qsTr("%1 h later than here").arg(place.ahead / 60) : qsTr("%1 h earlier than here").arg(-place.ahead / 60)
                            color: Theme.soft
                            font.pixelSize: 12
                        }

                        Words {
                            anchors.right: away.left
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            text: place.there.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                            font.pixelSize: 24
                        }

                        TextKey {
                            id: away

                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "×"
                            Accessible.name: qsTr("Remove %1").arg(Alarms.cityName(place.modelData))
                            onUsed: Alarms.setCities(Alarms.cities.filter(one => one !== place.modelData))
                        }
                    }
                }
            }
        }

        Words {
            id: foot

            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            x: 20
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            text: Alarms.trouble || (["alarms", "timer"].includes(window.part) ? qsTr("Rings with this window closed, but not while the PC sleeps or is off.") : "")
            color: Alarms.trouble ? Theme.sun : Theme.soft
            font.pixelSize: 12
        }

        IpcHandler {
            target: "program"

            function show(part: string): void {
                window.part = part;
            }

            function timer(seconds: int): void {
                Alarms.order("timer", String(seconds), "Test");
            }

            function state(): string {
                return `${Alarms.all.length} ${Alarms.timers.length} ${Alarms.trouble ? "trouble" : "good"}`;
            }
        }
    }
}
