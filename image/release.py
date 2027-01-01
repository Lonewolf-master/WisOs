#!/usr/bin/env python3
"""Reads RELEASES.md. Usage: release.py version|name|about|text|tags

"tags" are the names on Docker Hub: 0.2.0, and 0.2 and "latest", which move on.
"""
import re
import sys
from pathlib import Path

FILE = Path(__file__).resolve().parent.parent / "RELEASES.md"
HEAD = re.compile(r"^## (\d+\.\d+\.\d+) (.+?) \((.+)\)$", re.M)


def releases(text):
    heads = list(HEAD.finditer(text))
    if not heads or len(heads) != len(re.findall(r"^## ", text, re.M)):
        raise ValueError('every release needs a line like "## 0.2.0 Waterline (January 2027)"')
    ends = [one.start() for one in heads[1:]] + [len(text)]
    found = [{"version": one[1], "name": one[2], "when": one[3], "text": text[one.end():end].strip()} for one, end in zip(heads, ends)]
    numbers = [tuple(map(int, one["version"].split("."))) for one in found]
    if numbers != sorted(set(numbers), reverse=True):
        raise ValueError("the newest release must stand on top, and each number only once")
    if not all(one["text"] for one in found):
        raise ValueError("every release must say what is in it")
    return found


def main(what):
    text = FILE.read_text(encoding="utf-8")
    new = releases(text)[0]
    print({
        "version": new["version"],
        "name": new["name"],
        "about": f"WisOs {new['version']} {new['name']}: {new['text'].splitlines()[0]}",
        "tags": f"{new['version']} {new['version'].rsplit('.', 1)[0]} latest",
        "text": "# WisOs\n\nA desktop operating system for everybody, with everything important working offline.\n\n"
                "This is a parcel with the image for a USB stick, not a container to run:\n\n"
                "```\ndocker create --name wisos chidaluwisdomorima/wisos:" + new["version"] + "\n"
                "docker cp wisos:/wisos-amd64.iso .\ndocker rm wisos\n```\n\n"
                + "\n\n".join(f"## {one['version']} {one['name']} ({one['when']})\n{one['text']}" for one in releases(text)),
    }[what])


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("version", "name", "about", "text", "tags"):
        sys.exit(__doc__)
    main(sys.argv[1])
