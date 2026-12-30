"""Stands in for the user page: a test account that signs in by itself."""
import os

import libcalamares


def pretty_name():
    return "Create the test account"


def run():
    chroot = libcalamares.utils.target_env_call
    if chroot(["id", "wisos"]) != 0 and chroot(["useradd", "-m", "-s", "/bin/bash", "wisos"]) != 0:
        return "Test account failed", "useradd returned an error"
    storage = libcalamares.globalstorage
    for name, answer in (("packagechooser_style", "side"), ("packagechooser_features", "android")):
        if not storage.contains(name):  # the portable test has no stand-in for the disk page
            storage.insert(name, answer)
    root = storage.value("rootMountPoint")
    os.makedirs(f"{root}/etc/sddm.conf.d", exist_ok=True)
    with open(f"{root}/etc/sddm.conf.d/test-autologin.conf", "w", encoding="utf-8") as f:
        f.write("[Autologin]\nUser=wisos\nSession=plasma\n")
    return None
