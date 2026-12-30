"""Runs inside the installed WisOs of the power-loss test. First it checks what the
last power cut left behind, then it keeps writing until the power goes again."""
import hashlib
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else "/")
SAVED, SETTING, TYPED = ROOT / "home/wisos/power", ROOT / "etc/wisos-power", ROOT / "home/wisos/typed"


def intact(file):
    data = file.read_bytes()
    return hashlib.sha256(data[64:]).hexdigest().encode() == data[:64]


def save(file, size):
    """Like a careful program: write beside it, wait for the disk, then replace."""
    data, new = os.urandom(size), file.with_name(file.name + ".new")
    with new.open("wb") as out:
        out.write(hashlib.sha256(data).hexdigest().encode() + data)
        out.flush()
        os.fsync(out.fileno())
    new.rename(file)
    folder = os.open(file.parent, os.O_RDONLY)
    os.fsync(folder)
    os.close(folder)


def numbers():
    return sorted(int(file.name) for file in SAVED.iterdir() if file.name.isdigit())


def fine(*command):
    done = subprocess.run(command, capture_output=True, text=True, check=False)
    if done.returncode:
        print(f"WISOS-INFO {' '.join(command)}: {done.stdout[-600:]} {done.stderr[-600:]}", flush=True)
    return done.returncode == 0


def check():
    bad = [f"damaged-{n}" for n in numbers() if not intact(SAVED / str(n))]
    if SETTING.exists() and not intact(SETTING):
        bad.append("damaged-setting")
    if not fine("btrfs", "scrub", "start", "-B", "-r", "/"):  # reads and checks everything
        bad.append("disk-check")
    if not fine("btrfs", "device", "stats", "--check", "/"):
        bad.append("disk-errors")
    if not fine("systemctl", "is-active", "display-manager.service"):
        bad.append("no-desktop")
    failed = subprocess.run(["systemctl", "--failed", "--plain", "--no-legend"], capture_output=True, text=True, check=False).stdout
    return bad + [f"failed-{line.split()[0]}" for line in failed.splitlines()]


def write(rounds=None):
    done = max(numbers(), default=0)
    while rounds is None or rounds > 0:
        done += 1
        save(SAVED / str(done), 200_000)
        save(SETTING, 2_000)
        print(f"WISOS-SAVED {done}", flush=True)  # from here on it must survive
        rounds = rounds and rounds - 1


def typing():
    """Like a simple program that never waits for the disk: how much is lost?"""
    with TYPED.open("w") as out:
        for second in range(1, 600):
            print(second, file=out, flush=True)
            print(f"WISOS-TYPED {second}", flush=True)
            time.sleep(1)


if __name__ == "__main__":
    SAVED.mkdir(parents=True, exist_ok=True)
    problems = check()
    if TYPED.exists():
        print(f"WISOS-TYPED-KEPT {len(TYPED.read_text().splitlines())}", flush=True)
    print(f"WISOS-KEPT {max(numbers(), default=0)} {len(numbers())}", flush=True)
    print(f"WISOS-POWER {'fail ' + ' '.join(problems) if problems else 'pass'}", flush=True)
    if "typing" in sys.argv:
        typing()
    # Much unfinished work beside it, as during an update.
    subprocess.Popen(["sh", "-c", "while :; do cp -r /usr/share/icons /var/tmp/busy; rm -rf /var/tmp/busy; done"])
    write()
