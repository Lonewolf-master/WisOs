#!/bin/bash
# Earlier versions of files, with the real Snapper on a real Btrfs disk at /home.
# Runs as root in a throw-away Debian. Never run it on a PC in use.
set -euo pipefail
[[ -e /.dockerenv ]] || { echo "only inside a throw-away container" >&2; exit 2; }
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
apt-get update -qq
apt-get install -y -qq --no-install-recommends snapper btrfs-progs python3 libglib2.0-bin util-linux >/dev/null
from=/wisos/components/files-history/files
install -D -m 0755 "$from/usr/lib/wisos/earlier" /usr/lib/wisos/earlier
install -D -m 0755 "$from/usr/lib/wisos/earlier-versions" /usr/lib/wisos/earlier-versions
useradd -m -s /bin/bash ada
useradd -m -s /bin/bash bob
as() { runuser -u ada -- env HOME=/home/ada "$@"; }
failed=""
check() { local what="$1"; shift; if "$@"; then echo "yes  $what"; else echo "NO   $what"; failed=1; fi; }
not() { ! "$@"; }

/usr/lib/wisos/earlier-versions prepare
/usr/lib/wisos/earlier-versions prepare
check "preparing twice is fine" test -e /etc/snapper/configs/home
snapper --no-dbus -c home get-config
as sh -c 'echo first > ~/letter.txt; echo big > ~/.cache/big; mkdir -p ~/work; echo plan > ~/work/plan.txt'
runuser -u bob -- sh -c 'echo secret > ~/diary.txt; chmod 600 ~/diary.txt'
/usr/lib/wisos/earlier-versions now
/usr/lib/wisos/earlier-versions now
check "asking twice makes one picture" test "$(find /home/.snapshots -maxdepth 1 -name '[0-9]*' | wc -l)" = 1
check "nothing to show while the file is the same" test -z "$(as /usr/lib/wisos/earlier list /home/ada/letter.txt)"
as sh -c 'sleep 1; echo second > ~/letter.txt; rm ~/work/plan.txt'
as /usr/lib/wisos/earlier list /home/ada/letter.txt
check "one earlier version" test "$(as /usr/lib/wisos/earlier list /home/ada/letter.txt | wc -l)" = 1
number="$(as /usr/lib/wisos/earlier list /home/ada/letter.txt | cut -f1)"
as /usr/lib/wisos/earlier back /home/ada/letter.txt "$number"
check "the earlier version is back" grep -qx first /home/ada/letter.txt
check "today's file is in the wastebasket" grep -rqx second /home/ada/.local/share/Trash/files
check "it still belongs to the user" test "$(stat -c %U /home/ada/letter.txt)" = ada
check "a deleted file is still in the earlier folder" as grep -qx plan "/home/.snapshots/$number/snapshot/ada/work/plan.txt"
check "large changing folders are left out" test ! -e "/home/.snapshots/$number/snapshot/ada/.cache/big"
check "the user cannot delete a picture" not as sh -c "rm -rf /home/.snapshots/$number/snapshot/ada/letter.txt 2>/dev/null"
check "the user cannot delete it as a Btrfs part" not as sh -c "btrfs subvolume delete /home/.snapshots/$number/snapshot >/dev/null 2>&1"
check "one user cannot read the other's file" not as sh -c "cat /home/.snapshots/$number/snapshot/bob/diary.txt 2>/dev/null"
check "old pictures are cleaned up without a fault" snapper --no-dbus -c home cleanup timeline
# WisOs goes back to a time before Snapper was set up; /home does not go back.
rm /etc/snapper/configs/home
sed -i 's/^SNAPPER_CONFIGS=.*/SNAPPER_CONFIGS=""/' /etc/default/snapper
/usr/lib/wisos/earlier-versions prepare
check "after going back, the earlier versions are still there" grep -qx first "/home/.snapshots/$number/snapshot/ada/letter.txt"
rm -f /run/wisos-earlier-versions
/usr/lib/wisos/earlier-versions now
check "after going back, new pictures are made" test "$(find /home/.snapshots -maxdepth 1 -name '[0-9]*' | wc -l)" -gt 1
check "nothing is left lying about" test ! -e /home/.snapshots-kept
if [[ -n "$failed" ]]; then echo "NOT PASSED"; exit 1; fi
echo PASSED
