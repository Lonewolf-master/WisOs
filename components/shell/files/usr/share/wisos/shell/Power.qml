import QtQuick
import Quickshell.Services.UPower

// The battery, and how the PC spends its power.
Column {
    id: power

    readonly property var battery: UPower.displayDevice?.isLaptopBattery ? UPower.displayDevice : null
    // The battery itself knows its health; the sum of all batteries does not.
    readonly property var cell: UPower.devices.values.find(one => one.isLaptopBattery && one.healthSupported) ?? null

    function span(seconds: real): string {
        const minutes = Math.round(seconds / 60);
        return minutes < 60 ? qsTr("%1 min").arg(minutes) : qsTr("%1 h %2 min").arg(Math.floor(minutes / 60)).arg(minutes % 60);
    }

    spacing: 8

    Words {
        text: qsTr("Power")
        font.pixelSize: 19
        font.bold: true
    }

    Words {
        visible: power.battery === null
        text: qsTr("This PC has no battery.")
        color: Theme.soft
    }

    Words {
        visible: power.battery !== null
        text: qsTr("%1 %").arg(Math.round((power.battery?.percentage ?? 0) * 100))
        font.pixelSize: 38
        font.bold: true
    }

    Rectangle {
        visible: power.battery !== null
        width: parent.width
        height: 10
        radius: 5
        color: Theme.dip

        Rectangle {
            width: parent.width * (power.battery?.percentage ?? 0)
            height: parent.height
            radius: 5
            color: UPower.onBattery && (power.battery?.percentage ?? 1) < 0.15 ? Theme.sun : Theme.accent
        }
    }

    Words {
        visible: power.battery !== null
        width: parent.width
        wrapMode: Text.Wrap
        // Right after plugging in or out the time is not known yet.
        text: UPower.onBattery ? (power.battery?.timeToEmpty > 0 ? qsTr("About %1 left").arg(power.span(power.battery.timeToEmpty)) : qsTr("On battery")) : power.battery?.timeToFull > 0 ? qsTr("Full in about %1").arg(power.span(power.battery.timeToFull)) : qsTr("Plugged in")
        color: Theme.soft
    }

    Words {
        visible: power.cell !== null
        text: qsTr("Health of the battery: %1 %").arg(Math.round(power.cell?.healthPercentage ?? 0))
        color: Theme.soft
    }

    Row {
        spacing: 4

        TextKey {
            text: qsTr("Save")
            chosen: PowerProfiles.profile === PowerProfile.PowerSaver
            onUsed: PowerProfiles.profile = PowerProfile.PowerSaver
        }

        TextKey {
            text: qsTr("Balanced")
            chosen: PowerProfiles.profile === PowerProfile.Balanced
            onUsed: PowerProfiles.profile = PowerProfile.Balanced
        }

        TextKey {
            visible: PowerProfiles.hasPerformanceProfile
            text: qsTr("Fast")
            chosen: PowerProfiles.profile === PowerProfile.Performance
            onUsed: PowerProfiles.profile = PowerProfile.Performance
        }
    }
}
