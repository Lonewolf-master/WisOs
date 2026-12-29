// The island: a small pill that grows when something is happening.
// It only shows what KDE already knows: the current music player and running
// copy or download jobs. No network, no commands, no saved history.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.notificationmanager as NotificationManager

PlasmoidItem {
    id: root

    readonly property var player: media.currentPlayer
    readonly property int playback: player?.playbackStatus ?? 0
    readonly property bool playing: playback === Mpris.PlaybackStatus.Playing
    readonly property bool hasMedia: playing || playback === Mpris.PlaybackStatus.Paused
    readonly property bool hasJobs: jobs.activeJobsCount > 0
    readonly property int percent: Math.max(0, Math.min(100, jobs.jobsPercentage))
    readonly property bool active: hasJobs || hasMedia
    readonly property string title: {
        if (hasJobs) {
            return jobs.activeJobsCount === 1 ? i18n("Working") : i18n("%1 tasks", jobs.activeJobsCount);
        }
        if (hasMedia) {
            return player?.track || player?.identity || "";
        }
        return "";
    }

    function togglePlay() {
        if (hasMedia) {
            player.PlayPause();
        }
    }

    property alias jobsModel: jobs

    Mpris.Mpris2Model {
        id: media
    }

    NotificationManager.Notifications {
        id: jobs
        showNotifications: false
        showJobs: true
        showExpired: false
        showDismissed: true
        groupMode: NotificationManager.Notifications.GroupDisabled
    }

    Plasmoid.status: active || Plasmoid.configuration.alwaysVisible
        ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    toolTipMainText: active ? title : i18n("Island")
    toolTipSubText: hasJobs ? i18n("%1% done", percent)
        : hasMedia ? (player?.artist ?? "") : i18n("Music and copy progress show up here")

    preferredRepresentation: compactRepresentation
    compactRepresentation: Pill { island: root }
    fullRepresentation: Details { island: root }
}
