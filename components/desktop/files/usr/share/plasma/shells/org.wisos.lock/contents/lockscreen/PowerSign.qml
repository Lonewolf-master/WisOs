import QtQuick
import org.kde.plasma.private.battery
import "file:///usr/share/wisos/start"

// How full the battery is. A PC without one shows nothing.
Row {
    id: sign

    visible: battery.hasInternalBatteries
    spacing: 10

    BatteryControlModel {
        id: battery
    }

    WaterWords {
        anchors.verticalCenter: parent.verticalCenter
        text: battery.pluggedIn ? qsTr("%1 %, plugged in").arg(battery.percent) : qsTr("%1 %").arg(battery.percent)
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 18
        radius: 5
        color: "transparent"
        border.color: "#eaf2ec"
        border.width: 2

        Rectangle {
            x: 4
            y: 4
            width: Math.max(3, 26 * battery.percent / 100)
            height: 10
            radius: 2
            color: battery.percent <= 15 && !battery.pluggedIn ? "#ffc061" : "#3fb8a6"
        }
    }
}
