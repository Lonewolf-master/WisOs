#!/bin/bash
# The helper that connects the user's folders inside Android, without Android:
# folders must come back after Android's storage restarts, and what Android
# disconnects may never disconnect the original.
# Runs as root in a throw-away Debian container, with Android's "toybox" tools.
# Usage: share_mounts.sh FILE [late], where FILE is WisOs's android-share. "late":
# the media program's view appears after the one of the apps.
set -uo pipefail
command -v toybox >/dev/null || { apt-get update -qq && apt-get install -y -qq --no-install-recommends toybox; } >/dev/null 2>&1 || exit 1
work="$(mktemp -d)"
mkdir -p "$work/bin"
# Android's own tools: only the ones the helper uses.
for tool in mount grep stat sleep; do ln -s "$(command -v toybox)" "$work/bin/$tool"; done
status=0
say() { if [[ "$1" == 0 ]]; then echo "yes  $2"; else echo "NO   $2"; status=1; fi; }

mount --make-rshared /
mkdir -p /data/media/0/WisOs /mnt/pass_through/0/emulated /mnt/user/0/emulated
mount -t tmpfs data /data
mkdir -p /data/media/0/WisOs
mount -t tmpfs shared /data/media/0/WisOs
for name in Documents "My photos"; do
    mkdir "/data/media/0/WisOs/$name"
    mount -t tmpfs "disk" "/data/media/0/WisOs/$name"
    echo "$name" >"/data/media/0/WisOs/$name/file"
done
# Android's storage: what its media program sees is a second view of the same
# place, and what apps see is a storage of its own. Either can be ready first.
media_view() { mount --bind /data/media /mnt/pass_through/0/emulated; }
app_view() { mount -t tmpfs storage /mnt/user/0/emulated; mkdir -p /mnt/user/0/emulated/0/WisOs; }
if [[ "${2:-}" == late ]]; then app_view; else media_view; app_view; fi
# An app has a view of its own that follows Android's.
unshare --mount --propagation slave sleep 100 &
app=$!
sleep 0.5

sed -n "/<<'HELPER'/,/^HELPER/p" "$1" | sed '1d;$d' >"$work/helper.sh"
PATH="$work/bin:$PATH" sh "$work/helper.sh" >"$work/log" 2>&1 &
helper=$!
if [[ "${2:-}" == late ]]; then sleep 3; media_view; sleep 3; fi

there() {
    local _
    for _ in $(seq "${1:-40}"); do
        if [[ "$(cat "/proc/$app/root/mnt/user/0/emulated/0/WisOs/My photos/file" 2>/dev/null)" == "My photos" &&
            "$(cat /mnt/user/0/emulated/0/WisOs/Documents/file 2>/dev/null)" == Documents ]]; then return 0; fi
        sleep 0.25
    done
    return 1
}
there; say $? "an app sees the folders"
for time in 1 2 3; do
    kill -STOP $helper
    umount -l /mnt/user/0/emulated/0/WisOs
    [[ ! -e /mnt/user/0/emulated/0/WisOs/Documents/file ]]; say $? "restart $time: Android's copy is gone"
    [[ -e /data/media/0/WisOs/Documents/file && -e "/data/media/0/WisOs/My photos/file" ]]; say $? "restart $time: the original is still there"
    kill -CONT $helper
    there 80; say $? "restart $time: the folders are back"
done
[[ "$(grep -c ' /mnt/user/0/emulated/0/WisOs/Documents ' /proc/mounts)" == 1 ]]; say $? "each folder is connected once"
kill $helper $app
[[ $status == 0 ]] || { cat "$work/log"; grep WisOs /proc/self/mountinfo; }
exit $status
