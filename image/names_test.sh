#!/bin/bash
# Installs our files as a package, as the image does, and then runs the part of the
# image's setup that gives names. Needs root in a throwaway Debian 13.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q --no-install-recommends python3 git >/dev/null
root=/tmp/wisos-names
mkdir -p "$root/DEBIAN"
"$here/assemble.sh" "$root"
rm -r "$root/etc/calamares" "$root/usr/share/applications/calamares-install-debian.desktop"
printf 'Package: wisos-names\nVersion: 1\nArchitecture: all\nMaintainer: WisOs <build@wisos.invalid>\nDescription: test\n' >"$root/DEBIAN/control"
chmod -R u=rwX,go=rX "$root"
chmod 0755 "$root"/usr/bin/* "$root"/usr/lib/wisos/*
dpkg-deb --root-owner-group --build "$root" /tmp/wisos-names.deb >/dev/null
apt-get install -y -q --no-install-recommends /tmp/wisos-names.deb sddm dolphin libpam-kwallet5 grub-common kde-config-sddm >/dev/null
# As live-build does it: a copy instead of the link.
rm /etc/os-release
sed 's/"WisOs"/"Debian GNU\/Linux"/' /usr/lib/os-release >/etc/os-release
part="$(sed -n '/pam_kwallet5.so$/,/^done$/p' "$here/hooks/normal/0500-wisos.hook.chroot")"
grep -q program-names <<<"$part"
sh -exc "$part"
echo "Names are good."
