#!/bin/bash
# Runs inside a throwaway test VM only. It is never part of the image.
# Makes a portable SSD with the image's own program. Only the questions are
# answered here instead of by a person.
set -u
exec >/dev/ttyS1 2>&1
here="$(cd "$(dirname "$0")" && pwd)"
[[ "$(systemd-detect-virt --vm)" =~ ^(kvm|qemu)$ ]] || { echo "WISOS-INSTALL fail not-a-vm"; exit 1; }
fail() { echo "WISOS-INSTALL fail $*"; exit 1; }
tool=/usr/lib/wisos/portable
# The PC's own list of systems to start. It must stay exactly as it is.
starts() { (cd /sys/firmware/efi/efivars && sha256sum Boot0* BootOrder-*) 2>&1; }

[[ -d "$here/files" ]] && cp -r --no-preserve=ownership "$here/files/." /  # newer than those in a finished ISO
before="$(starts)" clock="$(cat /etc/adjtime 2>&1)"

disks="$($tool list)"
echo "$disks"
read -r path number < <(python3 -c 'import json, sys
every = json.load(sys.stdin)
# On ARM64 the stick itself is a USB disk too. It must be refused.
found = [one for one in every if not one["why_not"]]
assert len(found) == 1 and all("/run/live/medium" in one["mounts"] for one in every if one["why_not"]), every
print(found[0]["path"], found[0]["plugged"])' <<<"$disks") || fail "the list of disks"
[[ "$(lsblk -dno SERIAL "$path")" == WISOSSSD ]] || fail "wrong disk: $path"
if [[ "${2:-}" == add ]]; then
    echo "not the password" | $tool prepare "$path" "$number" add && fail "a wrong password was accepted"
    echo "$1" | $tool prepare "$path" "$number" add || fail "prepare"
else
echo "speed: $($tool speed "$path") MB/s"
echo "a good long password" | $tool prepare /dev/vda "" && fail "the internal disk was accepted"
echo "a good long password" | $tool prepare "$path" 999999 && fail "another disk was accepted"
echo "short" | $tool prepare "$path" "$number" && fail "a short password was accepted"
$tool install true && fail "installed without a choice"
echo "$1" | $tool prepare "$path" "$number" || fail "prepare"
fi

mkdir -p /run/wisos-modules
cp -r "$here/account" "$here/done" /run/wisos-modules/
log=/run/calamares-test.log
limit=1200
if [[ "$(systemd-detect-virt --vm)" == qemu ]]; then limit=9600; fi  # no hardware help
cat >/run/installer.sh <<SH
python3 "$here/settings.py" /etc/calamares/settings.conf portable || exit 1
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME=/root XDG_RUNTIME_DIR=/run calamares -D 8 >"$log" 2>&1 &
for ((i = 0; i < $limit; i += 3)); do
    [[ -e /run/wisos-install-done ]] && break
    grep -qE 'Installation failed|JobError|FATAL|STARTUP: failed modules' "$log" && break
    kill -0 \$! || break
    sleep 3
done
kill \$!; wait
SH
if ! $tool install bash /run/installer.sh; then tail -n 150 "$log"; fail "installer"; fi
[[ -e /dev/mapper/wisos ]] && fail "the SSD is still open"
[[ -e /run/wisos-portable ]] && fail "the password is still in memory"
grep -q 'modules-search:.*portable' /etc/calamares/settings.conf && fail "the normal installer was changed"
[[ "$(starts)" == "$before" ]] || { diff <(echo "$before") <(starts); fail "the PC's list of systems changed"; }
[[ "$(cat /etc/adjtime 2>&1)" == "$clock" ]] || fail "the clock was set"
mkdir -p /run/look && mount -o ro "${path}1" /run/look && find /run/look -type f
sync
echo "WISOS-INSTALL pass"
