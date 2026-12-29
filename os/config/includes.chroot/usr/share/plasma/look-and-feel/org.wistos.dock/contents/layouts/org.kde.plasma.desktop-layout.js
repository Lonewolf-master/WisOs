// Dock layout: a thin menu bar on top and a floating row of apps below.
// Uses only widgets that come with KDE Plasma.
var allDesktops = desktops();
for (var i = 0; i < allDesktops.length; i++) {
    allDesktops[i].wallpaperPlugin = "org.kde.image";
    allDesktops[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    allDesktops[i].writeConfig("Image", "file:///usr/share/wallpapers/WistOS/");
}

var menuBar = new Panel;
menuBar.location = "top";
menuBar.height = 2 * Math.floor(gridUnit * 1.6 / 2);
menuBar.floating = false;

var start = menuBar.addWidget("org.kde.plasma.kickoff");
start.currentConfigGroup = ["General"];
start.writeConfig("icon", "wistos-start");

menuBar.addWidget("org.kde.plasma.appmenu");
var spacer = menuBar.addWidget("org.kde.plasma.panelspacer");
spacer.currentConfigGroup = ["General"];
spacer.writeConfig("expanding", true);
menuBar.addWidget("org.kde.plasma.systemtray");
menuBar.addWidget("org.kde.plasma.digitalclock");

var dock = new Panel;
dock.location = "bottom";
dock.height = 2 * Math.floor(gridUnit * 3.2 / 2);
dock.lengthMode = "fit";
dock.alignment = "center";
dock.floating = true;
dock.hiding = "dodgewindows";

var apps = dock.addWidget("org.kde.plasma.icontasks");
apps.currentConfigGroup = ["General"];
apps.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:chromium.desktop",
    "applications:org.kde.discover.desktop",
    "applications:systemsettings.desktop"
]);

dock.addWidget("org.kde.plasma.trash");
