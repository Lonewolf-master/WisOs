"""Puts a repair system on the SSD: a copy of the stick, in a part of its own."""
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader

import libcalamares


def pretty_name():
    return "Add the repair system. This takes some minutes"


def run():
    loader = SourceFileLoader("portable", "/usr/lib/wisos/portable")
    portable = module_from_spec(spec_from_loader("portable", loader))
    loader.exec_module(portable)
    try:
        root = libcalamares.globalstorage.value("rootMountPoint")
        portable.share_files(root)
        portable.add_repair(root)
    except (portable.Problem, OSError) as problem:
        return "The repair system could not be added", str(problem)
    return None
