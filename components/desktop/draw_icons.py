#!/usr/bin/env python3
"""Draws the two icon families of WisOs.

    python3 components/desktop/draw_icons.py components/desktop/files/usr/share/icons

Objects with their own outline, not pictures on equal tiles: the style the founder
chose from the first Horizon design. Both families have the same objects. Horizon
wears the colours of the sky, Waterline those of the water, and its folders hold
water. What is not drawn here comes from the icon set below it.
Only plain shapes and gradients: Qt's drawing of SVG knows no clipping.
"""
import shutil
import sys
from pathlib import Path

# Small symbols on folders, drawn on 64 x 64. "S" lines, "F" filled, "D" thin lines.
SYMBOLS = {
    "pictures": ["S M19 20h26v24H19z", "D M20 41l8-9 6 6 4-4 7 7", "F M37 24a3 3 0 1 0 .1 0z"],
    "documents": ["S M22 18h14l7 7v21H22z", "D M27 30h11M27 35h11M27 40h7"],
    "computer": ["S M18 21h28v18H18z", "S M26 45h12M32 39v6"],
    "get": ["S M32 18v17M25 29l7 7 7-7", "S M19 38v7h26v-7"],
    "style": ["S M32 18.500a13.500 13.500 0 1 0 0 27c4 0 2-4 3-6s8 0 9.500-3A13.500 13.500 0 0 0 32 18.500z", "F M26 26a2 2 0 1 0 .1 0zM34 23.500a2 2 0 1 0 .1 0zM25 34a2 2 0 1 0 .1 0z"],
    "people": ["S M27 20a5 5 0 1 0 .1 0z", "S M18 45c0-12 18-12 18 0", "S M38 21.500a4.500 4.500 0 0 1 0 8.500M41 35c3 1 5 4 5 9"],
    "music": ["S M26 42V22l17-3v20", "F M22 38a4 4 0 1 0 .1 0zM39 35a4 4 0 1 0 .1 0z"],
    "videos": ["S M18 22h28v20H18z", "F M28 27l10 5-10 5z"],
    "about": ["S M32 18a14 14 0 1 0 .1 0z", "S M32 31v8", "F M32 23a2.500 2.500 0 1 0 .1 0z"],
    "printer": ["S M24 27v-9h16v9", "S M24 39h-6V27h28v12h-6", "S M24 35h16v11H24z"],
    "widgets": ["S M18 18h12v12H18z", "S M34 34h12v12H34z", "S M40 18a6 6 0 1 0 .1 0z", "S M18 34h12v12H18z"],
    "w": ["S M18 22l7 20 7-13 7 13 7-20"],
}

# Light and deep of the main surface, and the dark part behind it.
TONES = {
    "horizon": {"blue": ("#7cc4ff", "#1f6fd6", "#1857ad"), "violet": ("#8f7bff", "#4a33c4", "#35248f"), "slate": ("#7485a8", "#3a4766", "#232c42"),
                "steel": ("#dfe5ef", "#8593ab", "#37435c"), "paper": ("#ffffff", "#d5deec", "#8494b0"), "green": ("#9be37a", "#2c9c5a", "#1b6b3c"),
                "gold": ("#ffe37a", "#f5b62e", "#8a5a08"), "coral": ("#ff9b6a", "#d5356e", "#8f1f4b"), "dusk": ("#ffd08a", "#ef6a7a", "#3c3f78")},
    "waterline": {"blue": ("#8fe6d5", "#128573", "#0b5f57"), "violet": ("#5cc3ee", "#1463a5", "#0d4475"), "slate": ("#5f99a0", "#2b646d", "#164049"),
                  "steel": ("#e3efe9", "#8fb0a8", "#1f4a50"), "paper": ("#ffffff", "#d5e5dd", "#7c9c95"), "green": ("#b4ea8c", "#2f9a57", "#1b6b3c"),
                  "gold": ("#ffe08a", "#f0a63a", "#85520a"), "coral": ("#ffab8f", "#dc4f45", "#8f2c26"), "dusk": ("#ffdf9a", "#2aa493", "#0b3f4a")},
}


def objects(face):
    tone = TONES[face]

    def line(path, colour, width=4):
        return f'<path d="{path}" fill="none" stroke="{colour}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>'

    def fill(path, colour):
        return f'<path d="{path}" fill="{colour}"/>'

    def box(x, y, wide, high, round_, colour, more=""):
        return f'<rect x="{x}" y="{y}" width="{wide}" height="{high}" rx="{round_}" fill="{colour}"{more}/>'

    def dot(x, y, size, colour):
        return f'<circle cx="{x}" cy="{y}" r="{size}" fill="{colour}"/>'

    def ring(x, y, size, colour, width=4):
        return f'<circle cx="{x}" cy="{y}" r="{size}" fill="none" stroke="{colour}" stroke-width="{width}"/>'

    def sheet(colour="url(#g)", fold=None):
        return fill("M12 5h28l12 12v42H12Z", colour) + fill("M40 5v12h12Z", fold or tone["paper"][2])

    def gear(x, y, scale, colour, hole):
        bars = "".join(box(25, 3, 14, 58, 5, colour, f' transform="rotate({turn} 32 32)"') for turn in (0, 45, 90, 135))
        return f'<g transform="translate({x} {y}) scale({scale})">{bars}{dot(32, 32, 22, colour)}{dot(32, 32, 10, hole)}</g>'

    white, sun, blue, slate = "#ffffff", "#ffd257", tone["blue"], tone["slate"]
    phone = box(16, 3, 32, 58, 8, slate[2]) + box(20, 9, 24, 44, 3, "url(#g)")
    lens = ring(27, 27, 19, slate[1], 7)
    return {
        "files": ("blue", fill("M5 15q0-5 5-5h14l6 6h24q5 0 5 5v28H5Z", blue[2]) + fill("M12 19h40v20H12Z", white) + (
            fill("M4 28q0-4 4-4h48q4 0 4 4l-2 22q0 5-5 5H11q-5 0-5-5Z", "url(#g)") if face == "horizon" else
            fill("M4 28C14 28 17 28 23 26.500s12-1.500 18 0S50 28 60 28l-2 22q0 5-5 5H11q-5 0-5-5Z", "url(#g)"))),
        "archives": ("gold", fill("M8 20 14 8h36l6 12Z", tone["gold"][2]) + box(7, 19, 50, 38, 5, "url(#g)") + box(26, 8, 12, 26, 2, white) +
                     line("M32 12v2M32 18v2M32 24v2", tone["gold"][2], 3) + box(27, 29, 10, 11, 3, slate[1])),
        "player": ("dusk", box(6, 10, 52, 44, 10, "url(#g)") + box(6, 42, 52, 12, 6, slate[1]) + fill("M26 18v20l17-10Z", white) + line("M13 48h38", "#8fa0ba", 3) + dot(29, 48, 4, sun)),
        "pictures": ("dusk", box(14, 6, 44, 38, 6, "#b9c6da", ' transform="rotate(8 36 25)"') + box(5, 14, 48, 42, 6, white) + fill("M10 19h38v28H10Z", "url(#g)") +
                     fill("m10 47 12-15 9 9 6-6 11 12Z", tone["dusk"][2]) + dot(38, 26, 4, white)),
        "documents": ("paper", sheet() + line("M19 17h14M19 25h26M19 33h26", tone["paper"][2], 3) + box(6, 39, 38, 17, 5, tone["coral"][1]) + line("M13 51v-7h3a2.500 2.500 0 0 1 0 5h-3M24 44v7h2a3.500 3.500 0 0 0 0-7zM37 44h-4v7M33 47.500h3", white, 2.4)),
        "text": ("paper", sheet() + line("M19 25h22M19 33h17M19 41h12", tone["paper"][2], 3) + fill("M28 51 52 22l7 6-24 29-9 3Z", tone["violet"][1]) + fill("m28 51 7 6-9 3Z", "#ffd9a8")),
        "calendar": ("paper", box(8, 10, 48, 47, 9, white) + fill("M8 25v-6q0-9 9-9h30q9 0 9 9v6Z", tone["coral"][1]) + line("M20 6v9M44 6v9", slate[1], 4) +
                     "".join(dot(x, y, 3, slate[2]) for y in (33, 41, 49) for x in (18, 27.5, 37, 46.5) if (x, y) != (37, 41)) + dot(37, 41, 5.5, sun)),
        "clock": ("blue", dot(32, 32, 27, "url(#g)") + dot(32, 32, 21, white) + line("M32 17v15l10 7", slate[1], 4) + dot(32, 32, 3.5, sun) + dot(32, 14.5, 1.8, slate[1]) + dot(49.5, 32, 1.8, slate[1]) + dot(32, 49.5, 1.8, slate[1]) + dot(14.5, 32, 1.8, slate[1])),
        "notes": ("gold", box(9, 6, 46, 52, 8, "url(#g)") + box(9, 6, 46, 13, 6, tone["gold"][2]) + dot(20, 12.5, 2.5, white) + dot(32, 12.5, 2.5, white) + dot(44, 12.5, 2.5, white) +
                  line("m17 30 4 4 7-8M34 31h13", slate[1], 3.5) + line("m17 45 4 4 7-8M34 46h13", slate[1], 3.5)),
        "calculator": ("slate", box(11, 4, 42, 56, 9, "url(#g)") + box(17, 11, 30, 12, 3, "#b9f0cf") + "".join(dot(20 + c * 12, 32 + r * 10, 3.6, "#ffab3d" if c == 2 else "#dfe6f4") for r in range(3) for c in range(3))),
        "terminal": ("slate", box(4, 9, 56, 46, 9, "url(#g)") + line("m14 23 9 8-9 8M29 41h16", "#7ef0b2" if face == "horizon" else "#8fe6d5")),
        "screenshot": ("coral", box(8, 14, 48, 38, 5, white) + fill("M13 19h38v28H13Z", "url(#g)") + fill("m13 47 11-14 8 8 6-6 13 12Z", tone["dusk"][2]) +
                       line("M4 20V8h12M48 8h12v12M60 44v12H48M16 56H4V44", slate[1], 5)),
        "store": ("violet", fill("M9 22h46l-4 31q-1 6-7 6H20q-6 0-7-6Z", "url(#g)") + line("M21 27V17a11 11 0 0 1 22 0v10", "#c9d4ff") + line("M25 41l5 5 10-11", white, 5)),
        "get": ("blue", fill("M9 22h46l-4 31q-1 6-7 6H20q-6 0-7-6Z", "url(#g)") + line("M21 27V17a11 11 0 0 1 22 0v10", blue[2]) + line("M32 33v15m-7-7 7 7 7-7", white)),
        "remove": ("coral", fill("M9 22h46l-4 31q-1 6-7 6H20q-6 0-7-6Z", "url(#g)") + line("M21 27V17a11 11 0 0 1 22 0v10", tone["coral"][2]) + line("M25 34l14 14M39 34 25 48", white)),
        "scanner": ("steel", fill("M10 32 16 6h38l-4 26Z", tone["slate"][0]) + box(4, 31, 56, 25, 6, "url(#g)") + box(10, 36, 44, 9, 2, slate[1]) + line("M12 40.500h40", "#7ef0b2", 3) + dot(50, 50.5, 2.5, sun)),
        "disks": ("steel", box(9, 4, 46, 56, 7, "url(#g)") + dot(32, 27, 18, slate[1]) + dot(32, 27, 14, tone["steel"][0]) + dot(32, 27, 5, slate[1]) + line("M47 50 35 31", slate[0], 5) + dot(47, 50, 4, sun)),
        "space": ("blue", dot(30, 34, 25, "url(#g)") + fill("M30 34V9A25 25 0 0 1 51.600 21.500Z", sun) + fill("M30 34 51.600 46.500A25 25 0 0 1 17.500 55.600Z", tone["coral"][1]) + dot(30, 34, 9, white)),
        "monitor": ("slate", box(3, 8, 58, 40, 7, "url(#g)") + box(22, 52, 20, 6, 3, slate[1]) + box(29, 46, 6, 8, 0, slate[1]) + line("M10 30h9l5-12 8 23 6-16 3 5h13", "#7ef0b2", 3.5)),
        "messages-log": ("paper", sheet() + dot(20, 26, 3, tone["green"][1]) + dot(20, 36, 3, sun) + dot(20, 46, 3, tone["coral"][1]) + line("M28 26h16M28 36h12M28 46h16", tone["paper"][2], 3)),
        "passwords": ("gold", ring(21, 24, 13, "url(#g)", 8) + line("M31 34 54 57M44 47l7-7M50 53l6-6", tone["gold"][1], 7)),
        "find": ("blue", line("M43 43 56 56", tone["gold"][1], 10) + lens + dot(27, 27, 15.5, "url(#g)") + line("M18 25a10 10 0 0 1 9-8", white)),
        "phone": ("blue", phone + line("M27 36a7 7 0 0 1 10 0M23.500 30a12 12 0 0 1 17 0", white, 3.5) + dot(32, 42, 2.8, white)),
        "phone-screen": ("dusk", box(4, 10, 42, 32, 5, slate[1]) + box(8, 14, 34, 24, 2, blue[0]) + box(17, 46, 18, 5, 2.5, slate[1]) + box(36, 20, 23, 39, 6, slate[2]) + box(39, 25, 17, 27, 2, "url(#g)")),
        "phone-text": ("green", fill("M12 8h40q8 0 8 8v22q0 8-8 8H30L16 58V46h-4q-8 0-8-8V16q0-8 8-8Z", "url(#g)") + dot(20, 27, 4, white) + dot(32, 27, 4, white) + dot(44, 27, 4, white)),
        "emoji": ("gold", dot(32, 32, 27, "url(#g)") + dot(23, 26, 4, tone["gold"][2]) + dot(41, 26, 4, tone["gold"][2]) + fill("M17 36h30a15 15 0 0 1-30 0Z", tone["gold"][2]) + fill("M24 47a10 8 0 0 1 16 0 15 15 0 0 1-16 0Z", tone["coral"][1])),
        "undo": ("blue", dot(34, 34, 25, "url(#g)") + dot(34, 34, 18, white) + line("M34 23v12l8 5", slate[1]) + fill("M3 27 21 27 12 42Z", tone["gold"][1])),
        "history": ("steel", dot(32, 32, 27, "url(#g)") + dot(32, 32, 21, white) + line("M32 18v15l9 6", slate[1]) + dot(32, 33, 3, tone["coral"][1])),
        "settings": ("steel", gear(0, 0, 1, "url(#g)", tone["steel"][2])),
        "all-settings": ("steel", gear(-1, -1, .7, "url(#g)", tone["steel"][2]) + gear(31, 31, .5, tone["gold"][1], tone["gold"][2])),
        "computer": ("blue", box(3, 7, 58, 40, 7, slate[1]) + box(8, 12, 48, 30, 3, "url(#g)") + fill("M8 36C20 30 28 42 40 35s12-3 16-1v5q0 3-3 3H11q-3 0-3-3Z", white) + fill("M26 47h12l3 11H23Z", tone["steel"][1])),
        "about": ("blue", dot(32, 32, 27, "url(#g)") + dot(32, 19, 4, white) + line("M32 30v17", white, 7)),
        "locked-disk": ("gold", line("M20 30V19a12 12 0 0 1 24 0v11", tone["steel"][1], 7) + box(10, 27, 44, 33, 7, "url(#g)") + dot(32, 41, 5, tone["gold"][2]) + line("M32 43v7", tone["gold"][2], 5)),
        "data": ("blue", dot(32, 32, 27, slate[1]) + line("M23 47V19M14 28l9-10 9 10", "url(#g)", 6).replace("url(#g)", blue[0]) + line("M41 17v28M32 36l9 10 9-10", sun, 6)),
        "style": ("gold", fill("M32 5a27 27 0 1 0 0 54c8 0 3-8 6-11s21 3 21-16A27 27 0 0 0 32 5Z", "url(#g)") + dot(20, 23, 5, tone["coral"][1]) + dot(35, 16, 5, blue[1]) + dot(48, 26, 5, tone["green"][1]) + dot(18, 39, 5, tone["violet"][1])),
        "people": ("blue", dot(43, 21, 9, tone["gold"][1]) + fill("M27 55a16 19 0 0 1 33 0Z", tone["gold"][1]) + dot(24, 20, 12, "url(#g)") + fill("M3 58a21 23 0 0 1 42 0Z", "url(#g)")),
        "repair": ("steel", line("M17 47 43 21", "url(#g)", 11).replace("url(#g)", tone["steel"][1]) + fill("M58 15 48 24l-8-8L49 6A15 15 0 1 0 58 15Z", "url(#g)") + dot(17, 47, 8, tone["coral"][1]) + dot(17, 47, 3, white)),
        "android": ("green", phone + dot(27, 20, 4, white) + dot(37, 20, 4, white) + dot(27, 31, 4, white)),
        "windows-programs": ("blue", box(4, 8, 56, 48, 7, "url(#g)") + fill("M4 20v-5q0-7 7-7h42q7 0 7 7v5Z", slate[1]) + dot(12, 14, 2.5, tone["coral"][0]) + dot(20, 14, 2.5, sun) + box(12, 27, 18, 21, 3, white) + box(34, 27, 18, 9, 3, white) + box(34, 39, 18, 9, 3, white)),
        "backup": ("blue", fill("M16 46a13 13 0 0 1-1-26 18 18 0 0 1 34 3 12 12 0 0 1-1 23Z", "url(#g)") + line("M32 58V34M22 43l10-10 10 10", sun, 6)),
        "connect": ("coral", box(4, 22, 34, 34, 5, "url(#g)") + fill("M4 30h34v6H4Z", white) + fill("M18 22h6v34h-6Z", white) + line("M30 12h26v26M55 13 42 26", slate[1], 6)),
        "printer": ("steel", box(17, 4, 30, 22, 3, white) + box(4, 21, 56, 27, 7, "url(#g)") + dot(51, 29, 3, tone["green"][1]) + box(15, 36, 34, 24, 3, white) + line("M22 44h20M22 51h14", tone["paper"][2], 3)),
        "devices": ("green", line("M22 4v10M32 4v10M42 4v10M22 50v10M32 50v10M42 50v10M4 22h10M4 32h10M4 42h10M50 22h10M50 32h10M50 42h10", slate[1], 4) + box(11, 11, 42, 42, 8, "url(#g)") + box(22, 22, 20, 20, 4, white) + dot(32, 32, 4, tone["green"][2])),
        "welcome": ("dusk", box(4, 8, 56, 40, 7, slate[1]) + fill("M9 13h46v30H9Z", "url(#g)") + line("M20 37l6-16 6 16M22 32h8", white, 3.5) + line("M37 37l3.500-9 3.500 9M38 34h5", white, 2.5) + box(20, 52, 24, 6, 3, slate[1])),
        "licence": ("gold", fill("M20 36 14 61l18-8 18 8-6-25Z", tone["coral"][1]) + dot(32, 25, 21, "url(#g)") + dot(32, 25, 14, white) + line("M26 25l4.500 5 8-9", tone["gold"][2])),
    }


def drawing(face, name):
    tone, body = objects(face)[name]
    light, deep, _ = TONES[face][tone]
    return svg(f'<linearGradient id="g" x1="0" y1="0" x2=".4" y2="1"><stop offset="0" stop-color="{light}"/><stop offset="1" stop-color="{deep}"/></linearGradient>', body)


# An object, and every name under which programs ask for it.
APPS = [
    ("files", "wisos-files system-file-manager org.kde.dolphin file-manager"),
    ("archives", "wisos-archives ark org.kde.ark"),
    ("player", "wisos-player"),
    ("pictures", "wisos-pictures gwenview org.kde.gwenview"),
    ("documents", "wisos-documents okular org.kde.okular"),
    ("text", "wisos-text kate org.kde.kate kwrite"),
    ("clock", "wisos-clock preferences-system-time"),
    ("calendar", "wisos-calendar office-calendar korganizer"),
    ("notes", "wisos-notes"),
    ("devices", "wisos-devices"),
    ("calculator", "wisos-calculator accessories-calculator kcalc org.kde.kcalc"),
    ("terminal", "wisos-terminal utilities-terminal konsole org.kde.konsole"),
    ("screenshot", "wisos-screenshot spectacle org.kde.spectacle applets-screenshooter"),
    ("store", "plasmadiscover org.kde.discover muondiscover system-software-install"),
    ("scanner", "org.kde.skanlite skanlite scanner"),
    ("disks", "partitionmanager org.kde.partitionmanager"),
    ("space", "filelight org.kde.filelight"),
    ("monitor", "wisos-monitor utilities-system-monitor org.kde.plasma-systemmonitor ksysguardd"),
    ("messages-log", "utilities-log-viewer org.kde.ksystemlog ksystemlog"),
    ("passwords", "kwalletmanager kwalletmanager2 org.kde.kwalletmanager"),
    ("find", "kfind org.kde.kfind"),
    ("phone", "kdeconnect org.kde.kdeconnect.app"),
    ("phone-screen", "smartphone"),
    ("phone-text", "org.kde.kdeconnect.sms"),
    ("emoji", "preferences-desktop-emoticons org.kde.plasma.emojier"),
    ("undo", "timeshift"),
    ("settings", "wisos-settings preferences-system"),
    ("all-settings", "systemsettings org.kde.systemsettings"),
    ("computer", "computer"),
    ("about", "help-about"),
    ("locked-disk", "drive-harddisk-encrypted"),
    ("remove", "wisos-remove"),
    ("get", "wisos-get"),
    ("data", "network-connect"),
    ("style", "preferences-desktop-theme-global preferences-desktop-theme"),
    ("people", "system-users"),
    ("repair", "tools-wizard"),
    ("history", "view-history-app"),
    ("android", "waydroid Waydroid"),
    ("windows-programs", "application-x-ms-dos-executable"),
    ("backup", "kup"),
    ("connect", "wisos-move-in"),
    ("printer", "printer system-config-printer"),
    ("welcome", "wisos-welcome"),
    ("licence", "documentinfo-app wisos-licences"),
]
PLACES = [
    (None, "folder inode-directory folder-open"), ("documents", "folder-documents"), ("get", "folder-download folder-downloads"),
    ("music", "folder-music folder-sound"), ("pictures", "folder-pictures folder-images folder-image"),
    ("videos", "folder-videos folder-video"), ("people", "folder-publicshare folder-public"), ("style", "folder-templates"),
    ("computer", "user-desktop folder-desktop"), ("w", "user-home folder-home"),
]


def symbol(name, paint):
    out = []
    for part in SYMBOLS[name]:
        kind, path = part.split(" ", 1)
        if kind == "F":
            out.append(f'<path d="{path}" fill="{paint}"/>')
        else:
            out.append(f'<path d="{path}" fill="none" stroke="{paint}" stroke-width="{4.5 if kind == "S" else 3.5}" stroke-linecap="round" stroke-linejoin="round"/>')
    return "".join(out)


def svg(defs, body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><defs>{defs}</defs>{body}</svg>\n'


def folder(face, name):
    plain = drawing(face, "files")
    if name is None:
        return plain
    return plain.replace("</svg>", f'<g transform="translate(13 20.500) scale(.6)">{symbol(name, "#ffffff")}</g></svg>')


# The colours that Files offers for a folder: light, deep, dark.
COLOURS = {
    "red": ("#ff9a8f", "#d8392f", "#8f1f1a"), "orange": ("#ffbf80", "#ee7f1f", "#9a4a08"), "yellow": ("#ffe17a", "#eab022", "#96690a"),
    "green": ("#a8e58c", "#3a9f4f", "#1d6430"), "cyan": ("#8de6ea", "#1a9fae", "#0c626d"), "blue": ("#8cc8ff", "#2a74d8", "#174a94"),
    "violet": ("#b9a6ff", "#6a4bd3", "#402a8c"), "magenta": ("#ffa3d2", "#cf3d8c", "#84205a"), "brown": ("#d9b694", "#8f6241", "#573822"), "grey": ("#d3dae2", "#7f8b99", "#4b5561"),
}


def thick(tone, name):
    """The second kind of folder: one soft, heavy piece with a sheet of paper in it."""
    light, deep, dark = tone
    body = (f'<path d="M6 20q0-8 8-8h10q4 0 6.500 2.500T37 17h13q8 0 8 8v12H6Z" fill="{dark}"/>'
            '<path d="M9 27q0-6 6-6h35q5 0 5 5v12H9Z" fill="#ffffff"/>'
            '<path d="M4 36q0-7 7-7h11q4 0 6.500-2.500T35 24h18q7 0 7 7v17q0 9-9 9H13q-9 0-9-9Z" fill="url(#g)"/>'
            f'<path d="M4 44v4q0 9 9 9h38q9 0 9-9v-4q0 9-9 9H13q-9 0-9-9Z" fill="{dark}" opacity=".45"/>'
            '<path d="M7 35q1-4 5-4h11q4 0 6.500-2.500T36 26h17q4 0 5 4" fill="none" stroke="#ffffff" stroke-width="1.500" stroke-linecap="round" opacity=".55"/>')
    sign = f'<g transform="translate(13.500 21.500) scale(.58)">{symbol(name, "#ffffff")}</g>' if name else ""
    return svg(f'<linearGradient id="g" x1="0" y1="0" x2=".3" y2="1"><stop offset="0" stop-color="{light}"/><stop offset=".55" stop-color="{deep}"/></linearGradient>', body + sign)


def bin_(face, full):
    light, deep, dark = ("#e8eef7", "#9fb0c9", "#64748f") if face == "horizon" else ("#e9f4ef", "#9dc0b6", "#3f6f6c")
    paper = '<path d="M19 15l5-9 9 4 8-6 5 11z" fill="#ffffff" stroke="#b6c3d6"/>' if full else ""
    lid = "M10 15h44" if full else "M10 15h44M26 8h12"
    return svg(f'<linearGradient id="g" x1="0" y1="0" x2=".4" y2="1"><stop offset="0" stop-color="{light}"/><stop offset="1" stop-color="{deep}"/></linearGradient>',
               f'{paper}<path d="M14 18h36l-4 36q-1 6-7 6H25q-6 0-7-6Z" fill="url(#g)"/><path d="M24 27l2 24M32 27v24M40 27l-2 24" stroke="{dark}" stroke-width="3" stroke-linecap="round"/>'
               f'<path d="{lid}" stroke="{dark}" stroke-width="5" stroke-linecap="round"/>')


def family(root, title, face, below):
    shutil.rmtree(root, ignore_errors=True)
    (root / "apps").mkdir(parents=True)
    (root / "places").mkdir()

    def save(kind, names, text):
        first, *others = names.split()
        (root / kind / f"{first}.svg").write_text(text)
        for other in others:
            (root / kind / f"{other}.svg").symlink_to(f"{first}.svg")

    for name, names in APPS:
        save("apps", names, drawing(face, name))
    for name, names in PLACES:
        save("places", names, folder(face, name))
    save("places", "user-trash trash-empty", bin_(face, False))
    save("places", "user-trash-full trash-full", bin_(face, True))
    describe(root, title, f"{below},breeze,hicolor", "apps,places")


def second_folders(root, title, tone, below):
    """Only folders; everything else comes from the family."""
    shutil.rmtree(root, ignore_errors=True)
    (root / "places").mkdir(parents=True)
    for name, names in PLACES:
        first, *others = names.split()
        (root / "places" / f"{first}.svg").write_text(thick(tone, name))
        for other in others:
            (root / "places" / f"{other}.svg").symlink_to(f"{first}.svg")
    for colour, tone in COLOURS.items():
        (root / "places" / f"folder-{colour}.svg").write_text(thick(tone, None))
    describe(root, title, f"{below},breeze,hicolor", "places")


def describe(root, title, below, folders):
    apps = """
[apps]
Size=64
Context=Applications
Type=Scalable
MinSize=16
MaxSize=512
""" if "apps" in folders else ""
    (root / "index.theme").write_text(f"""[Icon Theme]
Name={title}
Comment=The icons of WisOs
Inherits={below}
Directories={folders}
FollowsColorScheme=true
{apps}
[places]
Size=64
Context=Places
Type=Scalable
MinSize=16
MaxSize=512
""")


if __name__ == "__main__":
    out = Path(sys.argv[1])
    # One-coloured signs for lists; the shell paints them in the colour of the text.
    signs = out / "hicolor/scalable/actions"
    signs.mkdir(parents=True, exist_ok=True)
    for name in ("pictures", "style", "people", "computer", "about", "printer", "widgets"):
        body = f'<g transform="translate(-34 -34) scale(2.06)">{symbol(name, "#232629")}</g>'
        (signs / f"wisos-sign-{name}.svg").write_text(svg("", body).replace("<defs></defs>", ""))
    family(out / "WisOs-Waterline", "WisOs Waterline", "waterline", "Fluent-yellow-light")
    # The names only we use must be found in every style.
    for name, names in APPS:
        for one in names.split():
            if one.startswith("wisos-"):
                (out / "hicolor/scalable/apps" / f"{one}.svg").write_text(drawing("waterline", name))
    family(out / "WisOs-Horizon", "WisOs Horizon", "horizon", "Fluent-yellow-light")
    for face in ("waterline", "horizon"):
        name = f"WisOs-{face.title()}"
        second_folders(out / f"{name}-Thick", f"WisOs {face.title()}, thick folders", TONES[face]["blue"], name)
        second_folders(out / f"{name}-Yellow", f"WisOs {face.title()}, thick yellow folders", COLOURS["yellow"], name)
