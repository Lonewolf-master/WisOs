import QtQuick
import Quickshell
import Quickshell.Wayland

// Only the time, and rings that run once over the water. Any key or click ends it.
// This is not a lock: the screen lock comes at its usual time.
PanelWindow {
    id: still

    signal done

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "wisos-still"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Repeater {
        model: Theme.strong ? 3 : 0

        Rectangle {
            id: ring

            required property int index

            anchors.horizontalCenter: parent.horizontalCenter
            y: still.height * 0.8 - height / 2
            width: 20
            height: width * 0.22
            radius: height / 2
            color: "transparent"
            border.color: "white"
            border.width: 2
            opacity: 0

            SequentialAnimation {
                running: true

                PauseAnimation {
                    duration: 500 + ring.index * 600
                }
                ParallelAnimation {
                    NumberAnimation {
                        target: ring
                        property: "width"
                        to: still.width * 0.7
                        duration: 4200
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: ring
                        property: "opacity"
                        from: 0.5
                        to: 0
                        duration: 4200
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        // Shift and its like alone are no wish to go on: they also take a picture of the screen.
        Keys.onPressed: event => {
            if (![Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta].includes(event.key))
                still.done();
        }

        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -parent.height * 0.1
            opacity: 0

            NumberAnimation on opacity {
                to: 1
                duration: Theme.strong ? 1200 : 0
            }

            Words {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                color: "white"
                style: Text.Outline
                styleColor: "#30000000"
                font.pixelSize: Math.min(190, still.width * 0.13)
                font.weight: Font.DemiBold
            }

            Words {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.date.toLocaleDateString(Qt.locale(), Locale.LongFormat)
                color: "white"
                style: Text.Outline
                styleColor: "#30000000"
                font.pixelSize: 22
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: still.done()
        }
    }
}
