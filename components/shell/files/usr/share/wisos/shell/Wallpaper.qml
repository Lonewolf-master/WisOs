import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "#0b2f3a"
    WlrLayershell.namespace: "wisos-wallpaper"
    WlrLayershell.layer: WlrLayer.Background

    Image {
        anchors.fill: parent
        source: "file://" + Picture.now
        onStatusChanged: if (status === Image.Error)
            Picture.broken = Picture.wanted
        // Not larger in memory than the screen needs.
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
    }

    DesktopIcons {
        anchors.fill: parent
        visible: !Desk.still
        anchors.topMargin: Desk.islandOnTop ? 62 : Desk.bar ? 42 : 12
        anchors.bottomMargin: Theme.line + 30
        anchors.leftMargin: Desk.stage ? 136 : 12
    }

    WidgetDesk {
        anchors.fill: parent
        visible: !Desk.still
        // The tab at the side keeps its place.
        anchors.rightMargin: Desk.side ? 66 : 0
        anchors.bottomMargin: Theme.line + 20
    }
}
