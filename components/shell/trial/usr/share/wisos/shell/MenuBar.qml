import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Wayland
import org.kde.taskmanager as TaskManager

PanelWindow {
    id: bar

    signal markClicked
    signal searchClicked
    signal stateClicked
    signal noticesClicked

    readonly property var battery: UPower.displayDevice

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: 32
    color: "transparent"
    WlrLayershell.namespace: "wisos-menu-bar"
    WlrLayershell.layer: WlrLayer.Top

    // All windows and desktops at once. KWin draws it; here is only the way to it.
    function overview(): void {
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.kglobalaccel", "/component/kwin", "org.kde.kglobalaccel.Component", "invokeShortcut", "s", "Overview"]);
    }

    TaskManager.VirtualDesktopInfo {
        id: desktops
    }

    TaskManager.TasksModel {
        id: tasks

        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    // Not the window's own colour: without a graphics card that one turns dark.
    Rectangle {
        anchors.fill: parent
        color: Theme.glass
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
            text: qsTr("Search")
            color: Theme.text
            font.pixelSize: 13
            Accessible.role: Accessible.Button
            Accessible.name: text
            Accessible.onPressAction: bar.searchClicked()

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onClicked: bar.searchClicked()
            }
        }

        Text {
            // With several desktops it also says which one this is.
            text: desktops.numberOfDesktops > 1 ? qsTr("Workspace %1 of %2").arg(desktops.desktopIds.indexOf(desktops.currentDesktop) + 1).arg(desktops.numberOfDesktops) : qsTr("Workspaces")
            color: Theme.text
            font.pixelSize: 13
            Accessible.role: Accessible.Button
            Accessible.name: text
            Accessible.onPressAction: bar.overview()

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onClicked: bar.overview()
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

    Tray {
        window: bar
        anchors.right: messages.left
        anchors.rightMargin: 24
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        id: messages

        anchors.right: state.left
        anchors.rightMargin: 24
        anchors.verticalCenter: parent.verticalCenter
        text: (Notices.quiet ? qsTr("Quiet") + "  " : "") + (Notices.all.length ? qsTr("Messages: %1").arg(Notices.all.length) : qsTr("No messages"))
        color: Theme.text
        font.pixelSize: 13
        Accessible.role: Accessible.Button
        Accessible.name: text
        Accessible.onPressAction: bar.noticesClicked()

        MouseArea {
            anchors.fill: parent
            anchors.margins: -8
            onClicked: bar.noticesClicked()
        }
    }

    MouseArea {
        anchors.fill: state
        anchors.margins: -8
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Control Center")
        Accessible.onPressAction: bar.stateClicked()
        onClicked: bar.stateClicked()
    }

    Row {
        id: state

        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        Text {
            text: Sound.text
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
