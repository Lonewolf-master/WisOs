// The island: a small pill that grows when something is happening. It floats at
// the top middle of the screen, or sits in a menu bar that is already there.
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
    readonly property bool floating: Plasmoid.configuration.floating
    readonly property rect screenArea: Plasmoid.containment.screenGeometry
    readonly property string title: {
        if (hasJobs) {
            if (jobs.activeJobsCount > 1) {
                return i18n("%1 tasks", jobs.activeJobsCount);
            }
            // Reading "percent" makes this run again whenever the task changes.
            const name = percent >= 0 ? jobs.data(jobs.index(0, 0), NotificationManager.Notifications.SummaryRole) : "";
            return name || i18n("Working");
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

    Plasmoid.status: !floating && (active || Plasmoid.configuration.alwaysVisible)
        ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    toolTipMainText: active ? title : i18n("Island")
    toolTipSubText: hasJobs ? i18n("%1% done", percent)
        : hasMedia ? (player?.artist ?? "") : i18n("Music and copy progress show up here")

    preferredRepresentation: compactRepresentation
    compactRepresentation: Pill {
        island: root
        shown: !root.floating && (root.active || Plasmoid.configuration.alwaysVisible)
        onDetailsRequested: root.expanded = !root.expanded
    }
    fullRepresentation: Details { island: root }

    FloatingIsland { island: root }
}
