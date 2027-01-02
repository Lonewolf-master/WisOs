import QtQuick

// The battery that fills, beside the time. It stands next to what goes on and never
// takes its place.
Row {
    id: charge

    property color ink: Theme.text
    property color glow: Theme.accent

    visible: Charging.on
    spacing: 7
    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("Charging, %1 %").arg(Charging.level)

    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 33
        height: 16

        Rectangle {
            width: 30
            height: 16
            radius: 5
            color: "transparent"
            border.color: charge.ink
            border.width: 1.5
            opacity: 0.7
        }

        Rectangle {
            x: 31
            y: 5
            width: 2
            height: 6
            radius: 1
            color: charge.ink
            opacity: 0.7
        }

        // What is there already.
        Rectangle {
            id: there

            x: 3
            y: 3
            width: Math.max(3, 24 * Charging.level / 100)
            height: 10
            radius: 2.5
            color: charge.glow
        }

        // What comes: it runs on from there to the end, and begins again.
        Rectangle {
            visible: !Charging.full
            x: 3
            y: 3
            width: there.width + (24 - there.width) * Charging.step / 3
            height: 10
            radius: 2.5
            color: charge.glow
            opacity: 0.4
        }
    }

    Words {
        anchors.verticalCenter: parent.verticalCenter
        text: Charging.fresh ? qsTr("Charging %1 %").arg(Charging.level) : qsTr("%1 %").arg(Charging.level)
        color: charge.ink
        font.pixelSize: 14
        font.bold: Charging.fresh
    }
}
