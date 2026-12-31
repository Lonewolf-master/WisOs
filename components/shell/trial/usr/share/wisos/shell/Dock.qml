import QtQuick
import Quickshell
import Quickshell.Wayland
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PanelWindow {
    id: dock

    readonly property int icon: 48
    readonly property int gap: 10
    readonly property real grown: 1.25
    // Place of the mouse along the dock, or -1.
    property real mouse: -1

    anchors.bottom: true
    margins.bottom: 8
    implicitWidth: Math.max(1, row.width + 2 * gap + icon)
    // Room above the glass for grown icons and names.
    implicitHeight: icon * 2 + 2 * gap
    exclusiveZone: icon + 2 * gap
    color: "transparent"
    WlrLayershell.namespace: "wisos-dock"
    WlrLayershell.layer: WlrLayer.Top
    // Only the glass takes clicks, not the empty room above it.
    mask: Region {
        item: glass
    }

    TaskManager.TasksModel {
        id: tasks

        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        launcherList: ["applications:org.kde.dolphin.desktop", "applications:chromium.desktop", "applications:org.kde.discover.desktop", "applications:systemsettings.desktop"]
    }

    Rectangle {
        id: glass

        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: row.width + 2 * dock.gap
        height: dock.icon + 2 * dock.gap
        radius: Theme.radius
        color: Theme.glass
        border.color: Theme.edge
        border.width: 1

        HoverHandler {
            onPointChanged: dock.mouse = hovered ? point.position.x - dock.gap : -1
            onHoveredChanged: if (!hovered)
                dock.mouse = -1
        }

        Row {
            id: row

            anchors.centerIn: parent
            spacing: dock.gap

            Repeater {
                model: tasks

                Item {
                    id: task

                    required property int index
                    required property var model
                    readonly property bool open: model.IsLauncher !== true
                    readonly property bool active: model.IsActive === true
                    readonly property int windows: Math.max(open ? 1 : 0, model.ChildCount || 0)
                    // 1 under the mouse, 0 from two icons away on.
                    readonly property real near: dock.mouse < 0 ? 0 : Math.max(0, 1 - Math.abs(dock.mouse - x - width / 2) / (2 * (dock.icon + dock.gap)))

                    function use(): void {
                        const place = tasks.makeModelIndex(index);
                        if (active)
                            tasks.requestToggleMinimized(place);
                        else
                            tasks.requestActivate(place);
                    }

                    width: dock.icon
                    height: dock.icon
                    Accessible.role: Accessible.Button
                    Accessible.name: model.AppName || model.display || ""
                    Accessible.description: active ? qsTr("in use") : open ? qsTr("open") : ""
                    Accessible.onPressAction: use()

                    Kirigami.Icon {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: dock.icon
                        height: dock.icon
                        source: task.model.decoration
                        transformOrigin: Item.Bottom
                        scale: (Theme.moves ? 1 + (dock.grown - 1) * task.near : 1) * (click.pressed ? 0.92 : 1)

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.quick
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Row {
                        anchors.top: parent.bottom
                        anchors.topMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 3

                        Repeater {
                            model: Math.min(2, task.windows)

                            Rectangle {
                                width: task.active && task.windows === 1 ? 14 : 5
                                height: 4
                                radius: 2
                                color: task.active ? Theme.accent : Theme.text
                            }
                        }
                    }

                    Rectangle {
                        visible: click.containsMouse
                        anchors.bottom: parent.top
                        anchors.bottomMargin: dock.icon * (dock.grown - 1) + 4
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: name.implicitWidth + 16
                        height: name.implicitHeight + 6
                        radius: height / 2
                        color: Theme.glass

                        Text {
                            id: name

                            anchors.centerIn: parent
                            text: task.Accessible.name
                            color: Theme.text
                            font.pixelSize: 12
                        }
                    }

                    MouseArea {
                        id: click

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton)
                                tasks.requestNewInstance(tasks.makeModelIndex(task.index));
                            else
                                task.use();
                        }
                    }
                }
            }
        }
    }
}
