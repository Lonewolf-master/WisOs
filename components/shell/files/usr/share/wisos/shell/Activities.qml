// What goes on right now, from any program, for the Island. A program names its
// activity and says how far it is. Only text and a number: no pictures, no links,
// no commands. One that is silent for two minutes is taken away: it may have crashed.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import org.kde.notificationmanager as Kde

Singleton {
    id: activities

    readonly property int most: 4
    readonly property int silence: 120000
    property var told: []
    // KDE's programs report copying and the like in their own way.
    readonly property int work: jobs.activeJobsCount > 0 ? Math.max(0, Math.min(100, jobs.jobsPercentage)) : -1
    readonly property string workName: work >= 0 ? jobs.data(jobs.index(0, 0), Kde.Notifications.SummaryRole) || qsTr("Working") : ""
    readonly property var all: work < 0 ? told : [
        {
            name: "kde",
            title: workName,
            detail: "",
            percent: work
        },
        ...told
    ]
    // Shows for some seconds, then goes by itself.
    property string brief: ""
    // What the closed Island says: news, then work, then the timer that ends first.
    readonly property string news: brief || (all.length > 1 ? qsTr("%1 activities").arg(all.length) : all[0]?.title) || Alarms.soon

    function show(name: string, title: string, detail: string, percent: int): void {
        const words = text => text.replace(/\s+/g, " ").trim().slice(0, 80);
        if (!name || !words(title))
            return;
        const one = {
            name: name.slice(0, 80),
            title: words(title),
            detail: words(detail),
            percent: percent < 0 || percent > 100 ? -1 : percent,
            seen: Date.now()
        };
        const place = told.findIndex(other => other.name === one.name);
        if (place >= 0)
            told = told.map((other, i) => i === place ? one : other);
        else if (told.length < most)
            told = [...told, one];
    }

    function end(name: string): void {
        told = told.filter(one => one.name !== name);
    }

    function tell(text: string): void {
        brief = text;
        gone.restart();
    }

    Kde.Notifications {
        id: jobs

        // Jobs only after "no notifications" is settled, or KDE's part takes the
        // place where programs send their messages, and ours gets none.
        showNotifications: false
        Component.onCompleted: showJobs = true
        showExpired: false
        showDismissed: true
        groupMode: Kde.Notifications.GroupDisabled
    }

    Timer {
        id: gone

        interval: 5000
        onTriggered: activities.brief = ""
    }

    Timer {
        interval: 10000
        repeat: true
        running: activities.told.length > 0
        onTriggered: activities.told = activities.told.filter(one => Date.now() - one.seen < activities.silence)
    }

    Connections {
        function onOnBatteryChanged(): void {
            const battery = UPower.displayDevice;
            if (!battery?.isLaptopBattery)
                return;
            const level = Math.round(battery.percentage * 100);
            // Plugged in is shown beside the time; see Charging.
            if (UPower.onBattery)
                activities.tell(qsTr("On battery, %1 %").arg(level));
        }

        target: UPower
    }

    IpcHandler {
        target: "activities"

        // Not "show" or "list": quickshell's own command would take those words.
        function put(name: string, title: string, detail: string, percent: int): void {
            activities.show(name, title, detail, percent);
        }

        function end(name: string): void {
            activities.end(name);
        }

        function titles(): string {
            return activities.all.map(one => `${one.name}\t${one.percent}\t${one.title}`).join("\n");
        }
    }
}
