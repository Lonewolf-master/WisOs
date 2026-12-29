#!/bin/bash
# Builds the Windows mode packages. Run as root in a throwaway Debian 13
# container: build.sh OUTPUTFOLDER
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$(realpath -m "${1:?Say where the packages go}")"
commit=972562b3b5b1c2378562a3ff6e08e5fb06811b46
packages=(wildos-ui wildos-rdp wildos-winmode)
export DEBIAN_FRONTEND=noninteractive

# FreeRDP 3.15 in Debian 13 draws only the first picture of each window.
cat >/etc/apt/sources.list.d/backports.sources <<'SOURCES'
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie-backports
Components: main
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
SOURCES
cp "$here/freerdp.pref" /etc/apt/preferences.d/wistos-freerdp.pref
apt-get update -q
apt-get install -y -q --no-install-recommends git ca-certificates python3 build-essential devscripts equivs fakeroot apt-utils

work="$(mktemp -d)"
git -C "$work" init -q source
cd "$work/source"
git remote add origin https://github.com/wildorigins/wildos.git
git sparse-checkout set "${packages[@]/#/packages/}"
git fetch -q --depth 1 --filter=blob:none origin "$commit"
git checkout -q FETCH_HEAD
[[ "$(git rev-parse HEAD)" == "$commit" ]]
python3 "$here/prepare.py" "$PWD"

mkdir -p "$out"
for package in "${packages[@]}"; do
    cd "$work/source/packages/$package"
    mk-build-deps --install --remove --tool "apt-get -y -q --no-install-recommends" debian/control
    # Builds the package and runs its own tests.
    dpkg-buildpackage -us -uc -b
    cp ../"$package"*_*.deb "$out/"
done
cp ../wildos-run_*.deb "$out/"
cp "$work/source/LICENSE" "$out/LICENSE"
rm -f "$out"/*-dbgsym_*.deb
cd "$out"
apt-ftparchive packages . >Packages  # so apt can install from this folder
ls -lh
