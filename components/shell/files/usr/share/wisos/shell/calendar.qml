//@ pragma UseQApplication
//@ pragma AppId wisos-calendar
// Wis Calendar: a month at a glance, and what happens on the day beside it.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: window

        property date today: new Date()
        property date chosen: new Date()
        // The first of the month that is shown.
        property date month: new Date(today.getFullYear(), today.getMonth(), 1)
        property string changing: ""
        property string repeat: "never"
        property string remind: "-"
        readonly property int lead: (month.getDay() - Qt.locale().firstDayOfWeek + 7) % 7
        readonly property string day: Dates.text(chosen)
        readonly property var here: Dates.on(day)
        readonly property bool wide: width > 760

        function dayAt(index: int): date {
            return new Date(month.getFullYear(), month.getMonth(), 1 - lead + index);
        }

        function look(): void {
            Dates.look(dayAt(0), dayAt(41));
        }

        function turn(by: int): void {
            month = new Date(month.getFullYear(), month.getMonth() + by, 1);
            look();
        }

        function go(day: date): void {
            chosen = day;
            if (day.getMonth() !== month.getMonth() || day.getFullYear() !== month.getFullYear()) {
                month = new Date(day.getFullYear(), day.getMonth(), 1);
                look();
            }
            clear();
        }

        function clear(): void {
            changing = "";
            name.text = "";
            time.text = "";
            repeat = "never";
            remind = "-";
            Dates.trouble = "";
        }

        function edit(one: var): void {
            changing = one.id;
            name.text = one.name;
            time.text = one.time === "-" ? "" : one.time;
            repeat = one.repeat;
            remind = one.remind;
            name.input.forceActiveFocus();
        }

        function save(): void {
            const at = /^(\d{1,2})(?:[:. ]?(\d{2}))?$/.exec(time.text.trim());
            if (!name.text.trim() || (time.text.trim() && (!at || Number(at[1]) > 23 || Number(at[2] ?? 0) > 59))) {
                Dates.trouble = qsTr("Write a name, and the time like 9:30.");
                return;
            }
            const when = at ? `${at[1].padStart(2, "0")}:${at[2] ?? "00"}` : "-";
            // One that comes again keeps its first day.
            const first = here.find(one => one.id === changing)?.first ?? day;
            Dates.order(...(changing ? ["change", changing, first] : ["add", day]), when, repeat, remind, name.text);
        }

        title: qsTr("Calendar")
        implicitWidth: 980
        implicitHeight: 640
        minimumSize: Qt.size(560, 460)
        color: Theme.water
        Component.onCompleted: look()
        onVisibleChanged: if (!visible)
            Qt.quit()

        Connections {
            target: Dates

            function onKept(): void {
                window.clear();
            }
        }

        // At midnight the sign for today moves on.
        Timer {
            interval: 30000
            running: true
            repeat: true
            onTriggered: if (new Date().getDate() !== window.today.getDate())
                window.today = new Date()
        }

        component Choice: Flow {
            id: choice

            required property var all
            required property string now
            signal picked(string what)

            width: parent.width
            spacing: 2

            Repeater {
                model: choice.all

                TextKey {
                    required property var modelData

                    text: modelData[1]
                    chosen: choice.now === modelData[0]
                    onUsed: choice.picked(modelData[0])
                }
            }
        }

        Item {
            id: sheet

            x: 22
            y: 16
            width: parent.width - side.width - 44
            height: parent.height - 32
            focus: true
            Keys.onPressed: event => {
                const by = {
                    [Qt.Key_Left]: -1,
                    [Qt.Key_Right]: 1,
                    [Qt.Key_Up]: -7,
                    [Qt.Key_Down]: 7
                }[event.key];
                if (by) {
                    const day = window.chosen;
                    window.go(new Date(day.getFullYear(), day.getMonth(), day.getDate() + by));
                    event.accepted = true;
                } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                    window.turn(event.key === Qt.Key_PageUp ? -1 : 1);
                    event.accepted = true;
                }
            }

            Words {
                height: 42
                verticalAlignment: Text.AlignVCenter
                width: parent.width - turns.width - 8
                text: window.month.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                font.pixelSize: 24
                font.bold: true
            }

            Row {
                id: turns

                anchors.right: parent.right

                RoundKey {
                    name: qsTr("The month before")
                    sign: "go-previous"
                    onUsed: window.turn(-1)
                }

                TextKey {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Today")
                    onUsed: window.go(new Date())
                }

                RoundKey {
                    name: qsTr("The next month")
                    sign: "go-next"
                    onUsed: window.turn(1)
                }
            }

            Row {
                y: 52

                Repeater {
                    model: 7

                    Words {
                        required property int index

                        width: Math.floor(sheet.width / 7)
                        leftPadding: 9
                        text: Qt.locale().standaloneDayName((Qt.locale().firstDayOfWeek + index) % 7, Locale.ShortFormat)
                        color: Theme.soft
                        font.pixelSize: 13
                    }
                }
            }

            Grid {
                id: days

                y: 76
                columns: 7

                Repeater {
                    model: 42

                    Rectangle {
                        id: cell

                        required property int index
                        readonly property date at: window.dayAt(index)
                        readonly property string name: Dates.text(at)
                        readonly property var found: Dates.on(name)
                        readonly property bool now: name === Dates.text(window.today)
                        readonly property int room: Math.max(0, Math.floor((height - 34) / 19))

                        width: Math.floor(sheet.width / 7)
                        height: Math.floor((sheet.height - days.y) / 6)
                        radius: 12
                        color: name === window.day ? Theme.dip : "transparent"
                        opacity: at.getMonth() === window.month.getMonth() ? 1 : 0.45
                        Accessible.role: Accessible.Button
                        Accessible.name: at.toLocaleDateString(Qt.locale(), Locale.LongFormat)
                        Accessible.description: found.map(one => one.name).join(", ")
                        Accessible.onPressAction: window.go(at)

                        Rectangle {
                            x: 5
                            y: 4
                            width: 26
                            height: 26
                            radius: 13
                            color: cell.now ? Theme.sun : "transparent"

                            Words {
                                anchors.centerIn: parent
                                text: cell.at.getDate()
                                color: cell.now ? Theme.ink : Theme.text
                                font.bold: cell.now
                            }
                        }

                        Column {
                            x: 5
                            y: 32
                            width: parent.width - 10
                            spacing: 2

                            Repeater {
                                // The last line tells how many more there are.
                                model: cell.found.length > cell.room ? cell.found.slice(0, Math.max(0, cell.room - 1)) : cell.found

                                Rectangle {
                                    id: line

                                    required property var modelData

                                    width: parent.width
                                    height: 17
                                    radius: 5
                                    color: Theme.accent

                                    Words {
                                        x: 5
                                        width: parent.width - 8
                                        height: parent.height
                                        verticalAlignment: Text.AlignVCenter
                                        text: line.modelData.name
                                        color: Theme.water
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Words {
                                visible: cell.room > 0 && cell.found.length > cell.room
                                leftPadding: 5
                                text: qsTr("%1 more").arg(cell.found.length - cell.room + 1)
                                color: Theme.soft
                                font.pixelSize: 11
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                sheet.forceActiveFocus();
                                window.go(cell.at);
                            }
                            onDoubleClicked: name.input.forceActiveFocus()
                        }
                    }
                }
            }
        }

        Rectangle {
            id: side

            anchors.right: parent.right
            width: window.wide ? 320 : 250
            height: parent.height
            color: Theme.dip

            Flickable {
                anchors.fill: parent
                anchors.margins: 18
                contentHeight: all.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: all

                    width: parent.width
                    spacing: 10

                    Words {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: window.chosen.toLocaleDateString(Qt.locale(), Locale.LongFormat)
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Words {
                        visible: !window.here.length
                        text: qsTr("Nothing on this day.")
                        color: Theme.soft
                    }

                    Repeater {
                        model: window.here

                        Rectangle {
                            id: one

                            required property var modelData

                            width: all.width
                            height: 52
                            radius: 12
                            color: Theme.water
                            border.width: window.changing === modelData.id ? 2 : 0
                            border.color: Theme.accent
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.name
                            Accessible.description: when.text
                            Accessible.onPressAction: window.edit(modelData)

                            MouseArea {
                                anchors.fill: parent
                                onClicked: window.edit(one.modelData)
                            }

                            Words {
                                x: 12
                                y: 8
                                width: parent.width - 62
                                text: one.modelData.name
                                font.bold: true
                            }

                            Words {
                                id: when

                                x: 12
                                y: 28
                                width: parent.width - 62
                                text: [one.modelData.time === "-" ? qsTr("All day") : one.modelData.time, ({
                                        daily: qsTr("every day"),
                                        weekly: qsTr("every week"),
                                        monthly: qsTr("every month"),
                                        yearly: qsTr("every year")
                                    })[one.modelData.repeat] ?? ""].filter(text => text).join(", ")
                                color: Theme.soft
                                font.pixelSize: 12
                            }

                            RoundKey {
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                name: one.modelData.repeat === "never" ? qsTr("Remove %1").arg(one.modelData.name) : qsTr("Remove %1 from all days").arg(one.modelData.name)
                                sign: "edit-delete-remove"
                                onUsed: Dates.order("remove", one.modelData.id)
                            }
                        }
                    }

                    Item {
                        width: 1
                        height: 6
                    }

                    Words {
                        text: window.changing ? qsTr("Change it") : qsTr("New on this day")
                        font.bold: true
                    }

                    Field {
                        id: name

                        width: parent.width
                        color: Theme.water
                        hint: qsTr("What?")
                        onUsed: window.save()
                    }

                    Field {
                        id: time

                        width: parent.width
                        color: Theme.water
                        hint: qsTr("When? Empty for all day")
                        onUsed: window.save()
                    }

                    Words {
                        text: qsTr("Again")
                        color: Theme.soft
                        font.pixelSize: 13
                    }

                    Choice {
                        all: [["never", qsTr("Never")], ["daily", qsTr("Day")], ["weekly", qsTr("Week")], ["monthly", qsTr("Month")], ["yearly", qsTr("Year")]]
                        now: window.repeat
                        onPicked: what => window.repeat = what
                    }

                    Words {
                        text: qsTr("Remind me")
                        color: Theme.soft
                        font.pixelSize: 13
                    }

                    Choice {
                        all: [["-", qsTr("No")], ["0", time.text.trim() ? qsTr("Then") : qsTr("At nine")], ["10", qsTr("10 minutes")], ["60", qsTr("1 hour")], ["1440", qsTr("1 day")]]
                        now: window.remind
                        onPicked: what => window.remind = what
                    }

                    Words {
                        visible: text
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: Dates.trouble
                        color: Theme.sun
                    }

                    Row {
                        spacing: 4

                        TextKey {
                            text: window.changing ? qsTr("Save") : qsTr("Add")
                            chosen: true
                            onUsed: window.save()
                        }

                        TextKey {
                            visible: window.changing !== ""
                            text: qsTr("Leave it")
                            onUsed: window.clear()
                        }
                    }
                }
            }
        }

        IpcHandler {
            target: "program"

            function add(what: string, when: string, again: string, before: string): void {
                window.clear();
                name.text = what;
                time.text = when;
                window.repeat = again;
                window.remind = before;
                window.save();
            }

            // Where the last day ends, and how large the page is.
            function days(): string {
                return `${Math.round(days.width)}x${Math.round(days.height)} of ${Math.round(sheet.width)}x${Math.round(sheet.height - days.y)}`;
            }

            function state(): string {
                return `${window.day} ${window.here.length} ${Dates.all.length} ${Dates.trouble || "good"}`;
            }
        }
    }
}
