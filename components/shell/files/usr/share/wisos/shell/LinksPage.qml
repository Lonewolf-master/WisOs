import QtQuick
import Quickshell

// Settings, Network: every network this PC knows, and what belongs to each.
Column {
    id: page

    property string open: ""
    property bool forgetting: false
    readonly property var kinds: ({
            wifi: qsTr("Wi-Fi"),
            cable: qsTr("cable"),
            "private": qsTr("private network"),
            mobile: qsTr("mobile")
        })
    readonly property var signs: ({
            wifi: "network-wireless",
            cable: "network-wired",
            "private": "network-vpn",
            mobile: "network-wireless"
        })

    spacing: 4
    Component.onCompleted: Links.refresh()

    component Note: Words {
        width: page.width
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    Words {
        width: page.width
        topPadding: 14
        text: qsTr("Networks this PC knows")
        font.pixelSize: 17
        font.bold: true
    }

    Note {
        visible: text
        text: Links.busy ? qsTr("One moment. Maybe your password is asked for.") : Links.trouble
        color: Links.busy ? Theme.soft : Theme.sun
    }

    Note {
        visible: Links.known && !Links.all.length
        text: qsTr("None yet.")
    }

    Repeater {
        model: ScriptModel {
            values: Links.all
            objectProp: "id"
        }

        Column {
            id: link

            required property var modelData
            readonly property bool opened: page.open === modelData.id

            width: page.width
            spacing: 6

            SettingsRow {
                text: [link.modelData.name, page.kinds[link.modelData.kind], link.modelData.on ? qsTr("connected") : ""].filter(one => one).join(", ")
                sign: page.signs[link.modelData.kind]
                onUsed: {
                    page.open = link.opened ? "" : link.modelData.id;
                    page.forgetting = false;
                }
            }

            Loader {
                active: link.opened
                width: parent.width
                height: item ? item.implicitHeight : 0

                sourceComponent: Column {
                    id: about

                    property bool own: link.modelData.fixed

                    spacing: 6
                    bottomPadding: 12

                    Note {
                        visible: link.modelData.address !== ""
                        text: qsTr("Address of this PC: %1").arg(link.modelData.address)
                    }

                    Switch {
                        width: page.width
                        name: qsTr("Connect by itself")
                        sign: ""
                        there: !Links.busy
                        on: link.modelData.auto
                        onUsed: Links.act(["auto", link.modelData.id, on ? "off" : "on"])
                    }

                    // Only for the one in use: a wrong address shows at once there.
                    Row {
                        visible: link.modelData.on && link.modelData.kind !== "private"
                        spacing: 4

                        TextKey {
                            text: qsTr("Address from the network")
                            chosen: !about.own
                            enabled: !Links.busy
                            onUsed: {
                                about.own = false;
                                if (link.modelData.fixed)
                                    Links.act(["given", link.modelData.id]);
                            }
                        }

                        TextKey {
                            text: qsTr("My own address")
                            chosen: about.own
                            onUsed: about.own = true
                        }
                    }

                    Column {
                        visible: about.own && link.modelData.on
                        spacing: 6

                        Field {
                            id: address

                            width: page.width
                            hint: qsTr("Address, like 192.168.1.20/24")
                            text: link.modelData.address
                        }

                        Field {
                            id: gateway

                            width: page.width
                            hint: qsTr("Router, like 192.168.1.1")
                            text: link.modelData.gateway
                        }

                        Field {
                            id: names

                            width: page.width
                            hint: qsTr("Name server (DNS), like 1.1.1.1")
                            text: link.modelData.dns
                        }

                        TextKey {
                            text: qsTr("Use this address")
                            enabled: !Links.busy
                            onUsed: Links.act(["fixed", link.modelData.id, address.text.trim(), gateway.text.trim(), names.text.trim()])
                        }
                    }

                    TextKey {
                        text: page.forgetting ? qsTr("Really forget it, with its password") : qsTr("Forget this network")
                        enabled: !Links.busy
                        onUsed: {
                            if (page.forgetting)
                                Links.act(["forget", link.modelData.id]);
                            page.forgetting = !page.forgetting;
                        }
                    }
                }
            }
        }
    }

    TextKey {
        text: qsTr("Add a private network (VPN) from a file…")
        enabled: !Links.busy
        onUsed: Links.act(["import"])
    }
}
