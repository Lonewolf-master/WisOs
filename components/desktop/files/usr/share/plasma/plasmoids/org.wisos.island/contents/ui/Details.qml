// Opens when the pill is clicked: music controls and a list of running tasks.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: details
    required property var island

    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    Layout.preferredHeight: implicitHeight
    spacing: Kirigami.Units.largeSpacing

    PlasmaComponents.Label {
        visible: !details.island.active
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: i18n("Nothing is happening. Music and copy progress show up here.")
    }

    RowLayout {
        visible: details.island.hasMedia
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            PlasmaComponents.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
                font.bold: true
                text: details.island.player?.track || details.island.player?.identity || ""
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
                opacity: 0.7
                text: details.island.player?.artist ?? ""
            }
        }
        PlasmaComponents.ToolButton {
            icon.name: "media-skip-backward"
            enabled: details.island.player?.canGoPrevious ?? false
            Accessible.name: i18n("Previous")
            onClicked: details.island.player.Previous()
        }
        PlasmaComponents.ToolButton {
            icon.name: details.island.playing ? "media-playback-pause" : "media-playback-start"
            Accessible.name: details.island.playing ? i18n("Pause") : i18n("Play")
            onClicked: details.island.togglePlay()
        }
        PlasmaComponents.ToolButton {
            icon.name: "media-skip-forward"
            enabled: details.island.player?.canGoNext ?? false
            Accessible.name: i18n("Next")
            onClicked: details.island.player.Next()
        }
    }

    Repeater {
        model: details.island.jobsModel
        delegate: ColumnLayout {
            id: job
            required property var model
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            PlasmaComponents.Label {
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
                text: job.model.summary || job.model.applicationName || i18n("Task")
            }
            PlasmaComponents.ProgressBar {
                Layout.fillWidth: true
                from: 0
                to: 100
                value: job.model.percentage ?? 0
            }
        }
    }
}
