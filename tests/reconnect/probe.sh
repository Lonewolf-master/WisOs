#!/bin/bash
# An experiment, not a part of WisOs: can work on an encrypted disk pause when the
# disk is unplugged, and go on when it is back? Uses a pretend disk in memory.
# Not covered: a real SSD that forgets what it had not stored yet when its power goes.
set -euo pipefail
trap 'echo "FAIL: stopped at line $LINENO"; dmesg | tail -25' ERR
[[ "${GITHUB_ACTIONS:-}" == true && $EUID == 0 ]] || { echo "Runs as root on GitHub only."; exit 1; }
modprobe scsi_debug dev_size_mb=2048 lbpu=1
modprobe dm_multipath
modprobe dm_service_time
udevadm settle

pretend() { # The pretend disk's present name. It gets another one each time it is plugged in.
    # Straight from the kernel: udev may itself be waiting for the missing disk.
    local model
    for model in /sys/block/sd*/device/model; do
        if grep -qs scsi_debug "$model"; then
            model="${model#/sys/block/}"
            echo "${model%%/*}"
            return
        fi
    done
}
layout() { # With no way to the disk, everything waits instead of failing.
    local size=$1 number=$2
    echo "0 $size multipath 1 queue_if_no_path 0 1 1 service-time 0 1 1 $number 1"
}
disk="$(pretend)"
[[ -n "$disk" ]] || { echo "FAIL: no pretend disk"; exit 1; }
size="$(blockdev --getsz "/dev/$disk")"
echo "pretend disk $disk, $size sectors"
dmsetup create ssd --table "$(layout "$size" "$(cat "/sys/block/$disk/dev")")"
echo -n "only a test" >/run/key
cryptsetup luksFormat -q --type luks2 --pbkdf-memory 65536 --key-file /run/key /dev/mapper/ssd
cryptsetup open --key-file /run/key /dev/mapper/ssd inside
mkfs.btrfs -q /dev/mapper/inside
mkdir -p /mnt/inside && mount /dev/mapper/inside /mnt/inside

cat >/run/writer.py <<'P'
import hashlib, os
n = 0
while not os.path.exists("/run/stop"):
    data = os.urandom(200_000)
    with open(f"/mnt/inside/{n % 2000}", "wb") as out:
        out.write(hashlib.sha256(data).hexdigest().encode() + data)
        out.flush()
        os.fsync(out.fileno())
    n += 1
    with open("/run/count", "w") as out:
        out.write(str(n))
P
python3 /run/writer.py &
writer=$!
sleep 3
for round in 1 2 3 4 5; do
    echo 1 >"/sys/block/$disk/device/delete"
    sleep 2
    paused="$(cat /run/count)"
    sleep 4
    kill -0 $writer || { echo "FAIL: writing broke off in round $round"; dmesg | tail -20; exit 1; }
    [[ "$(cat /run/count)" == "$paused" ]] || { echo "FAIL: writing went on without a disk"; exit 1; }
    for scan in /sys/class/scsi_host/*/scan; do echo "- - -" >"$scan"; done
    for ((wait = 0; wait < 20; wait++)); do
        disk="$(pretend)"
        [[ -z "$disk" ]] || break
        sleep 0.5
    done
    [[ -n "$disk" ]] || { echo "FAIL: the disk did not come back"; exit 1; }
    timeout 20 dmsetup suspend --noudevsync --noflush --nolockfs ssd
    timeout 20 dmsetup reload ssd --table "$(layout "$size" "$(cat "/sys/block/$disk/dev")")"
    timeout 20 dmsetup resume --noudevsync ssd
    sleep 4
    now="$(cat /run/count)"
    echo "round $round: paused at $paused, back as $disk, now at $now"
    ((now > paused + 1)) || { echo "FAIL: writing did not go on"; dmesg | tail -20; exit 1; }
done
touch /run/stop
wait $writer
sync
echo 3 >/proc/sys/vm/drop_caches
python3 - <<'P'
import hashlib, pathlib
files = list(pathlib.Path("/mnt/inside").iterdir())
bad = [f.name for f in files if (d := f.read_bytes())[:64] != hashlib.sha256(d[64:]).hexdigest().encode()]
print(f"{len(files)} files, damaged: {bad}")
raise SystemExit(bool(bad) or not files)
P
btrfs scrub start -B /mnt/inside
btrfs device stats --check /mnt/inside
echo "PASS"
