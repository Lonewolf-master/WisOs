"""Turn the image's installer settings into an unattended version for the test VM."""
import re
import sys

# The stand-in for the disk page keeps the name "partition": the bootloader step
# refuses to load without a module of that name. Calamares uses the first match,
# so the test's folder is searched before the real modules.
REPLACE = {"partition": "partition", "users": "account", "locale": None, "keyboard": None}


def unattended(text, portable=False):
    head, rest = text.split("sequence:", 1)
    steps = re.search(r"- exec:\n((?:\s+- .*\n|\s*#.*\n|\s*\n)+)", rest).group(1)
    names = re.findall(r"^\s+- (\S+)\s*$", steps, re.M)
    if not {"unpackfs", "bootloader", *REPLACE} <= set(names):
        raise ValueError(f"unexpected installer steps: {names}")
    replace, search = dict(REPLACE), "/run/wisos-modules"
    if portable:  # the disk step is what is being tested
        replace["partition"] = "partition"
        search = "/usr/share/wisos/portable/modules, " + search
    names = [replace.get(n, n) for n in names]
    lines = "".join(f"  - {n}\n" for n in names + ["done"] if n)
    branding = re.search(r"^branding:.*$", text, re.M).group(0)
    head = re.sub(r"^modules-search:.*$", f"modules-search: [ {search}, local, /usr/lib/calamares/modules ]",
                  head, flags=re.M)
    return f"{head}sequence:\n- exec:\n{lines}{branding}\nprompt-install: false\ndont-chroot: false\n"


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8") as f:
        result = unattended(f.read(), "portable" in sys.argv[2:])
    with open(sys.argv[1], "w", encoding="utf-8") as f:
        f.write(result)
