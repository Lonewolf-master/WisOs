"""Last step: tell install.sh that every installer step succeeded."""


def pretty_name():
    return "Report success"


def run():
    with open("/run/wistos-install-done", "w", encoding="utf-8"):
        pass
    return None
