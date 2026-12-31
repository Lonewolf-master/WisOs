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
        height: 292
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
                onUsed: Sound.audio.muted = !Sound.muted
            }
        }

        Text {
            x: 16
            y: 162
            text: Sound.text
            color: Theme.text
            font.pixelSize: 12
        }

        Item {
            id: slider

            x: 16
            y: 180
            width: 308
            height: 28
            opacity: Sound.there ? 1 : 0.4
            Accessible.role: Accessible.Slider
            Accessible.name: Sound.text
            Accessible.onIncreaseAction: Sound.set(Sound.volume + 0.05)
            Accessible.onDecreaseAction: Sound.set(Sound.volume - 0.05)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 8
                radius: 4
                color: Theme.dark ? "#3a4150" : "#d4d9e4"

                Rectangle {
                    width: parent.width * Math.min(1, Sound.volume)
                    height: parent.height
                    radius: 4
                    color: Theme.accent
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: Sound.there
                onPressed: mouse => Sound.set(mouse.x / width)
                onPositionChanged: mouse => Sound.set(mouse.x / width)
            }
        }

        Row {
            x: 16
            y: 228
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
