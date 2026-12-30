#!/bin/bash
# Builds Debian's own FreeRDP (from trixie-backports) with one repair, so that
# programs from the Microsoft Store show their whole window.
# Usage: freerdp.sh OUTPUT_FOLDER   Run as root in a throwaway Debian 13.
# Our version number is a little higher than Debian's. The next version from
# Debian is higher again and replaces ours, so security updates keep coming.
set -euo pipefail
out="$1"
patch="$(cd "$(dirname "$0")" && pwd)/patches/freerdp-window-size.patch"
cores="$(nproc)"
export DEBIAN_FRONTEND=noninteractive DEB_BUILD_OPTIONS="nocheck noautodbgsym parallel=$cores"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
printf 'Types: deb deb-src\nURIs: http://deb.debian.org/debian\nSuites: trixie-backports\nComponents: main\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n' > /etc/apt/sources.list.d/freerdp-source.sources
apt-get update -qq
apt-get install -y -qq --no-install-recommends dpkg-dev devscripts equivs patch > "$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
cd "$work"
apt-get source -qq -t trixie-backports freerdp3 > log 2>&1 || { tail -20 log; exit 1; }
cd freerdp3-*/
if grep -q 'burst && !grows' client/X11/xf_rail.c; then
    echo "FreeRDP already has this repair. Remove components/windows/freerdp.sh from the build." >&2
    exit 1
fi
cp "$patch" debian/patches/
echo freerdp-window-size.patch >> debian/patches/series
patch -p1 --fuzz=0 < "$patch"
# Debian 13's own parts where they fit, so the result fits the image too.
apt-get build-dep -y -qq ./ > ../log 2>&1 || apt-get build-dep -y -qq -t trixie-backports ./ > ../log 2>&1 || { tail -20 ../log; exit 1; }
version="$(dpkg-parsechangelog -S Version)+wisos1"
DEBEMAIL=build@wisos.invalid DEBFULLNAME="WisOs build" dch --force-bad-version -v "$version" -D trixie-backports "Show the whole window of Microsoft Store programs."
dpkg-buildpackage -b -uc -us > ../log 2>&1 || { tail -40 ../log; exit 1; }
rm -f /etc/apt/sources.list.d/freerdp-source.sources
mkdir -p "$out"
# Only what the image needs, not the development files.
cp ../freerdp-x11_*.deb ../freerdp3-x11_*.deb ../libfreerdp3-3_*.deb ../libfreerdp-client3-3_*.deb ../libwinpr3-3_*.deb "$out/"
ls -l "$out"
