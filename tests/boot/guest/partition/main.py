"""Stands in for the disk page: erase /dev/vda and use all of it."""
import os
import subprocess

import libcalamares

DISK = "/dev/vda"


def command(*args, **options):
    return subprocess.run(args, check=True, text=True, capture_output=True, **options).stdout.strip()


def layout(efi):
    if efi:
        return "label: gpt\nsize=512M,type=U\ntype=L\n"
    return "label: dos\ntype=83,bootable\n"


def entry(device, mount_point, fs):
    return {"device": device, "mountPoint": mount_point, "fs": fs, "fsName": fs, "claimed": True,
            "uuid": command("blkid", "-s", "UUID", "-o", "value", device),
            "partuuid": command("blkid", "-s", "PARTUUID", "-o", "value", device)}


def pretty_name():
    return "Prepare the test disk"


def prepare():
    efi = os.path.isdir("/sys/firmware/efi")
    command("sfdisk", "--wipe", "always", DISK, input=layout(efi))
    command("udevadm", "settle")
    root = DISK + ("2" if efi else "1")
    command("mkfs.btrfs", "-qf", root)  # what our partition.conf chooses
    partitions = [entry(root, "/", "btrfs")]
    if efi:
        command("mkfs.vfat", "-F32", DISK + "1")
        partitions.append(entry(DISK + "1", "/boot/efi", "fat32"))
    storage = libcalamares.globalstorage
    storage.insert("partitions", partitions)
    storage.insert("firmwareType", "efi" if efi else "bios")
    storage.insert("bootLoader", {"installPath": "/boot/efi" if efi else DISK})
    storage.insert("packagechooser_style", "side" if efi else "dock")
    storage.insert("packagechooser_features", "android" if efi else "none")
    if efi:
        storage.insert("efiSystemPartition", "/boot/efi")
    return None


def run():
    try:
        return prepare()
    except subprocess.CalledProcessError as error:
        return "Test disk setup failed", f"{error.cmd}: {error.stderr}"
