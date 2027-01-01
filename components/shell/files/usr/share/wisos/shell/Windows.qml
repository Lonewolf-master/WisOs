// The open windows and the programs that always have a place. For every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import org.kde.taskmanager as TaskManager

Singleton {
    id: windows

    readonly property alias all: tasks
    property bool ready: false
    property var away: []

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

    // What can be done with one program: its own actions, its windows, its place.
    function about(index: int): var {
        const role = TaskManager.AbstractTasksModel;
        const place = tasks.makeModelIndex(index);
        const open = !tasks.data(place, role.IsLauncher);
        const count = tasks.rowCount(place);
        const places = !open ? [] : count ? Array.from({
            length: count
        }, (_, child) => tasks.makeModelIndex(index, child)) : [place];
        const link = tasks.data(place, role.LauncherUrlWithoutIcon);
        return {
            name: tasks.data(place, role.AppName) || tasks.data(place, Qt.DisplayRole) || "",
            open,
            link,
            kept: tasks.launcherPosition(link) >= 0,
            windows: places.map(one => ({
                        // A window is known by this, as its place in the list can change.
                        id: String(tasks.data(one, role.WinIdList)),
                        // "Home — Dolphin": the program is known already, and by another name.
                        title: String(tasks.data(one, Qt.DisplayRole) || "").replace(/ [—–] [^—–]+$/, ""),
                        closable: tasks.data(one, role.IsClosable) === true
                    })),
            // KDE says "chromium.desktop", Quickshell knows it as "chromium".
            actions: [...(DesktopEntries.byId(String(tasks.data(place, role.AppId) ?? "").replace(/\.desktop$/, ""))?.actions ?? [])]
        };
    }

    function find(id: string): var {
        const role = TaskManager.AbstractTasksModel.WinIdList;
        for (let row = 0; row < tasks.count; row++) {
            const place = tasks.makeModelIndex(row);
            const count = tasks.rowCount(place);
            for (let child = count ? 0 : -1; child < count; child++) {
                const one = tasks.makeModelIndex(row, child);
                if (String(tasks.data(one, role)) === id)
                    return one;
            }
        }
        return null;
    }

    // The windows that can be seen, the lowest first.
    function shown(): var {
        const role = TaskManager.AbstractTasksModel;
        const found = [];
        for (let row = 0; row < tasks.count; row++) {
            const place = tasks.makeModelIndex(row);
            const count = tasks.rowCount(place);
            for (let child = count ? 0 : -1; child < count; child++) {
                const one = tasks.makeModelIndex(row, child);
                if (tasks.data(one, role.IsWindow) && !tasks.data(one, role.IsMinimized) && tasks.data(one, role.IsMinimizable))
                    found.push({
                        id: String(tasks.data(one, role.WinIdList)),
                        height: tasks.data(one, role.StackingOrder) ?? 0
                    });
            }
        }
        return found.sort((a, b) => a.height - b.height).map(one => one.id);
    }

    // KWin has "show desktop" for this, but ends it as soon as anything else opens.
    function putAway(): void {
        const ids = shown();
        away = [...away, ...ids];
        for (const id of ids)
            tasks.requestToggleMinimized(find(id));
    }

    // Only those that were put away, and in the same order, so the same one is in front.
    function bringBack(): void {
        const ids = away;
        away = [];
        for (const id of ids) {
            const one = find(id);
            if (one && tasks.data(one, TaskManager.AbstractTasksModel.IsMinimized))
                tasks.requestToggleMinimized(one);
        }
    }

    function show(id: string): void {
        const one = find(id);
        if (one)
            tasks.requestActivate(one);
    }

    // The program is asked, so it can still say that something is not saved.
    function close(ids: var): void {
        for (const id of ids) {
            const one = find(id);
            if (one)
                tasks.requestClose(one);
        }
    }

    function keep(link: var, on: bool): void {
        if (on)
            tasks.requestAddLauncher(link);
        else
            tasks.requestRemoveLauncher(link);
    }

    Component.onCompleted: {
        try {
            const mine = JSON.parse(saved.text());
            if (Array.isArray(mine))
                tasks.launcherList = mine.filter(one => typeof one === "string");
        } catch (error) {
            // Nothing chosen yet: the four below stay.
        }
        ready = true;
    }

    FileView {
        id: saved

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/wisos-dock.json`
        blockLoading: true
        printErrors: false
    }

    TaskManager.TasksModel {
        id: tasks

        groupMode: TaskManager.TasksModel.GroupApplications
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        launcherList: ["applications:org.kde.dolphin.desktop", "applications:chromium.desktop", "applications:org.kde.discover.desktop", "applications:systemsettings.desktop"]
        onLauncherListChanged: if (windows.ready)
            saved.setText(JSON.stringify(launcherList) + "\n")
    }
}
