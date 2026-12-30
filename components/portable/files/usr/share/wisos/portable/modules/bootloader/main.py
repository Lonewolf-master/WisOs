"""Puts the starter on the SSD only, where every UEFI PC looks for it."""
import os

import libcalamares

INSTALL = ["grub-install", "--target=x86_64-efi", "--efi-directory=/boot/efi", "--bootloader-id=debian",
           "--uefi-secure-boot", "--force-extra-removable", "--no-nvram"]


def pretty_name():
    return "Make the SSD start by itself"


def run():
    for command in (INSTALL, ["update-grub"]):
        if libcalamares.utils.target_env_call(command) != 0:
            return "The starter could not be installed", " ".join(command)
    folder = libcalamares.globalstorage.value("rootMountPoint") + "/boot/efi/EFI/BOOT"
    names = {name.lower(): name for name in os.listdir(folder)}
    if not {"bootx64.efi", "grubx64.efi"} <= names.keys():
        return "The starter could not be installed", f"Only found: {sorted(names)}"
    # This helper would add the SSD to the list of systems of each PC.
    if "fbx64.efi" in names:
        os.remove(f"{folder}/{names['fbx64.efi']}")
    return None
