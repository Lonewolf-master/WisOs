#!/usr/bin/env python3
"""Draws the two icon families of WisOs.

    python3 components/desktop/draw_icons.py components/desktop/files/usr/share/icons

Waterline: a pebble half under water; the symbol is dark above the line and light
below it. Horizon: a small landscape at its own hour, with the sun behind the symbol.
One symbol, two faces. What is not drawn here comes from the icon set below it.
Only plain shapes and gradients: Qt's drawing of SVG knows no clipping.
"""
import shutil
import sys
from pathlib import Path

# A symbol is drawn on 64 x 64, inside 18 to 46. "S" lines, "F" filled, "D" thin lines.
SYMBOLS = {
    "files": ["S M18 25v17a3 3 0 0 0 3 3h22a3 3 0 0 0 3-3V28a3 3 0 0 0-3-3H32l-4-5h-7a3 3 0 0 0-3 3z"],
    "archives": ["S M21 20h22v25H21z", "S M32 20v4M32 29v3", "F M29 35h6v6h-6z"],
    "pictures": ["S M19 20h26v24H19z", "D M20 41l8-9 6 6 4-4 7 7", "F M37 24a3 3 0 1 0 .1 0z"],
    "documents": ["S M22 18h14l7 7v21H22z", "D M27 30h11M27 35h11M27 40h7"],
    "text": ["S M20 45l3-9 17-17 6 6-17 17z", "D M36 23l6 6"],
    "calculator": ["S M21 18h22v28H21z", "D M26 25h12", "F M25 31h4v4h-4zM35 31h4v4h-4zM25 38h4v4h-4zM35 38h4v4h-4z"],
    "terminal": ["S M20 23l9 9-9 9", "S M33 43h12"],
    "screenshot": ["S M19 27v-7h7M38 20h7v7M45 37v7h-7M26 44h-7v-7", "F M32 27.500a4.500 4.500 0 1 0 .1 0z"],
    "store": ["S M20 27h24l-2 18H22z", "S M26 27v-3a6 6 0 0 1 12 0v3"],
    "scanner": ["S M19 33h26v11H19z", "D M23 33l-3-13M24 39h10"],
    "disks": ["S M19 32l4-12h18l4 12v12H19z", "D M19 33h26", "F M38 36.500a2.200 2.200 0 1 0 .1 0z"],
    "space": ["S M32 19a13 13 0 1 0 13 13H32z", "S M37 18.500a13 13 0 0 1 8.500 8.500H37z"],
    "monitor": ["S M18 34h6l4-12 7 21 4-9h7"],
    "messages-log": ["S M21 19h22v26H21z", "D M26 26h12M26 32h12M26 38h6"],
    "passwords": ["S M25 25a6.500 6.500 0 1 0 .1 0z", "S M31 33h15v5M40 33v4"],
    "find": ["S M29 19a10 10 0 1 0 .1 0z", "S M37 37l8 8"],
    "phone": ["S M24 17h16v30H24z", "D M30 42h4"],
    "phone-text": ["S M19 20h26v19H31l-7 6v-6h-5z", "D M25 27h14M25 32h9"],
    "emoji": ["S M32 18.500a13.500 13.500 0 1 0 .1 0z", "D M26 35c2 4 10 4 12 0", "F M27 26a2 2 0 1 0 .1 0zM37 26a2 2 0 1 0 .1 0z"],
    "undo": ["S M20 23v8h8", "S M21 30a12 12 0 1 1-.5 7", "D M32 27v6l4 3"],
    "settings": ["S M19 24h13M40 24h5M19 32h4M31 32h14M19 40h15M42 40h3", "F M36 20.500a3.500 3.500 0 1 0 .1 0zM27 28.500a3.500 3.500 0 1 0 .1 0zM38 36.500a3.500 3.500 0 1 0 .1 0z"],
    "computer": ["S M18 21h28v18H18z", "S M26 45h12M32 39v6"],
    "about": ["S M32 18.500a13.500 13.500 0 1 0 .1 0z", "S M32 31v7", "F M32 23.500a2.200 2.200 0 1 0 .1 0z"],
    "locked-disk": ["S M22 30h20v15H22z", "S M26 30v-5a6 6 0 0 1 12 0v5"],
    "remove": ["S M20 24h24M28 24v-4h8v4M23 24l2 21h14l2-21", "D M29 30v9M35 30v9"],
    "get": ["S M32 18v17M25 29l7 7 7-7", "S M19 38v7h26v-7"],
    "data": ["S M25 45V20M19 26l6-6 6 6", "S M39 19v25M33 38l6 6 6-6"],
    "style": ["S M32 18.500a13.500 13.500 0 1 0 0 27c4 0 2-4 3-6s8 0 9.500-3A13.500 13.500 0 0 0 32 18.500z", "F M26 26a2 2 0 1 0 .1 0zM34 23.500a2 2 0 1 0 .1 0zM25 34a2 2 0 1 0 .1 0z"],
    "people": ["S M27 20a5 5 0 1 0 .1 0z", "S M18 45c0-12 18-12 18 0", "S M38 21.500a4.500 4.500 0 0 1 0 8.500M41 35c3 1 5 4 5 9"],
    "repair": ["S M44 23a8 8 0 0 1-11 9L23 43a3.500 3.500 0 0 1-4-4l11-10a8 8 0 0 1 9-11l-4 5 4 4z"],
    "history": ["S M32 18.500a13.500 13.500 0 1 0 .1 0z", "S M32 24v8l6 4"],
    "android": ["S M19 42a13 13 0 0 1 26 0z", "D M24 24l-3-5M40 24l3-5", "F M26 34a2 2 0 1 0 .1 0zM38 34a2 2 0 1 0 .1 0z"],
    "windows-programs": ["S M18 20h28v24H18z", "D M18 27h28", "F M23 32h7v7h-7z"],
    "backup": ["S M18 38a7 7 0 0 1 3-13 11 11 0 0 1 21-1 8 8 0 0 1 2 15", "S M32 45V31M27 36l5-5 5 5"],
    "connect": ["S M28 36a7 7 0 0 1 0-9l4-4a6.500 6.500 0 0 1 9 9l-2 2M36 28a7 7 0 0 1 0 9l-4 4a6.500 6.500 0 0 1-9-9l2-2"],
    "printer": ["S M24 27v-8h16v8M19 27h26v12H19z", "S M25 36h14v9H25z"],
    "welcome": ["S M18 32c6-14 22-14 28 0-6 14-22 14-28 0z", "F M32 27.500a4.500 4.500 0 1 0 .1 0z"],
    "licence": ["S M32 18a9 9 0 1 0 .1 0z", "S M27 35l-3 11 8-4 8 4-3-11"],
    "music": ["S M26 42V22l17-3v20", "F M22 38a4 4 0 1 0 .1 0zM39 35a4 4 0 1 0 .1 0z"],
    "videos": ["S M18 22h28v20H18z", "F M28 27l10 5-10 5z"],
    "w": ["S M18 22l7 20 7-13 7 13 7-20"],
}

# Symbol, hour of the day (colour), and every name under which programs ask for it.
APPS = [
    ("files", "blue", "system-file-manager org.kde.dolphin file-manager"),
    ("archives", "gold", "ark org.kde.ark"),
    ("pictures", "violet", "gwenview org.kde.gwenview"),
    ("documents", "coral", "okular org.kde.okular"),
    ("text", "green", "kate org.kde.kate kwrite"),
    ("calculator", "teal", "accessories-calculator kcalc org.kde.kcalc"),
    ("terminal", "night", "utilities-terminal konsole org.kde.konsole"),
    ("screenshot", "violet", "spectacle org.kde.spectacle applets-screenshooter"),
    ("store", "blue", "plasmadiscover org.kde.discover muondiscover system-software-install"),
    ("scanner", "teal", "org.kde.skanlite skanlite scanner"),
    ("disks", "night", "partitionmanager org.kde.partitionmanager"),
    ("space", "coral", "filelight org.kde.filelight"),
    ("monitor", "green", "utilities-system-monitor org.kde.plasma-systemmonitor ksysguardd"),
    ("messages-log", "night", "utilities-log-viewer org.kde.ksystemlog ksystemlog"),
    ("passwords", "gold", "kwalletmanager kwalletmanager2 org.kde.kwalletmanager"),
    ("find", "blue", "kfind org.kde.kfind"),
    ("phone", "green", "kdeconnect org.kde.kdeconnect.app smartphone"),
    ("phone-text", "green", "org.kde.kdeconnect.sms"),
    ("emoji", "gold", "preferences-desktop-emoticons org.kde.plasma.emojier"),
    ("undo", "teal", "timeshift"),
    ("settings", "night", "systemsettings preferences-system org.kde.systemsettings"),
    ("computer", "blue", "computer"),
    ("about", "teal", "help-about"),
    ("locked-disk", "gold", "drive-harddisk-encrypted"),
    ("remove", "coral", "wisos-remove"),
    ("get", "blue", "wisos-get"),
    ("data", "teal", "network-connect"),
    ("style", "violet", "preferences-desktop-theme-global preferences-desktop-theme"),
    ("people", "violet", "system-users"),
    ("repair", "coral", "tools-wizard"),
    ("history", "teal", "view-history-app"),
    ("android", "green", "waydroid Waydroid"),
    ("windows-programs", "blue", "application-x-ms-dos-executable"),
    ("backup", "teal", "kup"),
    ("connect", "gold", "wisos-move-in"),
    ("printer", "night", "printer system-config-printer"),
    ("welcome", "teal", "wisos-welcome"),
    ("licence", "gold", "documentinfo-app wisos-licences"),
]
PLACES = [
    (None, "folder inode-directory folder-open"), ("documents", "folder-documents"), ("get", "folder-download folder-downloads"),
    ("music", "folder-music folder-sound"), ("pictures", "folder-pictures folder-images folder-image"),
    ("videos", "folder-videos folder-video"), ("people", "folder-publicshare folder-public"), ("style", "folder-templates"),
    ("computer", "user-desktop folder-desktop"), ("w", "user-home folder-home"),
]
# Light, middle and deep for the water; sky from above to the line, and the hills.
WATER = {"teal": ("#5fd0bd", "#1f9384", "#0b5a58"), "blue": ("#6cc4ef", "#1f7fc4", "#0d4a86"), "green": ("#86d88f", "#2f9a57", "#145c3a"),
         "gold": ("#ffd27a", "#e2952a", "#9a5a10"), "coral": ("#ff9f8a", "#d9553f", "#8f2c26"), "violet": ("#b9a6f5", "#7357cf", "#42308c"),
         "night": ("#7f9fb3", "#36596f", "#16303f")}
SKY = {"teal": ("#0f8f8a", "#a8ead2", "#0a4f55"), "blue": ("#1668c9", "#a9dcff", "#0d3a70"), "green": ("#1d8a5c", "#d6f2a4", "#0d4a37"),
       "gold": ("#e07a1f", "#ffe29a", "#7a3512"), "coral": ("#c53a57", "#ffc39a", "#5e1b3a"), "violet": ("#5a3fc0", "#f0b5e0", "#2c1f6b"),
       "night": ("#101a3a", "#56719f", "#070c1f")}
STONE = "M32 3C52 3 61 12 61 32S52 61 32 61 3 52 3 32 12 3 32 3z"
SQUARE = "M18 4h28a14 14 0 0 1 14 14v28a14 14 0 0 1-14 14H18A14 14 0 0 1 4 46V18A14 14 0 0 1 18 4z"


def symbol(name, paint):
    out = []
    for part in SYMBOLS[name]:
        kind, path = part.split(" ", 1)
        if kind == "F":
            out.append(f'<path d="{path}" fill="{paint}"/>')
        else:
            out.append(f'<path d="{path}" fill="none" stroke="{paint}" stroke-width="{4 if kind == "S" else 3}" stroke-linecap="round" stroke-linejoin="round"/>')
    return "".join(out)


def gradient(name, *stops, y=(3, 61)):
    inside = "".join(f'<stop offset="{at}" stop-color="{colour}"/>' for at, colour in stops)
    return f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="0" y1="{y[0]}" x2="0" y2="{y[1]}">{inside}</linearGradient>'


def svg(defs, body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs>{defs}</defs>{body}</svg>\n'


def waterline(name, hue):
    light, middle, deep = WATER[hue]
    # The symbol changes its colour exactly where the water begins.
    defs = gradient("a", (0, "#ffffff"), (1, "#d3e7de")) + gradient("b", (0, light), (0.25, middle), (1, deep), y=(33, 61)) + \
        gradient("c", (0, "#0b3038"), (0.5, "#0b3038"), (0.5, "#f4fbf7"), (1, "#f4fbf7"), y=(3, 67))
    water = "M3.1 35C12 35 14 35 21 34s15-1.500 22 0 9 1 17.900 1C60.300 53 51 61 32 61S3.700 53 3.100 35z"
    line = "M3.1 35C12 35 14 35 21 34s15-1.500 22 0 9 1 17.900 1"
    return svg(defs, f'<path d="{STONE}" fill="url(#a)"/><path d="{water}" fill="url(#b)"/><path d="{line}" fill="none" stroke="#ffffff" stroke-opacity=".75" stroke-width="1.2"/>'
               f'<path d="{STONE}" fill="none" stroke="{deep}" stroke-opacity=".28"/>' + symbol(name, "url(#c)"))


def horizon(name, hue):
    top, low, hill = SKY[hue]
    sun = "#fff3c4" if hue != "night" else "#e9efff"
    defs = gradient("a", (0, top), (0.72, low), (1, low), y=(4, 60)) + gradient("b", (0, hill), (1, "#000000"), y=(40, 84))
    hills = "M4 47c8-6 13-5 20-1s14 3 20-1 11-5 16-2v3a14 14 0 0 1-14 14H18A14 14 0 0 1 4 46z"
    shade = symbol(name, hill).replace("/>", ' opacity=".35" transform="translate(1.5 2)"/>')
    return svg(defs, f'<path d="{SQUARE}" fill="url(#a)"/><circle cx="44" cy="37" r="15" fill="{sun}" fill-opacity=".22"/><circle cx="44" cy="37" r="9" fill="{sun}" fill-opacity=".8"/>'
               f'<path d="{hills}" fill="url(#b)"/><path d="{SQUARE}" fill="none" stroke="#ffffff" stroke-opacity=".3"/>' + shade + symbol(name, "#ffffff"))


def small(name, paint):
    return "" if name is None else f'<g transform="translate(14.500 19.500) scale(.55)">{symbol(name, paint)}</g>'


def folder_waterline(name):
    defs = gradient("a", (0, "#2aa493"), (1, "#0f766e"), y=(10, 30)) + gradient("b", (0, "#a6eadb"), (0.3, "#4fc2b0"), (1, "#178578"), y=(22, 56))
    front = "M4 27C14 27 17 27 23 25.500s12-1.500 18 0S50 27 60 27v23a6 6 0 0 1-6 6H10a6 6 0 0 1-6-6z"
    return svg(defs, f'<path d="M4 15a6 6 0 0 1 6-6h13l6 6h25a6 6 0 0 1 6 6v20H4z" fill="url(#a)"/><path d="M8 20h48v12H8z" fill="#f4fbf7"/><path d="{front}" fill="url(#b)"/>'
               '<path d="M4 27C14 27 17 27 23 25.500s12-1.500 18 0S50 27 60 27" fill="none" stroke="#ffffff" stroke-opacity=".8" stroke-width="1.2"/>'
               + small(name, "#07443f").replace("translate(14.500 19.500)", "translate(14.400 23.500)"))


def folder_horizon(name):
    defs = gradient("a", (0, "#2b5fb0"), (1, "#173a78"), y=(10, 30)) + gradient("b", (0, "#3f86dc"), (0.75, "#a9d6ff"), (1, "#ffe2b0"), y=(20, 56))
    return svg(defs, '<path d="M4 15a6 6 0 0 1 6-6h13l6 6h25a6 6 0 0 1 6 6v20H4z" fill="url(#a)"/><path d="M4 21h56v29a6 6 0 0 1-6 6H10a6 6 0 0 1-6-6z" fill="url(#b)"/>'
               '<circle cx="47" cy="45" r="5.500" fill="#fff3c4" fill-opacity=".9"/><path d="M4 50c9-6 15-4 22-1s14 2 20-1 9-3 14-1v3a6 6 0 0 1-6 6H10a6 6 0 0 1-6-6z" fill="#1b3f78"/>'
               + small(name, "#ffffff").replace("translate(14.500 19.500)", "translate(14.400 18.500)"))


def bin_(full, face):
    body, line = ("url(#b)", "#0b5a58") if face == "waterline" else ("url(#b)", "#173a78")
    colours = ("#a6eadb", "#178578") if face == "waterline" else ("#a9d6ff", "#2b5fb0")
    defs = gradient("b", (0, colours[0]), (1, colours[1]), y=(20, 60))
    paper = '<path d="M20 20l6-11 9 4 7-5 3 12z" fill="#ffffff" stroke="#9db4b0" stroke-width="1"/>' if full else ""
    return svg(defs, f'{paper}<path d="M14 21h36l-4 34a5 5 0 0 1-5 5H23a5 5 0 0 1-5-5z" fill="{body}"/><path d="M26 30l1 21M38 30l-1 21M32 30v21" stroke="{line}" stroke-opacity=".5" stroke-width="2.500" stroke-linecap="round"/>'
               f'<path d="M10 17h44a3 3 0 0 1 0 6H10a3 3 0 0 1 0-6z" fill="{line}"/>')


def family(root, title, icon, folder, face, below):
    shutil.rmtree(root, ignore_errors=True)
    (root / "apps").mkdir(parents=True)
    (root / "places").mkdir()

    def save(kind, names, text):
        first, *others = names.split()
        (root / kind / f"{first}.svg").write_text(text)
        for other in others:
            (root / kind / f"{other}.svg").symlink_to(f"{first}.svg")

    for name, hue, names in APPS:
        save("apps", names, icon(name, hue))
    for name, names in PLACES:
        save("places", names, folder(name))
    save("places", "user-trash trash-empty", bin_(False, face))
    save("places", "user-trash-full trash-full", bin_(True, face))
    (root / "index.theme").write_text(f"""[Icon Theme]
Name={title}
Comment=The icons of WisOs
Inherits={below},breeze,hicolor
Directories=apps,places
FollowsColorScheme=true

[apps]
Size=64
Context=Applications
Type=Scalable
MinSize=16
MaxSize=512

[places]
Size=64
Context=Places
Type=Scalable
MinSize=16
MaxSize=512
""")


if __name__ == "__main__":
    out = Path(sys.argv[1])
    family(out / "WisOs-Waterline", "WisOs Waterline", waterline, folder_waterline, "waterline", "Fluent-yellow-light")
    # The names only we use must be found in every style.
    for name, hue, names in APPS:
        for one in names.split():
            if one.startswith("wisos-"):
                (out / "hicolor/scalable/apps" / f"{one}.svg").write_text(waterline(name, hue))
    family(out / "WisOs-Horizon", "WisOs Horizon", horizon, folder_horizon, "horizon", "Fluent-yellow-light")
