"""Stands in for the user page: a test account that signs in by itself."""
import os

import libcalamares


def pretty_name():
    return "Create the test account"


def run():
    chroot = libcalamares.utils.target_env_call
    if chroot(["id", "wistos"]) != 0 and chroot(["useradd", "-m", "-s", "/bin/bash", "wistos"]) != 0:
        return "Test account failed", "useradd returned an error"
    root = libcalamares.globalstorage.value("rootMountPoint")
    os.makedirs(f"{root}/etc/sddm.conf.d", exist_ok=True)
    with open(f"{root}/etc/sddm.conf.d/test-autologin.conf", "w", encoding="utf-8") as f:
        f.write("[Autologin]\nUser=wistos\nSession=plasma\n")
    return None
