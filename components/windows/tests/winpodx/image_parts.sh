#!/bin/bash
# Checks everything the image holds for Windows programs, in a clean Debian 13,
# without any Windows. Runs as root in a throwaway container:
#   docker run --rm -v "$PWD:/wisos:ro" -v "$PWD/debs:/debs:ro" debian:trixie /wisos/components/windows/tests/winpodx/image_parts.sh
set -euo pipefail
src=/wisos/platform/common
export DEBIAN_FRONTEND=noninteractive
failed=0
check() {
    local what="$1"
    shift
    if "$@" > /tmp/log 2>&1; then echo "yes  $what"; else echo "NO   $what"; cat /tmp/log; failed=1; fi
}

# The same package sources, version rules and list as the image.
cp $src/archives/backports.list.chroot /etc/apt/sources.list.d/backports.list
cp $src/archives/backports.pref.chroot /etc/apt/preferences.d/backports.pref
apt-get update -qq
grep -v '^#' $src/package-lists/windows.list.chroot | xargs apt-get install -y -qq --no-install-recommends > /tmp/apt.log 2>&1 ||
    { tail -20 /tmp/apt.log; exit 1; }
apt-get install -y -qq --no-install-recommends python3 git ca-certificates udev desktop-file-utils > /tmp/apt.log 2>&1
# Our repaired FreeRDP (components/windows/freerdp.sh), offered the way the image build does it.
if [ -d /debs ]; then
    mkdir /repo && cp /debs/*.deb /repo/ && (cd /repo && apt-get install -y -qq --no-install-recommends dpkg-dev > /dev/null 2>&1 && dpkg-scanpackages . > Packages 2> /dev/null)
    echo 'deb [trusted=yes] file:/repo ./' > /etc/apt/sources.list.d/repo.list
    apt-get update -qq
    apt-get install -y --no-install-recommends freerdp3-x11 freerdp-x11 > /tmp/apt.log 2>&1 || { tail -20 /tmp/apt.log; exit 1; }
fi
ours() { dpkg-query -W -f '${Version}' freerdp-x11 | grep wisos && xfreerdp3 --version; }
/wisos/image/assemble.sh /image
/wisos/components/windows/winpodx.sh /image
cp -r /image/opt/winpodx /opt/
cp /image/usr/local/bin/* /usr/local/bin/
useradd -m person
truncate -s 40000 /home/person/windows.iso
printf CD001 | dd of=/home/person/windows.iso bs=1 seek=32769 conv=notrunc status=none
as_person() { runuser -u person -- env HOME=/home/person PATH=/usr/local/bin:/usr/bin:/bin "$@"; }
newer_freerdp() { dpkg --compare-versions "$(dpkg-query -W -f '${Version}' freerdp3-x11)" ge 3.29; }
# The two .exe files that are allowed are WinPodX's own free tools (MIT).
nothing_from_microsoft() { ! find /image \( -iname '*.iso' -o -iname '*.qcow2' -o -iname '*.vhd*' -o -iname '*.wim' -o -iname '*.esd' -o -iname '*.exe' -o -iname '*.msi' \) | grep -vE '/config/oem/reverse-open/shim/bin/(rcedit|winpodx-reverse-open-shim)\.exe$' | grep .; }
owned_by_root() { ! find /opt/winpodx /usr/local/bin \( ! -user root -o -perm /022 \) ! -type l | grep .; }
dry_run() {
    touch /tmp/kvm && chmod 666 /tmp/kvm
    find /home/person | sort > /tmp/before
    as_person env WISOS_KVM=/tmp/kvm WISOS_ROOM=1 setup-windows-apps install /home/person/windows.iso --dry-run
    find /home/person | sort | diff /tmp/before -
}
refuses_root() { ! setup-windows-apps install /home/person/windows.iso --dry-run; }

check "FreeRDP is the newer version" newer_freerdp
if [ -d /debs ]; then check "FreeRDP has our repair and starts" ours; fi
check "Podman, podman-compose and user numbers are there" sh -c 'command -v podman podman-compose newuidmap pasta xfreerdp3 && grep person /etc/subuid'
check "winpodx --help works for a normal user" as_person winpodx --help
# shellcheck disable=SC2016  # for the inner shell
check "winpodx knows setup, provision, doctor and pod" as_person sh -ec 'for word in setup provision doctor pod; do winpodx $word --help; done'
check "the KVM rule is valid" udevadm verify /image/usr/lib/udev/rules.d/60-wisos-kvm.rules
check "the menu entry is valid" desktop-file-validate /image/usr/share/applications/setup-windows-apps.desktop
check "nothing from Microsoft and no disk is in the image" nothing_from_microsoft
check "only root can change the programs" owned_by_root
check "the setup refuses to run as root" refuses_root
check "a dry run works and changes nothing" dry_run
echo "size: $(du -sh /opt/winpodx | cut -f1) WinPodX"
if [ "$failed" = 0 ]; then echo PASSED; else echo "NOT PASSED"; exit 1; fi
