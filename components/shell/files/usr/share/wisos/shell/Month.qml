import QtQuick

// This month. Only to look at: appointments belong to a calendar program.
Column {
    id: month

    required property date today
    readonly property int first: Qt.locale().firstDayOfWeek
    readonly property int days: new Date(today.getFullYear(), today.getMonth() + 1, 0).getDate()
    readonly property int lead: (new Date(today.getFullYear(), today.getMonth(), 1).getDay() - first + 7) % 7

    spacing: 8

    Words {
        text: month.today.toLocaleDateString(Qt.locale(), Locale.LongFormat)
        font.bold: true
    }

    Grid {
        columns: 7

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
            }
        }
    }
}
