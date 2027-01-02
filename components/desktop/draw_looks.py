#!/usr/bin/env python3
"""Draws the colours and window frames of WisOs for the programs that are not our own.

Each design has a light and a dark one: colours in usr/share/color-schemes (read by every
KDE program) and a frame in usr/share/aurorae/themes (read by KDE's window manager).
The colours are those of Theme.qml. Run it again after changing them; the result is kept
in the project, so the image needs nothing of this.
"""
import sys
from pathlib import Path

FILES = Path(__file__).resolve().parent / "files/usr/share"
# water: surface, view: where lists and texts stand, dip: buttons, text, soft: quieter words, accent
LOOKS = {
    "WisOsWaterlineLight": {"name": "WisOs Waterline", "water": "#eaf2ec", "view": "#f7fbf8", "dip": "#dbe8e0", "text": "#0b3038", "soft": "#4b6b6c", "accent": "#0f766e", "on": "#ffffff", "edge": "#c5d6cc"},
    "WisOsWaterlineDark": {"name": "WisOs Waterline dark", "water": "#0d3138", "view": "#0a282e", "dip": "#17444b", "text": "#eaf2ec", "soft": "#9dbdb7", "accent": "#3fb8a6", "on": "#06222a", "edge": "#2a5960"},
    "WisOsHorizonLight": {"name": "WisOs Horizon", "water": "#f6f8fc", "view": "#ffffff", "dip": "#e6ebf4", "text": "#131a2b", "soft": "#4f5b73", "accent": "#0b6bcb", "on": "#ffffff", "edge": "#ccd6e6"},
    "WisOsHorizonDark": {"name": "WisOs Horizon dark", "water": "#161d2e", "view": "#111726", "dip": "#26304a", "text": "#f6f8fc", "soft": "#a9b6cc", "accent": "#7fc0ff", "on": "#0c1424", "edge": "#36435f"},
}
# Room for the shadow, height of the title, roundness of its corners.
PAD, TITLE, ROUND = 26, 36, 14


def numbers(colour):
    return ",".join(str(int(colour[i:i + 2], 16)) for i in (1, 3, 5))


def colours(look):
    dark = "Dark" in look["id"]
    bad, warn, good = ("#ff9a8f", "#ffc061", "#86d47f") if dark else ("#b3261e", "#8a5200", "#256f2a")

    def group(name, back, other, text=look["text"], soft=look["soft"], accent=look["accent"]):
        pairs = {"BackgroundNormal": back, "BackgroundAlternate": other, "ForegroundNormal": text, "ForegroundInactive": soft,
                 "ForegroundActive": accent, "ForegroundLink": accent, "ForegroundVisited": soft, "ForegroundNegative": bad,
                 "ForegroundNeutral": warn, "ForegroundPositive": good, "DecorationFocus": look["accent"], "DecorationHover": look["accent"]}
        return f"[Colors:{name}]\n" + "".join(f"{key}={numbers(value)}\n" for key, value in pairs.items())

    water, view, dip = look["water"], look["view"], look["dip"]
    chosen = group("Selection", look["accent"], look["accent"], look["on"], look["on"], look["on"])
    for key in ("Negative", "Neutral", "Positive"):
        chosen = "".join(f"Foreground{key}={numbers(look['on'])}\n" if line.startswith(f"Foreground{key}=") else line for line in chosen.splitlines(True))
    return "\n".join([
        "[ColorEffects:Disabled]\nColor=56,56,56\nColorAmount=0\nColorEffect=0\nContrastAmount=0.65\nContrastEffect=1\nIntensityAmount=0.1\nIntensityEffect=2\n",
        "[ColorEffects:Inactive]\nChangeSelectionColor=false\nEnable=false\n",
        group("Button", dip, water), group("Complementary", water, view), group("Header", water, view), chosen,
        group("Tooltip", water, view), group("View", view, water), group("Window", water, view),
        f"[General]\nColorScheme={look['id']}\nName={look['name']}\nshadeSortColumn=true\n",
        "[KDE]\ncontrast=4\n",
        "[WM]\n" + "".join(f"{key}={numbers(value)}\n" for key, value in {
            "activeBackground": water, "activeBlend": water, "activeForeground": look["text"],
            "inactiveBackground": water, "inactiveBlend": water, "inactiveForeground": look["soft"]}.items()),
    ])


def frame(look):
    """Nine pieces for each state. The shadow is part of the pieces; corners below are square, as the window is."""
    p, r, t = PAD, ROUND, TITLE
    side = p + r
    parts, x0 = [], 0
    for state, force in (("decoration", 0.34), ("decoration-inactive", 0.18)):
        stops = "".join(f'<stop offset="{at}" stop-color="#000" stop-opacity="{force * (1 - at) ** 2:.3f}"/>' for at in (0, 0.25, 0.5, 0.75, 1))
        g = state.replace("decoration", "s")
        # Around the round corners the shadow starts at their edge, not at their middle.
        bent = "".join(f'<stop offset="{(r + at * p) / side:.3f}" stop-color="#000" stop-opacity="{force * (1 - at) ** 2:.3f}"/>' for at in (0, 0.25, 0.5, 0.75, 1))
        xs, ys = (x0, x0 + side + 4, x0 + side + 24), (0, t + p + 4, t + p + 24)
        top, low = ys[0], ys[2]
        right = xs[2]
        defs = [
            f'<radialGradient id="{g}tl" gradientUnits="userSpaceOnUse" cx="{xs[0] + side}" cy="{side}" r="{side}">{bent}</radialGradient>',
            f'<radialGradient id="{g}tr" gradientUnits="userSpaceOnUse" cx="{right}" cy="{side}" r="{side}">{bent}</radialGradient>',
            f'<radialGradient id="{g}bl" gradientUnits="userSpaceOnUse" cx="{xs[0] + p}" cy="{low + 1}" r="{p}">{stops}</radialGradient>',
            f'<radialGradient id="{g}br" gradientUnits="userSpaceOnUse" cx="{right + r}" cy="{low + 1}" r="{p}">{stops}</radialGradient>',
            f'<linearGradient id="{g}t" gradientUnits="userSpaceOnUse" x1="0" y1="{p}" x2="0" y2="0">{stops}</linearGradient>',
            f'<linearGradient id="{g}b" gradientUnits="userSpaceOnUse" x1="0" y1="{low + 1}" x2="0" y2="{low + 1 + p}">{stops}</linearGradient>',
            f'<linearGradient id="{g}l" gradientUnits="userSpaceOnUse" x1="{xs[0] + p}" y1="0" x2="{xs[0]}" y2="0">{stops}</linearGradient>',
            f'<linearGradient id="{g}r" gradientUnits="userSpaceOnUse" x1="{right + r}" y1="0" x2="{right + side}" y2="0">{stops}</linearGradient>',
        ]

        def box(x, y, w, h, fill):
            return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}"/>'

        water, edge = look["water"], look["edge"]
        L, R = xs[0], right
        high = t + p
        pieces = {
            "topleft": box(L, top, side, side, f"url(#{g}tl)") + box(L, side, p, high - side, f"url(#{g}l)")
            + f'<path d="M{L + p} {high}V{side}a{r} {r} 0 0 1 {r} -{r}V{high}Z" fill="{water}"/>',
            "top": box(xs[1], top, 16, p, f"url(#{g}t)") + box(xs[1], p, 16, t, water),
            "topright": box(R, top, side, side, f"url(#{g}tr)") + box(R + r, side, p, high - side, f"url(#{g}r)")
            + f'<path d="M{R} {high}V{p}a{r} {r} 0 0 1 {r} {r}V{high}Z" fill="{water}"/>',
            "left": box(L, ys[1], p, 16, f"url(#{g}l)") + box(L + p, ys[1], r, 16, edge),
            "center": box(xs[1], ys[1], 16, 16, water),
            "right": box(R + r, ys[1], p, 16, f"url(#{g}r)") + box(R, ys[1], r, 16, edge),
            "bottomleft": box(L, low, p, 1, f"url(#{g}l)") + box(L + p, low, r, 1, edge) + box(L, low + 1, p, p, f"url(#{g}bl)") + box(L + p, low + 1, r, p, f"url(#{g}b)"),
            "bottom": box(xs[1], low, 16, 1, edge) + box(xs[1], low + 1, 16, p, f"url(#{g}b)"),
            "bottomright": box(R + r, low, p, 1, f"url(#{g}r)") + box(R, low, r, 1, edge) + box(R + r, low + 1, p, p, f"url(#{g}br)") + box(R, low + 1, r, p, f"url(#{g}b)"),
        }
        parts.append(f'<defs>{"".join(defs)}</defs>' + "".join(f'<g id="{state}-{name}">{what}</g>' for name, what in pieces.items()))
        x0 += 2 * side + 60
    # A large window fills the screen: no shadow and no round corners.
    for state in ("decoration-maximized", "decoration-maximized-inactive"):
        parts.append(f'<rect id="{state}-center" x="{x0}" y="0" width="16" height="16" fill="{look["water"]}"/>')
        x0 += 24
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{x0}" height="{TITLE + 2 * PAD + 30}">{"".join(parts)}</svg>\n'


def button(look, kind):
    """A drop. It fills when the mouse is over it; closing turns warm."""
    signs = {"close": "M8.500 8.500l7 7M15.500 8.500l-7 7", "minimize": "M8 12.500h8", "maximize": "M8.500 8.500h7v7h-7Z", "restore": "M8 10.500h5.500V16H8ZM10.500 10V8H16v5.500h-2"}
    over = ("#e5604d", "#ffffff") if kind == "close" else (look["accent"], look["on"])
    states = {"active": (look["dip"], look["text"]), "inactive": (look["water"], look["soft"]), "hover": over, "hover-inactive": over,
              "pressed": (look["soft"], look["water"]), "pressed-inactive": (look["soft"], look["water"]), "deactivated": (look["water"], look["edge"])}
    made = ""
    for i, (state, (back, line)) in enumerate(states.items()):
        made += (f'<g id="{state}-center" transform="translate({i * 30} 0)"><rect width="24" height="24" fill="#000" fill-opacity="0"/><circle cx="12" cy="12" r="10.500" fill="{back}"/>'
                 f'<path d="{signs[kind]}" fill="none" stroke="{line}" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round"/></g>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{len(states) * 30}" height="24">{made}</svg>\n'


def rules(look):
    return f"""[General]
ActiveTextColor={numbers(look['text'])},255
InactiveTextColor={numbers(look['soft'])},255
UseTextShadow=false
TitleAlignment=Center
TitleVerticalAlignment=Center
LeftButtons=
RightButtons=IAX
Shadow=true
Animation=120

[Layout]
BorderLeft=1
BorderRight=1
BorderBottom=1
TitleEdgeTop=6
TitleEdgeBottom=6
TitleEdgeLeft=12
TitleEdgeRight=10
TitleEdgeTopMaximized=6
TitleEdgeBottomMaximized=6
TitleEdgeLeftMaximized=12
TitleEdgeRightMaximized=10
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight=24
ButtonWidth=24
ButtonHeight=24
ButtonSpacing=6
ButtonMarginTop=0
PaddingTop={PAD}
PaddingBottom={PAD}
PaddingLeft={PAD}
PaddingRight={PAD}
"""


def everything():
    for ident, look in LOOKS.items():
        look = dict(look, id=ident)
        yield f"color-schemes/{ident}.colors", colours(look)
        home = f"aurorae/themes/{ident}"
        yield f"{home}/decoration.svg", frame(look)
        for kind in ("close", "minimize", "maximize", "restore"):
            yield f"{home}/{kind}.svg", button(look, kind)
        yield f"{home}/{ident}rc", rules(look)
        yield f"{home}/metadata.desktop", f"[Desktop Entry]\nName={look['name']}\nComment=The window frame of WisOs\nX-KDE-PluginInfo-Name={ident}\nX-KDE-PluginInfo-License=GPL-3.0-or-later\n"


if __name__ == "__main__":
    for name, text in everything():
        path = FILES / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
    print(f"{len(LOOKS)} looks", file=sys.stderr)
