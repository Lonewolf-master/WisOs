"""Copy and paste between WistOS and Android apps.

Waydroid looks for a module with this name and calls copy() and paste(). Debian
has none, so this is our own. It does nothing until the user turns it on with
"wistos-android clipboard on", and it looks at that switch every time.

It asks KDE's clipboard program (Klipper), which leaves out text that password
managers mark as secret.
"""
import os
from pathlib import Path

LIMIT = 100_000  # letters; Android cannot receive much more than this at once


def _allowed():
    config = os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config"
    return (Path(config) / "wistos/android-clipboard").exists()


def _klipper(method, *values):
    import dbus

    bus = dbus.SessionBus(private=True)
    try:
        klipper = bus.get_object("org.kde.klipper", "/klipper", introspect=False)
        return klipper.get_dbus_method(method, "org.kde.klipper.klipper")(*values, timeout=3)
    finally:
        bus.close()


def copy(text):
    """Android copied something: put it on the clipboard of WistOS."""
    if text and _allowed():
        _klipper("setClipboardContents", text)


def paste():
    """Android wants to paste: give it the clipboard of WistOS."""
    return str(_klipper("getClipboardContents"))[:LIMIT] if _allowed() else ""
