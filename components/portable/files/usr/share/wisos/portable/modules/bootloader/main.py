"""Puts the starter on the SSD only, where every UEFI PC looks for it."""
import os

import libcalamares

INSTALL = ["grub-install", "--efi-directory=/boot/efi", "--bootloader-id=debian",
           "--uefi-secure-boot", "--force-extra-removable", "--no-nvram"]


def pretty_name():
    return "Make the SSD start by itself"


def run():
    _, grub, ending = libcalamares.globalstorage.value("wisosNames")
    for command in ([*INSTALL, f"--target={grub}"], ["update-grub"]):
        if libcalamares.utils.target_env_call(command) != 0:
            return "The starter could not be installed", " ".join(command)
    folder = libcalamares.globalstorage.value("rootMountPoint") + "/boot/efi/EFI/BOOT"
    names = {name.lower(): name for name in os.listdir(folder)}
    if not {f"boot{ending}.efi", f"grub{ending}.efi"} <= names.keys():
        return "The starter could not be installed", f"Only found: {sorted(names)}"
    # Both kinds of processor read the same file, so it must choose.
    if libcalamares.utils.target_env_call(["/usr/lib/wisos/starter-choice"]) != 0:
        return "The starter could not be installed", "starter-choice"
    # This helper would add the SSD to the list of systems of each PC.
    if f"fb{ending}.efi" in names:
        os.remove(f"{folder}/{names[f'fb{ending}.efi']}")
    return None
