#!/usr/bin/env python3
"""Draws the pictures for the screens before the desktop, in Waterline's colours.

  start_pictures.py FONT OUT_FOLDER     FONT: Atkinson Hyperlegible Bold (SIL OFL)

There is no logo of WisOs yet. Until then the W of Waterline stands for it: a new
logo only replaces mark.png and word.png. Needs python3-pil; not part of the image.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

NIGHT, DEEP = (6, 28, 34), (11, 48, 56)
WATER, FLOOR = (15, 66, 72), (8, 34, 41)
MIST, TEAL = (234, 242, 236), (63, 184, 166)
BIG = 4  # drawn larger, then made smaller: smooth edges


def mix(a, b, part):
    return tuple(round(x + (y - x) * part) for x, y in zip(a, b))


def mark(width):
    """The W of Waterline's line: the same path, 28 by 20."""
    k = width * BIG / 28
    size = (width * BIG, round(20 * k))
    mask = Image.new("L", size, 0)
    draw, points = ImageDraw.Draw(mask), [(x * k, y * k) for x, y in ((3, 3), (8.6, 17), (14, 7), (19.4, 17), (25, 3))]
    half = 1.9 * k
    # One round brush along the path: no corners where the strokes meet.
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        for step in range(301):
            x, y = x1 + (x2 - x1) * step / 300, y1 + (y2 - y1) * step / 300
            draw.ellipse((x - half, y - half, x + half, y + half), fill=255)
    colour = Image.new("RGB", (1, size[1]))
    for y in range(size[1]):
        colour.putpixel((0, y), mix(MIST, TEAL, y / size[1]))
    picture = colour.resize(size)
    picture.putalpha(mask)
    return picture.resize((width, round(size[1] / BIG)), Image.LANCZOS)


def mirrored(picture, strength):
    """What the water gives back: upside down, softer with the depth."""
    turned = picture.transpose(Image.FLIP_TOP_BOTTOM).filter(ImageFilter.GaussianBlur(1.6))
    alpha = turned.getchannel("A")
    fade = Image.new("L", (1, turned.height))
    for y in range(turned.height):
        fade.putpixel((0, y), round(255 * strength * (1 - y / turned.height)))
    turned.putalpha(Image.composite(fade.resize(turned.size), Image.new("L", turned.size, 0), alpha))
    return turned


def word(font, size, text="WisOs", colour=MIST):
    letters = ImageFont.truetype(font, size * BIG)
    left, top, right, bottom = letters.getbbox(text)
    picture = Image.new("RGBA", (right - left + 8 * BIG, bottom - top + 8 * BIG), (*colour, 0))
    ImageDraw.Draw(picture).text((4 * BIG - left, 4 * BIG - top), text, font=letters, fill=(*colour, 255))
    return picture.resize((picture.width // BIG, picture.height // BIG), Image.LANCZOS)


def water(height):
    """One column of water with its bright edge. The screen stretches it."""
    picture = Image.new("RGB", (1, height))
    for y in range(height):
        picture.putpixel((0, y), TEAL if y < 2 else mix(WATER, FLOOR, min(1, y / (height * 0.8))))
    return picture


def swell(width, height):
    """The wave in the middle, where the time rests on the desktop later."""
    w, h = width * BIG, height * BIG
    below = 3 * BIG
    picture = Image.new("RGBA", (w, h + below), (*WATER, 0))
    draw = ImageDraw.Draw(picture)

    def level(x):
        side = min(x, w - x) / (w * 0.34)
        side = max(0.0, min(1.0, side))
        return h - (h - 2 * BIG) * (side * side * (3 - 2 * side))

    edge = [(x, level(x)) for x in range(w + 1)]
    draw.polygon([*edge, (w, h + below), (0, h + below)], fill=(*WATER, 255))
    draw.line([(x, y + BIG) for x, y in edge], fill=(*TEAL, 255), width=2 * BIG)
    return picture.resize((width, height + 3), Image.LANCZOS)


def glint(width, height):
    picture = Image.new("RGBA", (width, height), (255, 255, 255, 0))
    for x in range(width):
        along = 1 - abs(2 * x / (width - 1) - 1)
        for y in range(height):
            across = 1 - abs(2 * y / (height - 1) - 1)
            picture.putpixel((x, y), (214, 255, 246, round(255 * along ** 2 * across)))
    return picture


def field(width, height):
    picture = Image.new("RGBA", (width * BIG, height * BIG), (0, 0, 0, 0))
    ImageDraw.Draw(picture).rounded_rectangle((BIG, BIG, width * BIG - BIG, height * BIG - BIG), 14 * BIG, fill=(6, 28, 34, 235), outline=(*TEAL, 255), width=2 * BIG)
    return picture.resize((width, height), Image.LANCZOS)


def dot(size):
    picture = Image.new("RGBA", (size * BIG, size * BIG), (*MIST, 0))
    ImageDraw.Draw(picture).ellipse((0, 0, size * BIG - 1, size * BIG - 1), fill=(*MIST, 255))
    return picture.resize((size, size), Image.LANCZOS)


def scene(size, parts, line, top, with_word=True):
    """Everything together, standing still: for the boot menu, which cannot move."""
    width, height = size
    picture = Image.new("RGB", (1, height))
    for y in range(height):
        picture.putpixel((0, y), mix(NIGHT, DEEP, y / height))
    picture = picture.resize(size)
    picture.paste(parts["water"].resize((width, height - line)), (0, line))
    middle = width // 2
    for name, y in (("swell", line - parts["swell"].height + 3), ("mark", top), ("mirror", line + 10), *((("word", line + 134),) if with_word else ())):
        picture.paste(parts[name], (middle - parts[name].width // 2, y), parts[name])
    return picture


def parts(font):
    w = mark(150)
    return {"mark": w, "mirror": mirrored(w, 0.28), "word": word(font, 30), "water": water(600), "swell": swell(460, 22),
            "glint": glint(260, 5), "field": field(360, 48), "dot": dot(10)}


if __name__ == "__main__":
    font, out = sys.argv[1], Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    made = parts(font)
    for name, picture in made.items():
        picture.save(out / f"{name}.png", optimize=True)
    scene((1920, 1080), made, 340, 190, False).save(out / "menu.png", optimize=True)
    scene((1280, 800), made, 430, 290).save(out / "example.png", optimize=True)
