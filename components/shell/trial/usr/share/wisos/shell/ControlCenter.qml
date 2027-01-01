import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Wayland

PanelWindow {
    id: center

    readonly property var wifi: Networking.devices.values.find(one => one.type === DeviceType.Wifi) ?? null
    readonly property var bluetooth: Bluetooth.defaultAdapter

    function run(words): void {
        visible = false;
        Quickshell.execDetached(words);
    }

    visible: false
    onVisibleChanged: if (visible)
        Light.refresh()
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "wisos-control"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    MouseArea {
        anchors.fill: parent
        focus: true
        onClicked: center.visible = false
        Keys.onEscapePressed: center.visible = false
    }

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 40
        anchors.rightMargin: 10
        width: 340
        height: 416
        radius: Theme.radius
        color: Theme.dark ? "#f0141821" : "#f0f4f6fb"
        border.color: Theme.edge
        border.width: 1

        // Clicks beside a switch do not close it.
        MouseArea {
            anchors.fill: parent
        }

        Grid {
            x: 16
            y: 16
            columns: 2
            spacing: 10

            ControlTile {
                name: qsTr("Wi-Fi")
                there: center.wifi !== null && Networking.wifiHardwareEnabled
                on: Networking.wifiEnabled
                detail: center.wifi?.connected ? qsTr("Connected") : ""
                onUsed: Networking.wifiEnabled = !Networking.wifiEnabled
            }

            ControlTile {
                name: qsTr("Bluetooth")
                there: center.bluetooth !== null
                on: center.bluetooth?.enabled ?? false
                detail: center.bluetooth?.devices.values.find(one => one.connected)?.name ?? ""
                onUsed: center.bluetooth.enabled = !center.bluetooth.enabled
            }

            ControlTile {
                name: qsTr("Save power")
                on: PowerProfiles.profile === PowerProfile.PowerSaver
                onUsed: PowerProfiles.profile = on ? PowerProfile.Balanced : PowerProfile.PowerSaver
            }

            ControlTile {
                name: qsTr("Mute")
                there: Sound.there
                on: Sound.muted
                onUsed: Sound.toggleMute()
            }

            ControlTile {
                name: qsTr("Night light")
                there: Light.nightThere
                on: Light.night
                detail: Light.day ? qsTr("In the evening") : ""
                onUsed: Light.toggleNight()
            }

            ControlTile {
                name: qsTr("Do Not Disturb")
                on: Notices.quiet
                onUsed: Notices.quiet = !Notices.quiet
            }
        }

        LevelSlider {
            x: 16
            y: 234
            text: Sound.text
            there: Sound.there
            level: Sound.volume
            onMoved: to => Sound.set(to)
        }

        LevelSlider {
            x: 16
            y: 290
            text: Light.text
            there: Light.there
            level: Light.level
            onMoved: to => Light.set(to)
        }

        Row {
            x: 16
            y: 352
            spacing: 10

            IslandButton {
                width: 96
                text: qsTr("Settings")
                onUsed: center.run(["kstart", "--application", "systemsettings"])
            }

            IslandButton {
                width: 96
                text: qsTr("Lock")
                onUsed: center.run(["loginctl", "lock-session"])
            }

            IslandButton {
                width: 96
                text: qsTr("Power")
                onUsed: center.run(["busctl", "--user", "call", "org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt", "promptAll"])
            }
        }
    }

    IpcHandler {
        target: "control"

        function toggle(): void {
            center.visible = !center.visible;
        }
    }
}
