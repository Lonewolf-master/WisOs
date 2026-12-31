"""The disk step for a portable SSD: erase and encrypt the disk chosen before.

Named "partition" because the installer's starter step asks for that name.
"""
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader

import libcalamares


def pretty_name():
    return "Prepare the external SSD"


def run():
    loader = SourceFileLoader("portable", "/usr/lib/wisos/portable")
    portable = module_from_spec(spec_from_loader("portable", loader))
    loader.exec_module(portable)
    try:
        parts, locked = portable.add() if portable.adding() else portable.erase()
    except portable.Problem as problem:
        return "The SSD could not be prepared", str(problem)
    storage = libcalamares.globalstorage
    storage.insert("partitions", parts)
    storage.insert("wisosLocked", locked)
    storage.insert("wisosNames", [portable.ARCH, portable.GRUB, portable.ENDING])
    storage.insert("firmwareType", "efi")
    storage.insert("bootLoader", {"installPath": "/boot/efi"})
    storage.insert("efiSystemPartition", "/boot/efi")
    return None
