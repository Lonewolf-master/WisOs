// Centred layout: Start, pinned apps, tray, clock and show-desktop along
// the bottom, with Start and the apps in the middle. Uses KDE Plasma's widgets and our island.
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    allDesktops[i].wallpaperPlugin = "org.kde.image";
    allDesktops[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    allDesktops[i].writeConfig("Image", "file:///usr/share/wallpapers/WisOs/");
}

var bar = new Panel;
bar.location = "bottom";
bar.height = 2 * Math.floor(gridUnit * 2.8 / 2);
bar.floating = false;

// Two stretching spacers keep the middle group centred on the screen.
function addSpacer() {
    var spacer = bar.addWidget("org.kde.plasma.panelspacer");
    spacer.currentConfigGroup = ["General"];
    spacer.writeConfig("expanding", true);
}

addSpacer();
var start = bar.addWidget("org.kde.plasma.kickoff");
start.currentConfigGroup = ["General"];
start.writeConfig("icon", "wisos-start");
// Otherwise the menu begins with KDE's own programs.
start.writeConfig("favorites", ["wisos-files.desktop", "chromium.desktop", "org.kde.discover.desktop", "wisos-settings.desktop"]);

var apps = bar.addWidget("org.kde.plasma.icontasks");
apps.currentConfigGroup = ["General"];
apps.writeConfig("launchers", [
    "applications:wisos-files.desktop",
    "applications:chromium.desktop",
    "applications:org.kde.discover.desktop",
    "applications:wisos-settings.desktop"
]);

addSpacer();
bar.addWidget("org.kde.plasma.marginsseparator");
// Our own widget. It floats at the top middle of the screen, not in this bar,
// and only shows while music plays or something is being copied.
bar.addWidget("org.wisos.island");
bar.addWidget("org.kde.plasma.systemtray");
bar.addWidget("org.kde.plasma.digitalclock");
bar.addWidget("org.kde.plasma.showdesktop");
