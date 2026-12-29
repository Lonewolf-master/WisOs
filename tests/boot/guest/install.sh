#!/bin/bash
# Runs inside a throwaway test VM only. It is never part of the image.
# Erases /dev/vda and installs WistOS there with the image's own installer
# steps. Only the pages a person fills in are replaced by fixed answers.
set -u
exec >/dev/ttyS1 2>&1
here="$(cd "$(dirname "$0")" && pwd)"
[[ "$(systemd-detect-virt --vm)" =~ ^(kvm|qemu)$ ]] || { echo "WISTOS-INSTALL fail not-a-vm"; exit 1; }

mkdir -p /run/wistos-modules
cp -r "$here/partition" "$here/account" "$here/done" /run/wistos-modules/
python3 "$here/settings.py" /etc/calamares/settings.conf || { echo "WISTOS-INSTALL fail settings"; exit 1; }

log=/run/calamares-test.log
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME=/root XDG_RUNTIME_DIR=/run \
    calamares -D 8 >"$log" 2>&1 &
pid=$!
for ((i = 0; i < 840; i += 3)); do
    if [[ -e /run/wistos-install-done ]]; then
        sync
        echo "WISTOS-INSTALL pass"
        exit 0
    fi
    if grep -qE 'Installation failed|JobError|FATAL|STARTUP: failed modules' "$log" || ! kill -0 "$pid" 2>/dev/null; then break; fi
    sleep 3
done
tail -n 120 "$log"
echo "WISTOS-INSTALL fail"
