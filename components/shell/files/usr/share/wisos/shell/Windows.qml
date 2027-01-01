// The open windows and the programs that always have a place. For every design.
pragma Singleton

import QtQuick
import Quickshell
import org.kde.taskmanager as TaskManager

Singleton {
    readonly property alias all: tasks

    // Brings it to the front, starts it, or puts it away when it is in front.
    function use(index: int, active: bool): void {
        const place = tasks.makeModelIndex(index);
        if (active)
            tasks.requestToggleMinimized(place);
        else
            tasks.requestActivate(place);
    }

    function another(index: int): void {
        tasks.requestNewInstance(tasks.makeModelIndex(index));
    }

    TaskManager.TasksModel {
        id: tasks

        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        launcherList: ["applications:org.kde.dolphin.desktop", "applications:chromium.desktop", "applications:org.kde.discover.desktop", "applications:systemsettings.desktop"]
    }
}
