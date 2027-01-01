// A window that fills the screen gets a desktop of its own, and goes back to where
// it came from afterwards. KWin runs this; "workspace" comes from there.
const away = {};

function leave(window) {
    const key = String(window.internalId);
    const was = away[key];
    if (!was)
        return;
    delete away[key];
    const own = workspace.desktops.find(one => one.id === was.own);
    const home = workspace.desktops.find(one => one.id === was.home) || workspace.desktops.find(one => one.id !== was.own);
    if (!own || !home)
        return;
    const here = workspace.currentDesktop.id === was.own;
    // Whatever else was opened there comes along; nothing gets lost with the desktop.
    for (const one of workspace.windowList()) {
        if (one.desktops.length === 1 && one.desktops[0].id === was.own)
            one.desktops = [home];
    }
    if (here)
        workspace.currentDesktop = home;
    workspace.removeDesktop(own);
}

function enter(window) {
    const key = String(window.internalId);
    // One on all desktops has no place to come back to.
    if (away[key] || !window.normalWindow || window.desktops.length !== 1)
        return;
    const before = workspace.desktops.map(one => one.id);
    workspace.createDesktop(before.length, String(window.caption).slice(0, 40));
    const own = workspace.desktops.find(one => !before.includes(one.id));
    // KWin has a largest number of desktops. Then it simply fills the screen here.
    if (!own)
        return;
    away[key] = {
        own: own.id,
        home: window.desktops[0].id
    };
    window.desktops = [own];
    workspace.currentDesktop = own;
}

function watch(window) {
    window.fullScreenChanged.connect(() => window.fullScreen ? enter(window) : leave(window));
    window.closed.connect(() => leave(window));
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(window => {
    watch(window);
    // Some programs start that way, such as films. Then nothing changes that would tell.
    if (window.fullScreen)
        enter(window);
});
