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
        source: "file:///usr/share/wallpapers/WisOs/contents/images/2560x1440.png"
        // Not larger in memory than the screen needs.
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    DesktopIcons {
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: Theme.line + 30
        anchors.leftMargin: 12
    }
}
