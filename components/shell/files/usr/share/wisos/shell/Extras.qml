import QtQuick
import Quickshell
import Quickshell.Bluetooth

// The smaller panels behind the quick controls, one at a time.
Column {
    id: extras

    property string name: ""
    readonly property var titles: ({
            bluetooth: qsTr("Bluetooth"),
            screens: qsTr("Second screen"),
            ease: qsTr("Ease of use"),
            share: qsTr("Send files"),
            speakers: qsTr("Where the sound comes out"),
            vpn: qsTr("Private network"),
            night: qsTr("Night light"),
            arrange: qsTr("Arrange the controls"),
            desks: qsTr("Desktops and windows"),
            corners: qsTr("Hot corners")
        })

    signal done
    signal panel(string what)

    component Choice: TextKey {
        width: parent?.width ?? 0
    }

    component Note: Words {
        width: parent?.width ?? 0
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    spacing: 8
    onNameChanged: {
        Quick.refresh();
        Light.refresh();
        if (name === "share")
            Quick.lookAround();
    }

    Words {
        visible: text
        text: extras.titles[extras.name] ?? ""
        font.pixelSize: 19
        font.bold: true
    }

    Loader {
        width: parent.width
        sourceComponent: ({
                bluetooth,
                screens,
                ease,
                share,
                speakers,
                vpn,
                night,
                arrange,
                desks,
                corners,
                stack
            })[extras.name] ?? null
    }

    Note {
        visible: text
        text: Quick.trouble
        color: Theme.sun
    }

    Component {
        id: desks

        Desks {
            onPanel: what => extras.panel(what)
        }
    }

    Component {
        id: corners

        Corners {}
    }

    Component {
        id: stack

        Stack {
            folder: Desk.folder
            onDone: extras.done()
        }
    }

    Component {
        id: bluetooth

        Column {
            spacing: 4

            Repeater {
                id: known

                model: Bluetooth.devices.values.filter(one => one.paired)

                Choice {
                    required property var modelData

                    text: modelData.batteryAvailable && modelData.connected ? qsTr("%1, battery %2 %").arg(modelData.name).arg(Math.round(modelData.battery * 100)) : modelData.name
                    chosen: modelData.connected
                    onUsed: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }

            Note {
                visible: known.count === 0
                text: qsTr("No device is known yet.")
            }

            Choice {
                text: qsTr("Add a device…")
                onUsed: {
                    extras.done();
                    Actions.settingsPage("kcm_bluetooth");
                }
            }
        }
    }

    Component {
        id: screens

        Column {
            spacing: 4

            Note {
                text: Quick.screens.length > 1 ? Quick.screens.join(qsTr(" and ")) : qsTr("Connect a screen or a projector, then open this again.")
            }

            Repeater {
                model: Quick.screens.length > 1 ? [["one", qsTr("Only this PC")], ["same", qsTr("The same picture on both")], ["right", qsTr("More room on the right")], ["left", qsTr("More room on the left")], ["other", qsTr("Only the second screen")]] : []

                Choice {
                    required property var modelData

                    text: modelData[1]
                    chosen: Quick.arrangement === modelData[0]
                    enabled: !Quick.busy
                    onUsed: Quick.setScreens(modelData[0])
                }
            }

            Note {
                visible: Quick.backIn > 0
                text: qsTr("Is this right? Without an answer it goes back in %1 seconds.").arg(Quick.backIn)
                color: Theme.text
            }

            Row {
                visible: Quick.backIn > 0
                spacing: 4

                TextKey {
                    text: qsTr("Keep")
                    chosen: true
                    onUsed: Quick.keepScreens()
                }

                TextKey {
                    text: qsTr("Go back")
                    onUsed: Quick.setScreens("back")
                }
            }

            Choice {
                text: qsTr("All about screens…")
                onUsed: {
                    extras.done();
                    Actions.settingsPage("kcm_kscreen");
                }
            }
        }
    }

    Component {
        id: ease

        Column {
            spacing: 4

            Switch {
                name: qsTr("Read the screen aloud")
                sign: "audio-volume-high"
                on: Quick.reader
                onUsed: Quick.press("reader")
            }

            Switch {
                name: qsTr("Keys stay pressed")
                sign: "input-keyboard"
                on: Quick.sticky
                detail: qsTr("Shift, then the letter")
                onUsed: Quick.toggleSticky()
            }

            Note {
                text: qsTr("Magnifier")
            }

            Row {
                spacing: 4

                TextKey {
                    text: qsTr("Larger")
                    onUsed: Quick.press("larger")
                }

                TextKey {
                    text: qsTr("Smaller")
                    onUsed: Quick.press("smaller")
                }

                TextKey {
                    text: qsTr("Normal")
                    onUsed: Quick.press("normal")
                }
            }

            Choice {
                text: qsTr("Turn the colours around")
                onUsed: Quick.press("invert")
            }

            Choice {
                text: qsTr("Size of text and buttons…")
                onUsed: {
                    extras.done();
                    Actions.start("wisos-welcome");
                }
            }
        }
    }

    Component {
        id: share

        Column {
            spacing: 4

            Repeater {
                id: found

                model: Quick.near

                Choice {
                    required property var modelData

                    text: modelData.name
                    onUsed: {
                        extras.done();
                        Quick.send(modelData);
                    }
                }
            }

            Note {
                visible: found.count === 0
                text: Quick.looking ? qsTr("Looking around…") : qsTr("Nothing nearby is connected. Connect a phone or PC once; it must be in the same network.")
            }

            Choice {
                text: qsTr("Look again")
                onUsed: Quick.lookAround()
            }

            Choice {
                text: qsTr("Connect a phone or PC…")
                onUsed: {
                    extras.done();
                    Actions.start("org.kde.kdeconnect.app");
                }
            }
        }
    }

    Component {
        id: speakers

        Column {
            spacing: 4

            Repeater {
                id: places

                model: Sound.places

                Choice {
                    required property var modelData

                    text: modelData.description || modelData.nickname || modelData.name
                    chosen: modelData === Sound.speaker
                    onUsed: Sound.choose(modelData)
                }
            }

            Note {
                visible: places.count === 0
                text: qsTr("No loudspeaker or headphones found.")
            }
        }
    }

    Component {
        id: vpn

        Column {
            spacing: 4

            Repeater {
                id: tunnels

                model: Quick.vpns

                Switch {
                    required property var modelData

                    name: modelData.name
                    sign: "network-vpn"
                    on: modelData.on
                    onUsed: if (!Quick.busy)
                        Quick.toggleVpn(modelData)
                }
            }

            Note {
                text: Quick.busy ? qsTr("Connecting…") : qsTr("A private network (VPN) hides what you do from the network you are in.")
            }

            Choice {
                text: tunnels.count ? qsTr("Change or add one…") : qsTr("Set one up…")
                onUsed: {
                    extras.done();
                    Actions.networkSettings();
                }
            }
        }
    }

    Component {
        id: night

        Column {
            spacing: 8

            Switch {
                name: qsTr("Night light")
                sign: "redshift-status-on"
                there: Light.nightThere
                on: Light.night
                detail: Light.day ? qsTr("Begins in the evening") : qsTr("On now")
                onUsed: Light.toggleNight()
            }

            LevelSlider {
                width: parent.width
                text: qsTr("How warm: %1").arg(Quick.warmth > 5200 ? qsTr("a little") : Quick.warmth > 3600 ? qsTr("warm") : qsTr("very warm"))
                there: Light.nightThere
                level: (6500 - Quick.warmth) / 4500
                onMoved: to => Quick.setWarmth(Math.round(6500 - to * 4500))
            }
        }
    }

    Component {
        id: arrange

        Column {
            spacing: 0

            Repeater {
                model: Quick.order

                Row {
                    id: row

                    required property string modelData
                    required property int index

                    width: parent.width

                    Words {
                        width: parent.width - 126
                        height: 42
                        verticalAlignment: Text.AlignVCenter
                        text: Quick.names[row.modelData]
                        opacity: Quick.hidden.includes(row.modelData) ? 0.45 : 1
                    }

                    RoundKey {
                        name: qsTr("%1 further up").arg(Quick.names[row.modelData])
                        sign: "go-up"
                        enabled: row.index > 0
                        onUsed: Quick.move(row.modelData, -1)
                    }

                    RoundKey {
                        name: qsTr("%1 further down").arg(Quick.names[row.modelData])
                        sign: "go-down"
                        enabled: row.index < Quick.order.length - 1
                        onUsed: Quick.move(row.modelData, 1)
                    }

                    RoundKey {
                        readonly property bool away: Quick.hidden.includes(row.modelData)

                        name: (away ? qsTr("Show %1") : qsTr("Hide %1")).arg(Quick.names[row.modelData])
                        sign: away ? "view-hidden" : "view-visible"
                        onUsed: Quick.toggleHidden(row.modelData)
                    }
                }
            }

            Choice {
                text: qsTr("As it was at first")
                onUsed: Quick.asNew()
            }
        }
    }
}
