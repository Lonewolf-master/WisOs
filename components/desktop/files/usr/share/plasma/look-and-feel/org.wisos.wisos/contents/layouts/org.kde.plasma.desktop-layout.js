// WisOs's own layout: everything on one slim bar at the left. Older laptops
// have wide, short screens, so this leaves the full height for work.
// Uses KDE Plasma's widgets and our island.
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    allDesktops[i].wallpaperPlugin = "org.kde.image";
    allDesktops[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    allDesktops[i].writeConfig("Image", "file:///usr/share/wallpapers/WisOs/");
}

var bar = new Panel;
bar.location = "left";
bar.height = 2 * Math.floor(gridUnit * 3 / 2);
bar.floating = true;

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

bar.addWidget("org.kde.plasma.marginsseparator");
// Our own widget. It floats at the top middle of the screen, not in this bar,
// and only shows while music plays or something is being copied.
bar.addWidget("org.wisos.island");
bar.addWidget("org.kde.plasma.systemtray");
bar.addWidget("org.kde.plasma.digitalclock");
