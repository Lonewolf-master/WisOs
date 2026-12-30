"""Settings of a portable WisOs, and the packages of its starter.

Takes the place of Debian's step of the same name. That one also looks for
other systems on the PC's own disks.
"""
import os

import libcalamares

# Kept for later updates of the starter too: they must never write to the list
# of systems of whatever PC the SSD is plugged into.
ANSWERS = """grub-efi-amd64 grub2/update_nvram boolean false
grub-efi-amd64 grub2/force_efi_extra_removable boolean true
"""
FILES = {
    "etc/default/grub.d/wisos-portable.cfg": "# Do not look at the disks of the PC.\nGRUB_DISABLE_OS_PROBER=true\n",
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
    locked = next(part for part in storage.value("partitions") if "luksMapperName" in part)
    with open(f"{root}/etc/crypttab", "w", encoding="utf-8") as file:
        file.write(f"{locked['luksMapperName']} UUID={locked['luksUuid']} none luks,discard\n")
    for command, text in ((["debconf-set-selections"], ANSWERS),
                          (["env", "DEBIAN_FRONTEND=noninteractive", "apt-get", "-y", "install", "grub-efi", "shim-signed"], "")):
        if target.target_env_call(command, text) != 0:
            return "The starter could not be prepared", " ".join(command)
    return None
