// The messages of programs, for every part of the shell.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: notices

    property bool quiet: false
    // When the quiet ends by itself, in milliseconds since 1970. 0: when the user says so.
    property real until: 0
    property real since: 0

    onQuietChanged: if (!quiet) {
        until = 0;
        Activities.end("focus");
    }

    function focus(end: real): void {
        since = Date.now();
        until = end;
        quiet = true;
        tick();
    }

    function tick(): void {
        const now = Date.now();
        if (now >= until) {
            quiet = false;
            Activities.tell(qsTr("Focus is over"));
            return;
        }
        const left = Math.ceil((until - now) / 60000);
        const when = new Date(until).toLocaleTimeString(Qt.locale(), Locale.ShortFormat);
        Activities.show("focus", left <= 90 ? qsTr("Focus: %1 min").arg(left) : qsTr("Focus until %1").arg(when), "", Math.round(100 * (now - since) / (until - since)));
    }

    // Looks at the clock instead of counting, so it is right after sleep, too.
    Timer {
        interval: 15000
        repeat: true
        running: notices.until > 0
        onTriggered: notices.tick()
    }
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
            const how = Senders.how(one.appName);
            Senders.meet(one.appName);
            // Without this the server lets go of it at once, and nobody sees it.
            if (how === "none")
                return;
            one.tracked = true;
            one.closed.connect(() => notices.hide(one));
            if ((!notices.quiet && how === "show") || one.urgency === NotificationUrgency.Critical)
                notices.fresh = [one, ...notices.fresh].slice(0, 3);
        }
    }
}
