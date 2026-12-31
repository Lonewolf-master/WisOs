"""Settings of a portable WisOs, and the packages of its starter.

Takes the place of Debian's step of the same name. That one also looks for
other systems on the PC's own disks.
"""
import os

import libcalamares

# Kept for later updates of the starter too: they must never write to the list
# of systems of whatever PC the SSD is plugged into.
ANSWERS = """grub-efi-{0} grub2/update_nvram boolean false
grub-efi-{0} grub2/force_efi_extra_removable boolean true
"""
FILES = {
    "etc/default/grub.d/wisos-portable.cfg": "# Do not look at the disks of the PC.\nGRUB_DISABLE_OS_PROBER=true\n",
    # Otherwise it would also open the volumes of the PC it is plugged into.
    "etc/lvm/lvmlocal.conf": 'devices {\n\tglobal_filter = [ "a|^/dev/mapper/wisos$|", "r|.*|" ]\n}\n',
    # What programs write waits 2 seconds in memory instead of 30, for the same
    # reason as "commit=5" in /usr/lib/wisos/portable.
    "etc/sysctl.d/60-wisos-portable.conf": "vm.dirty_expire_centisecs = 200\nvm.dirty_writeback_centisecs = 100\n",
    "etc/wisos-portable": "This WisOs lives on an external SSD.\n",
}


def pretty_name():
    return "Prepare the starter"


def run():
    storage, target = libcalamares.globalstorage, libcalamares.utils
    root = storage.value("rootMountPoint")
    for name, text in FILES.items():
        os.makedirs(os.path.dirname(f"{root}/{name}"), exist_ok=True)
        with open(f"{root}/{name}", "w", encoding="utf-8") as file:
            file.write(text)
    # An update of the starter writes its file anew, and then runs this too.
    with open(f"{root}/etc/grub.d/04_wisos_choice", "w", encoding="utf-8") as file:
        file.write("#!/bin/sh\nexec /usr/lib/wisos/starter-choice >&2\n")
    os.chmod(f"{root}/etc/grub.d/04_wisos_choice", 0o755)
    with open(f"{root}/etc/crypttab", "w", encoding="utf-8") as file:
        # tries=0: a typing mistake never ends in a technical screen.
        file.write(f"wisos UUID={storage.value('wisosLocked')} none luks,discard,tries=0\n")
    for command, text in ((["debconf-set-selections"], ANSWERS.format(storage.value("wisosNames")[0])),
                          (["env", "DEBIAN_FRONTEND=noninteractive", "apt-get", "-y", "install", "grub-efi", "shim-signed"], "")):
        if target.target_env_call(command, text) != 0:
            return "The starter could not be prepared", " ".join(command)
    return None
