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
    // A panel of its own: "networks", "power", "screens" and so on.
    signal panel(string what)

    // What each control shows and does. Quick.shown says which, and in which order.
    readonly property var all: ({
            wifi: {
                sign: "network-wireless",
                there: wifi !== null && Networking.wifiHardwareEnabled,
                on: Networking.wifiEnabled,
                detail: !Networking.wifiEnabled ? qsTr("Off") : wifi?.networks.values.find(one => one.connected)?.name ?? qsTr("Not connected"),
                use: () => Networking.wifiEnabled = !Networking.wifiEnabled,
                open: "networks"
            },
            bluetooth: {
                sign: "network-bluetooth",
                there: bluetooth !== null,
                on: bluetooth?.enabled ?? false,
                detail: !bluetooth?.enabled ? qsTr("Off") : bluetooth.devices.values.find(one => one.connected)?.name ?? qsTr("On"),
                use: () => bluetooth.enabled = !bluetooth.enabled,
                open: "bluetooth"
            },
            airplane: {
                sign: "network-flightmode-on",
                there: Quick.airplaneThere,
                on: Quick.airplane,
                detail: Quick.airplane ? qsTr("All radios off") : qsTr("Off"),
                use: () => Quick.toggleAirplane()
            },
            calm: {
                sign: "notifications-disabled",
                on: Notices.quiet,
                detail: Notices.quiet ? qsTr("On") : qsTr("Off"),
                use: () => Notices.quiet = !Notices.quiet,
                open: "focus"
            },
            night: {
                sign: "redshift-status-on",
                there: Light.nightThere,
                on: Light.night,
                detail: !Light.night ? qsTr("Off") : Light.day ? qsTr("In the evening") : qsTr("On"),
                use: () => Light.toggleNight(),
                open: "night"
            },
            power: {
                sign: "battery-profile-powersave",
                on: PowerProfiles.profile === PowerProfile.PowerSaver,
                detail: PowerProfiles.profile === PowerProfile.PowerSaver ? qsTr("On") : PowerProfiles.profile === PowerProfile.Performance ? qsTr("Fast") : qsTr("Balanced"),
                use: () => PowerProfiles.profile = PowerProfiles.profile === PowerProfile.PowerSaver ? PowerProfile.Balanced : PowerProfile.PowerSaver,
                open: "power"
            },
            screens: {
                sign: "video-display",
                on: Quick.arrangement !== "one",
                detail: Quick.screens.length > 1 ? Quick.screens[1] : qsTr("None connected"),
                open: "screens"
            },
            share: {
                sign: "document-send",
                detail: qsTr("To what is nearby"),
                open: "share"
            },
            ease: {
                sign: "preferences-desktop-accessibility",
                on: Quick.reader || Quick.sticky,
                detail: Quick.reader ? qsTr("Reads aloud") : Quick.sticky ? qsTr("Keys stay pressed") : qsTr("See and hear better"),
                open: "ease"
            },
            vpn: {
                sign: "network-vpn",
                on: Quick.vpns.some(one => one.on),
                detail: Quick.vpns.find(one => one.on)?.name ?? (Quick.vpns.length ? qsTr("Off") : qsTr("None set up")),
                open: "vpn"
            }
        })

    spacing: 8
    onVisibleChanged: if (visible)
        Quick.refresh()

    Grid {
        width: parent.width
        columns: 2
        spacing: 6

        Repeater {
            model: Quick.shown

            Tile {
                required property string modelData
                readonly property var about: controls.all[modelData]

                width: (controls.width - 6) / 2
                name: Quick.names[modelData]
                sign: about.sign
                there: about.there ?? true
                on: about.on ?? false
                detail: about.detail
                more: about.open !== undefined
                switches: about.use !== undefined
                onUsed: about.use()
                onOpened: controls.panel(about.open)
            }
        }
    }

    Words {
        visible: text
        width: parent.width
        wrapMode: Text.Wrap
        text: Quick.trouble
        color: Theme.sun
        font.pixelSize: 12
    }

    Row {
        width: parent.width
        spacing: 6

        LevelSlider {
            width: parent.width - 48
            text: Sound.text
            there: Sound.there
            level: Sound.muted ? 0 : Sound.volume
            onMoved: to => Sound.set(to)
        }

        RoundKey {
            name: qsTr("Choose the loudspeaker")
            sign: "audio-speakers-symbolic"
            onUsed: controls.panel("speakers")
        }
    }

    LevelSlider {
        width: parent.width
        text: Light.text
        there: Light.there
        level: Light.level
        onMoved: to => Light.set(to)
    }

    LevelSlider {
        visible: Light.keysThere
        width: parent.width
        text: qsTr("Light of the keyboard %1 %").arg(Math.round(Light.keys * 100))
        level: Light.keys
        onMoved: to => Light.setKeys(to)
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
            text: qsTr("Desktops…")
            onUsed: controls.panel("desks")
        }

        TextKey {
            text: qsTr("Arrange…")
            onUsed: controls.panel("arrange")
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
