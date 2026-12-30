"""The files of all features together, for tests that look at more than one."""
import atexit
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
_files = None


def files():
    global _files
    if _files is None:
        _files = Path(tempfile.mkdtemp(prefix="wisos-files-"))
        atexit.register(shutil.rmtree, _files, True)
        subprocess.run([ROOT / "image/assemble.sh", _files], check=True)
    return _files
