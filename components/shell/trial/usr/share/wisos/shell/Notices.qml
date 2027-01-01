// The messages of programs, for every part of the shell.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: notices

    property bool quiet: false
    readonly property var all: [...server.trackedNotifications.values].reverse()
    // Those that show by themselves at the moment.
    property var fresh: []

    function hide(one): void {
        fresh = fresh.filter(other => other !== one);
    }

    function clear(): void {
        for (const one of all)
            one.dismiss();
    }

    NotificationServer {
        id: server

        // Plain text only: a message must not bring links or pictures from outside.
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        actionsSupported: true
        onNotification: one => {
            one.tracked = true;
            one.closed.connect(() => notices.hide(one));
            if (!notices.quiet || one.urgency === NotificationUrgency.Critical)
                notices.fresh = [one, ...notices.fresh].slice(0, 3);
        }
    }
}
