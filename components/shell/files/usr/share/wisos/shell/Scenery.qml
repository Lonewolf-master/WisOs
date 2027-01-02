import QtQuick
import Quickshell
import Quickshell.Wayland

// A lake between mountains at this hour, or the user's own picture in the light of this hour.
PanelWindow {
    id: scenery

    // The day is 144 finished pictures, one for each ten minutes: nothing is worked out here.
    readonly property string moment: `/usr/share/wisos/scenes/lake/${String(Math.floor(Theme.hour * 6) % 144).padStart(3, "0")}.webp`
    readonly property bool own: Picture.wanted !== "" && Picture.wanted !== Picture.broken
    readonly property string wanted: "file://" + (own ? Picture.wanted : moment)
    property bool second: false

    onWantedChanged: {
        const next = second ? one : two;
        next.source = wanted;
    }
    Component.onCompleted: one.source = wanted

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "#31506e"
    WlrLayershell.namespace: "wisos-wallpaper"
    WlrLayershell.layer: WlrLayer.Background

    component Moment: Image {
        anchors.fill: parent
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    Moment {
        id: one

        onStatusChanged: {
            if (status === Image.Ready)
                scenery.second = false;
            if (status === Image.Error && scenery.own)
                Picture.broken = Picture.wanted;
        }
    }

    Moment {
        id: two

        opacity: scenery.second ? 1 : 0
        onStatusChanged: {
            if (status === Image.Ready)
                scenery.second = true;
            if (status === Image.Error && scenery.own)
                Picture.broken = Picture.wanted;
        }

        // Slow enough that nobody sees it happen; then the old one leaves the memory.
        Behavior on opacity {
            SequentialAnimation {
                NumberAnimation {
                    duration: Theme.strong ? 8000 : 0
                }
                ScriptAction {
                    script: (scenery.second ? one : two).source = ""
                }
            }
        }
    }

    // The light of the hour on a picture that has none of its own.
    Rectangle {
        anchors.fill: parent
        visible: scenery.own
        color: Theme.sunUp ? Qt.rgba(1, 0.62, 0.25, 0.16 * Theme.low) : Qt.rgba(0.02, 0.05, 0.16, 0.45)
    }

    DesktopIcons {
        anchors.fill: parent
        visible: !Desk.still
        anchors.topMargin: 56
        anchors.bottomMargin: 100
        anchors.leftMargin: Desk.stage ? 136 : 12
    }

    WidgetDesk {
        anchors.fill: parent
        visible: !Desk.still
        // The tab at the side keeps its place.
        anchors.rightMargin: Desk.side ? 66 : 0
        anchors.bottomMargin: 100
    }
}
