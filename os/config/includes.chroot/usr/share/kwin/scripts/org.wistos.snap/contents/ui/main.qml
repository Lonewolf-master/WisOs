// Snap layouts: Meta+Z shows small pictures of the screen. Click a place in one
// and the window in use goes there. Click elsewhere, or Meta+Z again, to close.
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.kwin
import "layouts.js" as Layouts

Item {
    id: root

    property var target: null
    property rect area

    function toggle() {
        if (picker.visible) {
            close();
            return;
        }
        const window = Workspace.activeWindow;
        if (!window || !window.normalWindow || !window.moveable || !window.resizeable || window.fullScreen)
            return;

        target = window;
        area = Workspace.clientArea(KWin.MaximizeArea, window);
        picker.visible = true;
    }

    function close() {
        picker.visible = false;
        target = null;
    }

    function snap(zone) {
        const window = target;
        const place = Layouts.place(zone, area);
        close();
        if (!window)
            return;

        window.setMaximize(false, false);
        window.frameGeometry = Qt.rect(place.x, place.y, place.width, place.height);
        Workspace.activeWindow = window;
    }

    ShortcutHandler {
        name: "WistOS Snap Layouts"
        text: "Choose a place for the window"
        sequence: "Meta+Z"
        onActivated: root.toggle()
    }

    Connections {
        function onWindowRemoved(window) {
            if (window === root.target)
                root.close();
        }

        target: Workspace
    }

    Window {
        id: picker

        visible: false
        color: "transparent"
        flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
        x: root.area.x
        y: root.area.y
        width: root.area.width
        height: root.area.height

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Kirigami.Units.gridUnit * 3
            width: choices.width + Kirigami.Units.gridUnit * 2
            height: choices.height + Kirigami.Units.gridUnit * 2
            radius: Kirigami.Units.gridUnit / 2
            color: Kirigami.Theme.backgroundColor
            border.color: Kirigami.Theme.disabledTextColor

            Grid {
                id: choices

                anchors.centerIn: parent
                columns: 3
                spacing: Kirigami.Units.gridUnit

                Repeater {
                    model: Layouts.all

                    Item {
                        id: layout

                        required property var modelData

                        width: Kirigami.Units.gridUnit * 8
                        height: width * 9 / 16

                        Repeater {
                            model: layout.modelData

                            Rectangle {
                                id: zone

                                required property var modelData

                                x: layout.width * modelData[0] / 12 + 2
                                y: layout.height * modelData[1] / 12 + 2
                                width: layout.width * modelData[2] / 12 - 4
                                height: layout.height * modelData[3] / 12 - 4
                                radius: 4
                                color: mouse.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.alternateBackgroundColor
                                border.color: Kirigami.Theme.disabledTextColor

                                MouseArea {
                                    id: mouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.snap(zone.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
