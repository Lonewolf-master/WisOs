import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking

// The part of a page that we draw ourselves.
Loader {
    id: part

    property string name: ""

    sourceComponent: ({
            Pictures: pictures,
            Hours: hours,
            Island: island,
            Gallery: gallery,
            Displays: displays,
            Sound: sound,
            Network: network,
            Bluetooth: bluetooth,
            Messages: messages,
            Room: room,
            Programs: programs,
            Power: power,
            Layouts: layouts,
            People: people,
            About: about
        })[name] ?? null

    Component {
        id: hours

        Column {
            spacing: 12

            HoursPage {
                width: parent.width
            }

            TonguePage {
                width: parent.width
            }
        }
    }

    Component {
        id: pictures

        Pictures {}
    }

    // These two belong to the desktop that runs, so they open there.
    Component {
        id: island

        SettingsRow {
            text: qsTr("What happens now: music, copying, messages")
            onUsed: Actions.panel("happens")
        }
    }

    Component {
        id: gallery

        SettingsRow {
            text: qsTr("Open the gallery and choose widgets")
            onUsed: Actions.panel("widgets")
        }
    }

    Component {
        id: messages

        Column {
            spacing: 6

            SettingsRow {
                text: qsTr("Focus: keep messages quiet for a while")
                onUsed: Actions.panel("focus")
            }

            SendersPage {
                width: parent.width
            }
        }
    }

    Component {
        id: displays

        Column {
            spacing: 6
            Component.onCompleted: Light.refresh()

            LevelSlider {
                width: parent.width
                text: Light.text
                there: Light.there
                level: Light.level
                onMoved: to => Light.set(to)
            }

            Switch {
                name: qsTr("Night light")
                sign: "redshift-status-on"
                there: Light.nightThere
                on: Light.night
                detail: qsTr("Warmer colours in the evening")
                onUsed: Light.toggleNight()
            }

            ScreensPage {
                width: parent.width
            }
        }
    }

    Component {
        id: sound

        Column {
            spacing: 6

            LevelSlider {
                width: parent.width
                text: Sound.text
                there: Sound.there
                level: Sound.muted ? 0 : Sound.volume
                onMoved: to => Sound.set(to)
            }

            Switch {
                name: qsTr("No sound at all")
                sign: "audio-volume-muted"
                there: Sound.there
                on: Sound.muted
                onUsed: Sound.toggleMute()
            }
        }
    }

    Component {
        id: network

        Column {
            spacing: 6

            Switch {
                name: qsTr("Wi-Fi")
                sign: "network-wireless"
                there: Networking.devices.values.some(one => one.type === DeviceType.Wifi) && Networking.wifiHardwareEnabled
                on: Networking.wifiEnabled
                onUsed: Networking.wifiEnabled = !Networking.wifiEnabled
            }

            Networks {
                width: parent.width
                visible: wifi !== null
                up: visible
            }
        }
    }

    Component {
        id: bluetooth

        Column {
            spacing: 6

            Switch {
                readonly property var adapter: Bluetooth.defaultAdapter

                name: qsTr("Bluetooth")
                sign: "network-bluetooth"
                there: adapter !== null
                on: adapter?.enabled ?? false
                detail: adapter?.devices.values.filter(one => one.connected).map(one => one.name).join(", ") ?? ""
                onUsed: adapter.enabled = !adapter.enabled
            }

            Devices {}
        }
    }

    Component {
        id: room

        Column {
            spacing: 8
            Component.onCompleted: Values.wanted++
            Component.onDestruction: Values.wanted--

            Words {
                width: parent.width
                text: Values.disk ? qsTr("%1 GB free of %2 GB").arg(Math.round(Values.free)).arg(Math.round(Values.disk)) : ""
                font.pixelSize: 19
                font.bold: true
            }

            Rectangle {
                width: parent.width
                height: 10
                radius: 5
                color: Theme.dip

                Rectangle {
                    readonly property real full: Values.disk ? 1 - Values.free / Values.disk : 0

                    width: parent.width * full
                    height: parent.height
                    radius: 5
                    color: full > 0.9 ? Theme.sun : Theme.accent
                }
            }
        }
    }

    Component {
        id: programs

        StartsPage {}
    }

    Component {
        id: people

        PeoplePage {}
    }

    Component {
        id: layouts

        LayoutsPage {}
    }

    Component {
        id: power

        Power {}
    }

    Component {
        id: about

        Column {
            spacing: 4
            Component.onCompleted: Values.wanted++
            Component.onDestruction: Values.wanted--

            Words {
                text: System.release
                font.pixelSize: 24
                font.bold: true
            }

            Words {
                width: parent.width
                text: System.processor
                color: Theme.soft
            }

            Words {
                text: qsTr("%1 GB of memory").arg(Values.memory.toFixed(1))
                color: Theme.soft
            }
        }
    }
}
