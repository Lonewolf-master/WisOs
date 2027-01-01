// The open windows and the programs that always have a place. For every design.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import org.kde.taskmanager as TaskManager
import "desk.js" as Rules

Singleton {
    id: windows

    readonly property alias all: tasks
    property bool ready: false
    property var away: []
    // The window in front. While one of our own panels has the keyboard, it stays the same.
    property var front: null
    // The stage: which windows belong together, and the groups that wait at the side.
    property var groups: []
    property var aside: []
    property var sent: []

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
            name: called(tasks.data(place, role.AppName), tasks.data(place, Qt.DisplayRole)),
            open,
            link,
            kept: tasks.launcherPosition(link) >= 0,
            windows: places.map(one => ({
                        // A window is known by this, as its place in the list can change.
                        id: String(tasks.data(one, role.WinIdList)),
                        title: clean(tasks.data(one, Qt.DisplayRole)),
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

    // All windows with what is asked about each.
    function each(tell: var): var {
        const role = TaskManager.AbstractTasksModel;
        const found = [];
        for (let row = 0; row < tasks.count; row++) {
            const place = tasks.makeModelIndex(row);
            const count = tasks.rowCount(place);
            for (let child = count ? 0 : -1; child < count; child++) {
                const one = tasks.makeModelIndex(row, child);
                if (tasks.data(one, role.IsWindow))
                    found.push(tell(what => tasks.data(one, what), role));
            }
        }
        return found;
    }

    function look(): void {
        const all = each((data, role) => ({
                    id: String(data(role.WinIdList)),
                    name: called(data(role.AppName), data(Qt.DisplayRole)),
                    service: data(role.ApplicationMenuServiceName) || "",
                    path: data(role.ApplicationMenuObjectPath) || "",
                    active: data(role.IsActive) === true
                }));
        const now = all.find(one => one.active) ?? all.find(one => one.id === front?.id) ?? null;
        // Not whether it is active: that changes when one of our menus opens, and would empty that menu.
        if (["id", "name", "service", "path"].some(what => now?.[what] !== front?.[what]))
            front = now;
        if (Desk.stage)
            arrange(all.find(one => one.active)?.id ?? "");
    }

    property string before: ""

    function arrange(active: string): void {
        const all = each((data, role) => ({
                    id: String(data(role.WinIdList)),
                    app: String(data(role.AppId)),
                    minimized: data(role.IsMinimized) === true,
                    icon: data(Qt.DecorationRole),
                    title: titled(data(Qt.DisplayRole), String(data(role.AppId)), data(role.AppName)),
                    here: data(role.IsOnAllVirtualDesktops) === true || (data(role.VirtualDesktops) ?? []).includes(Desk.current),
                    movable: data(role.IsMinimizable) === true
                })).filter(one => one.here && one.movable);
        const next = Rules.stage(groups, all, active, before);
        groups = next.groups;
        if (next.now) {
            before = active;
            sent = [...new Set([...sent, ...next.hide])].filter(id => !next.now.includes(id));
            for (const id of [...next.hide, ...next.show])
                tasks.requestToggleMinimized(find(id));
        }
        const now = groups.find(group => group.includes(before));
        aside = groups.filter(group => group !== now).map(group => {
            const members = group.map(id => all.find(one => one.id === id));
            return {
                ids: group,
                icons: members.map(one => one.icon),
                title: members[0].title
            };
        });
    }

    function join(id: string): void {
        groups = Rules.together(groups, id, before);
        // Its windows are put away; being in the group does not open them by itself.
        show(id);
    }

    function alone(id: string): void {
        groups = Rules.apart(groups, id);
        before = "";
        soon.restart();
    }

    // Only what the stage put away comes back.
    function endStage(): void {
        for (const id of sent) {
            const one = find(id);
            if (one && tasks.data(one, TaskManager.AbstractTasksModel.IsMinimized))
                tasks.requestToggleMinimized(one);
        }
        sent = [];
        groups = [];
        aside = [];
        before = "";
    }

    // "Home — Dolphin": the program is known already, and by another name.
    // A window that is only called like its program gets the name that we gave the program.
    function titled(title: var, app: string, name: var): string {
        const plain = clean(title);
        return name && plain.toLowerCase() === app.replace(/\.desktop$/, "").split(".").pop().toLowerCase() ? name : plain;
    }

    // What a program is called in the line, the Dock and the bar. For a question
    // that is its title; the name of the window that asks tells nobody anything.
    function called(name, title): string {
        return (["KDialog", "Question", "wisos-ask"].includes(name) ? clean(title) || "WisOs" : name) || title || "";
    }

    function clean(title: var): string {
        return String(title || "").replace(/ [—–] [^—–]+$/, "");
    }

    function state(id: string): var {
        const one = find(id);
        const role = TaskManager.AbstractTasksModel;
        return one ? {
            large: tasks.data(one, role.IsMaximized) === true,
            full: tasks.data(one, role.IsFullScreen) === true,
            above: tasks.data(one, role.IsKeepAbove) === true
        } : null;
    }

    function act(id: string, what: string): void {
        const one = find(id);
        if (!one)
            return;
        const acts = ({
                minimize: () => tasks.requestToggleMinimized(one),
                maximize: () => tasks.requestToggleMaximized(one),
                fullscreen: () => tasks.requestToggleFullScreen(one),
                above: () => tasks.requestToggleKeepAbove(one),
                close: () => tasks.requestClose(one)
            });
        const act = acts[what];
        if (act)
            act();
    }

    function moveTo(id: string, desktop: var): void {
        const one = find(id);
        if (one)
            tasks.requestVirtualDesktops(one, [desktop]);
    }

    // All windows of one program side by side. KWin takes the program in front.
    function spread(id: string): void {
        show(id);
        spreading.restart();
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

    Connections {
        target: tasks

        function onDataChanged(): void {
            soon.start();
        }

        function onRowsInserted(): void {
            soon.start();
        }

        function onRowsRemoved(): void {
            soon.start();
        }
    }

    Connections {
        target: Desk

        function onStageChanged(): void {
            if (Desk.stage)
                soon.start();
            else
                windows.endStage();
        }
    }

    // A change comes in many small pieces; they are looked at together.
    Timer {
        id: soon

        interval: 80
        running: true
        onTriggered: windows.look()
    }

    Timer {
        id: spreading

        interval: 250
        onTriggered: Actions.programWindows()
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
        launcherList: ["applications:wisos-files.desktop", "applications:chromium.desktop", "applications:org.kde.discover.desktop", "applications:wisos-settings.desktop"]
        onLauncherListChanged: if (windows.ready)
            saved.setText(JSON.stringify(launcherList) + "\n")
    }
}
