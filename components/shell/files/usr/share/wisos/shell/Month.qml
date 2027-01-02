import QtQuick

// This month, with a dot where something happens, and what there is today. A click opens
// the calendar.
Column {
    id: month

    required property date today
    readonly property int first: Qt.locale().firstDayOfWeek
    readonly property int days: new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate()
    readonly property int lead: (new Date(today.getFullYear(), today.getMonth(), 1).getDay() - first + 7) % 7

    signal used

    function look(): void {
        Dates.look(new Date(today.getFullYear(), today.getMonth(), 1), new Date(today.getFullYear(), today.getMonth() + 1, 0));
    }

    spacing: 8
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Open the calendar")
    Accessible.onPressAction: open()

    function open(): void {
        used();
        Actions.start("wisos-calendar");
    }

    Words {
        text: month.today.toLocaleDateString(Qt.locale(), Locale.LongFormat)
        font.bold: true
    }

    Repeater {
        model: Dates.on(Dates.text(month.today)).slice(0, 4)

        Words {
            required property var modelData

            width: month.width
            text: [modelData.time === "-" ? "" : modelData.time, modelData.name].filter(one => one).join("  ")
            color: Theme.soft
        }
    }

    Grid {
        columns: 7

        TapHandler {
            onTapped: month.open()
        }

        Repeater {
            model: 7

            Words {
                required property int index

                width: Math.floor(month.width / 7)
                height: 24
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().standaloneDayName((month.first + index) % 7, Locale.ShortFormat)
                color: Theme.soft
                font.pixelSize: 12
            }
        }

        Repeater {
            model: month.lead + month.days

            Rectangle {
                id: day

                required property int index
                readonly property int number: index - month.lead + 1
                readonly property bool now: number === month.today.getDate()

                width: Math.floor(month.width / 7)
                height: 28
                radius: 8
                color: now ? Theme.sun : "transparent"

                Words {
                    visible: day.number > 0
                    anchors.centerIn: parent
                    text: day.number
                    color: day.now ? Theme.ink : Theme.text
                    font.bold: day.now
                }

                Rectangle {
                    visible: day.number > 0 && Dates.on(Dates.text(new Date(month.today.getFullYear(), month.today.getMonth(), day.number))).length > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 23
                    width: 4
                    height: 4
                    radius: 2
                    color: day.now ? Theme.ink : Theme.accent
                }
            }
        }
    }
}
