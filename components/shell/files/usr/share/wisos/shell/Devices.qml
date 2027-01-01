import QtQuick
import Quickshell.Bluetooth

// Bluetooth devices: the known ones, and new ones nearby while somebody looks for them.
Column {
    id: devices

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool ready: adapter?.enabled ?? false
    property bool looking: false
    // Only its address: the device itself can go away at any moment.
    property string wanted: ""
    property string trouble: ""
    readonly property var all: ready ? Bluetooth.devices.values : []

    function look(on: bool): void {
        trouble = "";
        looking = on && ready;
        if (ready)
            adapter.discovering = looking;
    }

    function add(one: var): void {
        trouble = "";
        wanted = one.address;
        one.pair();
    }

    width: parent?.width ?? 0
    spacing: 4
    onReadyChanged: if (!ready)
        looking = false
    // Looking around costs power, also in the devices nearby.
    Component.onDestruction: if (looking && adapter)
        adapter.discovering = false

    component Note: Words {
        width: parent?.width ?? 0
        wrapMode: Text.Wrap
        color: Theme.soft
        font.pixelSize: 13
    }

    Timer {
        interval: 90000
        running: devices.looking
        onTriggered: devices.look(false)
    }

    Timer {
        interval: 40000
        running: devices.wanted !== ""
        onTriggered: {
            devices.wanted = "";
            devices.trouble = qsTr("The device did not answer. Is it still ready to connect?");
        }
    }

    Repeater {
        id: known

        model: devices.all.filter(one => one.paired)

        Item {
            id: line

            required property var modelData
            readonly property bool fresh: modelData?.paired && modelData.address === devices.wanted

            width: devices.width
            height: key.height
            // A new one may come back by itself later, and is used at once.
            Component.onCompleted: if (fresh) {
                devices.wanted = "";
                modelData.trusted = true;
                modelData.connect();
            }

            TextKey {
                id: key

                width: parent.width - (away.visible ? away.width + 6 : 0)
                text: !line.modelData ? "" : line.modelData.batteryAvailable && line.modelData.connected ? qsTr("%1, battery %2 %").arg(line.modelData.name).arg(Math.round(line.modelData.battery * 100)) : line.modelData.name
                chosen: line.modelData?.connected ?? false
                onUsed: line.modelData.connected ? line.modelData.disconnect() : line.modelData.connect()
            }

            TextKey {
                id: away

                visible: devices.looking
                anchors.right: parent.right
                text: qsTr("Forget")
                onUsed: line.modelData.forget()
            }
        }
    }

    Note {
        visible: !devices.ready
        text: devices.adapter ? qsTr("Bluetooth is off.") : qsTr("This PC has no Bluetooth.")
    }

    Note {
        visible: devices.ready && known.count === 0 && !devices.looking
        text: qsTr("No device is known yet.")
    }

    Note {
        visible: devices.looking
        text: qsTr("Make your device ready to connect. It then appears here.")
    }

    Repeater {
        model: devices.looking ? devices.all.filter(one => !one.paired && one.deviceName).slice(0, 8) : []

        TextKey {
            required property var modelData

            width: devices.width
            text: modelData?.address === devices.wanted ? qsTr("%1: connecting…").arg(modelData.deviceName) : modelData?.deviceName ?? ""
            onUsed: if (!devices.wanted)
                devices.add(modelData)
        }
    }

    Note {
        visible: text
        text: devices.trouble
        color: Theme.sun
    }

    TextKey {
        visible: devices.ready
        text: devices.looking ? qsTr("Done") : qsTr("Add a device")
        onUsed: devices.look(!devices.looking)
    }
}
