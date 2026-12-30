"""Last step: every other step succeeded."""


def pretty_name():
    return "Check that the SSD is complete"


def run():
    with open("/run/wisos-portable/done", "w", encoding="utf-8"):
        pass
    return None
