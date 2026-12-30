#!/bin/bash
# Installs WisOs' own packages in a fresh Debian 13, updates them from a signed
# source, and tries what an attacker would try. Practice keys only.
# Run as root in a throwaway debian:trixie: signed_source.sh   Needs a network.
set -euo pipefail
src="$(cd "$(dirname "$0")/../.." && pwd)"
export DEBIAN_FRONTEND=noninteractive GNUPGHOME=/tmp/keys SOURCE_DATE_EPOCH=1800000000
step() { echo "== $*"; }
die() { echo "FAILED: $*" >&2; exit 1; }
apt-get update -qq
apt-get install -y -qq --no-install-recommends git curl openssl python3 gnupg apt-utils ca-certificates gtk-update-icon-cache unattended-upgrades >/dev/null

step "practice keys: a main key and a working key"
mkdir -m 0700 $GNUPGHOME
install -d -o nobody /tmp/nobody
new_main() { # name; prints the fingerprint
    gpg --batch --quiet --passphrase '' --quick-gen-key "$1" ed25519 cert,sign never
    gpg --with-colons --list-keys "$1" | awk -F: '$1 == "fpr" {print $10; exit}'
}
new_working() { # main lifetime; prints the fingerprint
    gpg --batch --quiet --passphrase '' --quick-add-key "$1" ed25519 sign "$2"
    gpg --with-colons --list-keys "$1" | awk -F: '$1 == "fpr" {last = $10} END {print last}'
}
main="$(new_main "WisOs practice")"
working="$(new_working "$main" 1y)"
cp -a $GNUPGHOME /tmp/before-theft
stranger="$(new_main "Somebody else")"
gpg --export "$main" >/tmp/public.gpg

step "version 1"
source=/tmp/source
export WISOS_KEY=/tmp/public.gpg WISOS_SOURCE="file:$source"
# Side by side: the parts share nothing. Debian's file lists arrive meanwhile.
jobs=()
for part in system themes source; do
    "$src/packaging/packages.sh" $source 0.1.0-dev+one $part >/tmp/log-$part 2>&1 & jobs+=($!)
done
for arch in amd64 all; do
    curl -fsSL --retry 3 "https://deb.debian.org/debian/dists/trixie/main/Contents-$arch.gz" -o /tmp/contents-$arch.gz & jobs+=($!)
done
for job in "${jobs[@]}"; do wait "$job" || { tail -n 20 /tmp/log-*; die "version 1"; }; done
ls -l $source
"$src/packaging/sign-updates.sh" $source "$working!"

step "no file of ours belongs to a Debian package"
for deb in "$source"/*.deb; do dpkg-deb --fsys-tarfile "$deb" | tar -t; done | grep -v '/$' | sed 's|^\./||' | sort >/tmp/ours
gzip -dc /tmp/contents-*.gz |
    awk 'NR == FNR {ours[$0]; next} $1 in ours' /tmp/ours - >/tmp/clash
if [[ -s /tmp/clash ]]; then cat /tmp/clash; die "Debian owns these files"; fi

step "install"
cp $source/wisos-source_*.deb /tmp/
apt-get install -y -qq /tmp/wisos-source_*.deb >/dev/null
apt-get update -qq
apt-get install -y -qq --no-install-recommends wisos-system wisos-themes >/dev/null
grep -qx 'WisOs 0.1.0-dev+one' /etc/wisos-release
runuser -u nobody -- env HOME=/tmp/nobody wis --help >/dev/null
version_of() { dpkg-query -W -f '${Version}' "$1"; }
themes="$(version_of wisos-themes)"

step "the user changes one setting"
mine=/etc/systemd/zram-generator.conf.d/wisos.conf
echo "# my own" >$mine

step "version 2 changes that setting, a program, adds a file and drops one"
cp -a "$src" /tmp/next
files=/tmp/next/components
echo "# from version 2" >>"$files/system/files$mine"
echo "# from version 2" >>$files/browser/files/etc/chromium.d/wistoria
echo "# from version 2" >>$files/wis/files/usr/bin/wis
mkdir -p $files/wis/files/usr/share/wisos
echo new >$files/wis/files/usr/share/wisos/new-file
dropped=/usr/share/applications/wisos-get.desktop
rm "$files/wis/files$dropped"
SOURCE_DATE_EPOCH=1800000100 /tmp/next/packaging/packages.sh $source 0.1.0-dev+two system >/tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }

unchanged() { [[ "$(cat /etc/wisos-release)" == "WisOs 0.1.0-dev+one" ]] || die "$1"; }
refuses() { # what: the source as it is now must not be accepted
    if apt-get update -o APT::Update::Error-Mode=any >/tmp/log 2>&1; then cat /tmp/log; die "$1 was accepted"; fi
    apt-get upgrade -y -qq >/dev/null 2>&1 || true
    unchanged "$1 was installed"
    echo "refused: $1"
}

step "attacks"
"$src/packaging/sign-updates.sh" $source "$stranger!"
refuses "an update stamped by a stranger"
"$src/packaging/sign-updates.sh" $source "$working!"
sed -i 's/^Origin: WisOs/Origin: Other/' $source/InRelease
refuses "a list changed after stamping"
rm $source/InRelease
refuses "an update without a stamp"

"$src/packaging/sign-updates.sh" $source "$working!"
new="$(ls $source/wisos-system_*100_all.deb)"
cp "$new" /tmp/good.deb
printf 'x' | dd of="$new" bs=1 seek=5000 conv=notrunc status=none
apt-get update -qq
if apt-get upgrade -y >/tmp/log 2>&1; then cat /tmp/log; die "a changed package was accepted"; fi
unchanged "a changed package was installed"
echo "refused: a package changed after stamping"
cp /tmp/good.deb "$new"

step "the automatic update installs the real version 2"
apt-get clean
unattended-upgrade --debug >/tmp/log 2>&1 || { tail -40 /tmp/log; die "automatic update"; }
grep -qx 'WisOs 0.1.0-dev+two' /etc/wisos-release || { tail -60 /tmp/log; die "version 2 did not arrive by itself"; }
grep -qx '# from version 2' /etc/chromium.d/wistoria || die "a setting nobody changed was not updated"
[[ "$(cat $mine)" == "# my own" ]] || die "the user's own setting was lost"
tail -n 1 /usr/bin/wis | grep -qx '# from version 2'
test -e /usr/share/wisos/new-file
test ! -e $dropped
[[ "$(version_of wisos-themes)" == "$themes" ]] || die "the themes were installed again"

step "the working key is stolen: the main key alone puts a new one in place"
printf 'y\n1\n\ny\n' | gpg --command-fd 0 --no-tty --yes --edit-key "$main" "key $working" revkey save >/dev/null 2>&1 || true
newer="$(new_working "$main" 1y)"
gpg --with-colons --list-keys "$main" | grep -q '^sub:r:' || die "the old working key was not withdrawn"
gpg --export "$main" >/tmp/public.gpg
SOURCE_DATE_EPOCH=1800000200 "$src/packaging/packages.sh" $source 0.1.0-dev+three source >/dev/null
"$src/packaging/sign-updates.sh" $source "$main!"
apt-get update -qq -o APT::Update::Error-Mode=any || die "the main key was not accepted"
apt-get upgrade -y -qq >/dev/null
[[ "$(version_of wisos-source)" == *200 ]] || die "the new key did not arrive"
"$src/packaging/sign-updates.sh" $source "$newer!"
apt-get update -qq -o APT::Update::Error-Mode=any || die "the new working key was not accepted"

step "the thief stamps with the stolen key"
# The thief still has it as it was before it was withdrawn.
export GNUPGHOME=/tmp/thief
cp -a /tmp/before-theft $GNUPGHOME
"$src/packaging/sign-updates.sh" $source "$working!"
if apt-get update -o APT::Update::Error-Mode=any >/tmp/log 2>&1; then cat /tmp/log; die "the stolen key still works"; fi
echo "refused: an update stamped with the stolen key"
echo "ALL PASSED"
