#!/bin/bash
# Builds Quickshell (LGPL-3.0) for Debian 13 from Debian's own newer source.
# Usage: quickshell.sh OUTPUT_FOLDER   Run as root in a throwaway Debian 13.
# The version is a little lower than Debian's, so Debian 14 replaces it by itself.
# Left out: its crash reporter, whose library Debian 13 does not have.
set -euo pipefail
out="$1"
want=0.3.2-1
cores="$(nproc)"
export DEBIAN_FRONTEND=noninteractive DEB_BUILD_OPTIONS="nocheck noautodbgsym parallel=$cores"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# Lowest rank: nothing comes from there unless it is named.
printf 'Package: *\nPin: release n=forky\nPin-Priority: 1\n' >/etc/apt/preferences.d/quickshell-source
printf 'Types: deb deb-src\nURIs: http://deb.debian.org/debian\nSuites: forky\nComponents: main\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n' >/etc/apt/sources.list.d/quickshell-source.sources
apt-get update -qq
apt-get install -y -qq --no-install-recommends dpkg-dev devscripts equivs >"$work/log" 2>&1 || { tail -20 "$work/log"; exit 1; }
cd "$work"
# A fixed version: a newer one is tried first, then written here.
apt-get source -qq "quickshell=$want" >log 2>&1 || { tail -20 log; exit 1; }
cd quickshell-*/
grep -q 'CRASH_HANDLER' CMakeLists.txt || { echo "Quickshell no longer has the CRASH_HANDLER switch." >&2; exit 1; }
sed -i '/^ libcpptrace-dev,$/d' debian/control
sed -i 's/-DNO_PCH=ON/-DNO_PCH=ON -DCRASH_HANDLER=OFF/' debian/rules
grep -q 'CRASH_HANDLER=OFF' debian/rules
apt-get build-dep -y -qq ./ >../log 2>&1 || { tail -20 ../log; exit 1; }
# Descriptions of the newest Wayland protocols: only data, used only while building.
(cd "$work" && apt-get download -qq wayland-protocols/forky && dpkg -i wayland-protocols_*.deb) >../log 2>&1 || { tail -20 ../log; exit 1; }
DEBEMAIL=build@wisos.invalid DEBFULLNAME="WisOs build" dch --force-bad-version -v "$want~wisos1" -D trixie "Build for Debian 13, without the crash reporter."
dpkg-buildpackage -b -uc -us >../log 2>&1 || { grep -nE 'error|Error' ../log | head -20; tail -30 ../log; exit 1; }
rm -f /etc/apt/sources.list.d/quickshell-source.sources /etc/apt/preferences.d/quickshell-source
apt-get update -qq
mkdir -p "$out"
cp ../quickshell_*.deb "$out/"
ls -l "$out"
apt-get install -y -qq --no-install-recommends "$out"/quickshell_*.deb >../log 2>&1 || { tail -20 ../log; exit 1; }
quickshell --version
