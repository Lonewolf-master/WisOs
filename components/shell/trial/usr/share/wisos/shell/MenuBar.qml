import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import org.kde.taskmanager as TaskManager

PanelWindow {
    id: bar

    signal markClicked

    readonly property var sound: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var battery: UPower.displayDevice

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 32
    color: Theme.glass
    WlrLayershell.namespace: "wisos-menu-bar"
    WlrLayershell.layer: WlrLayer.Top

    TaskManager.TasksModel {
        id: tasks

        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        // Placeholder until the founder's three-slash mark arrives.
        Text {
            text: "WisOs"
            color: Theme.accent
            font.pixelSize: 13
            font.bold: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("All programs")
            Accessible.onPressAction: bar.markClicked()

            MouseArea {
                anchors.fill: parent
                anchors.margins: -8
                onClicked: bar.markClicked()
            }
        }

        Text {
            text: tasks.activeTask.valid ? tasks.data(tasks.activeTask, TaskManager.AbstractTasksModel.AppName) || "" : ""
            color: Theme.text
            font.pixelSize: 13
            Accessible.role: Accessible.StaticText
            Accessible.name: qsTr("Program in use: %1").arg(text)
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        Text {
            visible: bar.sound !== null
            text: !bar.sound ? "" : bar.sound.muted ? qsTr("Muted") : qsTr("Sound %1 %").arg(Math.round(bar.sound.volume * 100))
            color: Theme.text
            font.pixelSize: 13
        }

        Text {
            visible: bar.battery?.isLaptopBattery ?? false
            text: qsTr("Battery %1 %").arg(Math.round((bar.battery?.percentage ?? 0) * 100))
            color: Theme.text
            font.pixelSize: 13
        }

        Text {
            text: clock.date.toLocaleDateString(Qt.locale(), Locale.ShortFormat) + "  " + clock.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
            color: Theme.text
            font.pixelSize: 13
        }
    }
}
