// The pill in the panel. On a side panel there is only room for the icon.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

MouseArea {
    id: pill
    required property var island

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool idle: !island.active
    readonly property bool shown: !idle || Plasmoid.configuration.alwaysVisible
    readonly property real thickness: vertical ? width : height
    property real wanted: !shown ? 0
        : vertical ? thickness
        : idle ? thickness * 3
        : content.implicitWidth + thickness

    Layout.minimumWidth: vertical ? 0 : wanted
    Layout.preferredWidth: vertical ? -1 : wanted
    Layout.maximumWidth: vertical ? Infinity : wanted
    Layout.minimumHeight: vertical ? wanted : 0
    Layout.preferredHeight: vertical ? wanted : -1
    Layout.maximumHeight: vertical ? wanted : Infinity

    Behavior on wanted {
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }

    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            island.togglePlay();
        } else {
            island.expanded = !island.expanded;
        }
    }
    Accessible.role: Accessible.Button
    Accessible.name: island.toolTipMainText + " " + island.toolTipSubText

    Rectangle {
        anchors.fill: parent
        anchors.margins: Math.round(pill.thickness * 0.08)
        visible: pill.shown
        radius: Math.min(width, height) / 2
        color: "black"
        clip: true

        RowLayout {
            id: content
            anchors.centerIn: parent
            visible: !pill.idle
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Math.round(pill.thickness * 0.6)
                Layout.preferredHeight: Layout.preferredWidth
                color: "white"
                isMask: true
                source: pill.island.hasJobs ? "folder-download-symbolic"
                    : pill.island.playing ? "media-playback-start-symbolic" : "media-playback-pause-symbolic"
            }
            Text {
                visible: !pill.vertical
                Layout.maximumWidth: Kirigami.Units.gridUnit * 12
                text: pill.island.title
                textFormat: Text.PlainText
                color: "white"
                elide: Text.ElideRight
                font.pixelSize: Math.max(9, Math.round(pill.thickness * 0.42))
            }
            Rectangle {
                visible: !pill.vertical && pill.island.hasJobs
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                Layout.preferredHeight: 4
                radius: 2
                color: "#555555"
                Rectangle {
                    width: parent.width * pill.island.percent / 100
                    height: parent.height
                    radius: 2
                    color: "#34c759"
                }
            }
        }
    }
}
