import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower

Column {
    id: controls

    required property var window
    readonly property var wifi: Networking.devices.values.find(one => one.type === DeviceType.Wifi) ?? null
    readonly property var bluetooth: Bluetooth.defaultAdapter

    signal done
    signal wallpaper
    signal clipboard
    signal widgets
    signal networks
    signal power
    signal calm

    spacing: 2

    Switch {
        name: qsTr("Wi-Fi")
        sign: "network-wireless"
        there: controls.wifi !== null && Networking.wifiHardwareEnabled
        on: Networking.wifiEnabled
        detail: controls.wifi?.networks.values.find(one => one.connected)?.name ?? qsTr("Not connected")
        more: true
        onUsed: Networking.wifiEnabled = !Networking.wifiEnabled
        onOpened: controls.networks()
    }

    Switch {
        name: qsTr("Bluetooth")
        sign: "network-bluetooth"
        there: controls.bluetooth !== null
        on: controls.bluetooth?.enabled ?? false
        detail: controls.bluetooth?.devices.values.find(one => one.connected)?.name ?? ""
        onUsed: controls.bluetooth.enabled = !controls.bluetooth.enabled
    }

    Switch {
        name: qsTr("Save power")
        sign: "battery-profile-powersave"
        on: PowerProfiles.profile === PowerProfile.PowerSaver
        more: true
        onOpened: controls.power()
        onUsed: PowerProfiles.profile = on ? PowerProfile.Balanced : PowerProfile.PowerSaver
    }

    Switch {
        name: qsTr("Do not disturb")
        sign: "notifications-disabled"
        on: Notices.quiet
        more: true
        onOpened: controls.calm()
        onUsed: Notices.quiet = !Notices.quiet
    }

    Switch {
        name: qsTr("Night light")
        sign: "redshift-status-on"
        there: Light.nightThere
        on: Light.night
        detail: Light.day ? qsTr("In the evening") : ""
        onUsed: Light.toggleNight()
    }

    Item {
        width: 1
        height: 8
    }

    LevelSlider {
        width: parent.width
        text: Sound.text
        there: Sound.there
        level: Sound.muted ? 0 : Sound.volume
        onMoved: to => Sound.set(to)
    }

    LevelSlider {
        width: parent.width
        text: Light.text
        there: Light.there
        level: Light.level
        onMoved: to => Light.set(to)
    }

    Item {
        width: 1
        height: 8
    }

    Tray {
        window: controls.window
    }

    Row {
        spacing: 2

        TextKey {
            text: qsTr("Wallpaper…")
            onUsed: controls.wallpaper()
        }

        TextKey {
            text: qsTr("Copied texts…")
            onUsed: controls.clipboard()
        }

        TextKey {
            text: qsTr("Widgets…")
            onUsed: controls.widgets()
        }
    }

    Row {
        spacing: 2

        TextKey {
            text: qsTr("Settings")
            onUsed: {
                controls.done();
                Actions.settings();
            }
        }

        TextKey {
            text: qsTr("Lock")
            onUsed: {
                controls.done();
                Actions.lock();
            }
        }

        TextKey {
            text: qsTr("Turn off…")
            onUsed: {
                controls.done();
                Actions.turnOff();
            }
        }
    }
}
