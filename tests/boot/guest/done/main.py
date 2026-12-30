"""Last step: tell install.sh that every installer step succeeded."""


def pretty_name():
    return "Report success"


def run():
    with open("/run/wisos-install-done", "w", encoding="utf-8"):
        pass
    return None
