#!/bin/bash
# Builds the WisOs live ISO. Run as root inside Debian 13 (see build-in-container.sh).
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-/build}"
OUT="${OUT:-$SRC/out}"
VERSION="${WISOS_VERSION:-0.1.0-dev}"
ARCH="$(dpkg --print-architecture)"  # built on a computer of the same kind

# Read in a subshell: os-release also sets VERSION and would replace ours.
# shellcheck source=/dev/null
codename="$(. /etc/os-release && echo "${VERSION_CODENAME:-}")"
if [[ "$codename" != trixie || $EUID -ne 0 ]]; then
    echo "Run this as root on Debian 13 (trixie). Use image/build-in-container.sh." >&2
    exit 1
fi
case "$ARCH" in
    amd64) starters="grub-pc,grub-efi" ;;
    arm64) starters="grub-efi" ;;
    *) echo "WisOs is not made for $ARCH." >&2; exit 1 ;;
esac

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    live-build debootstrap apt-utils git gtk-update-icon-cache ca-certificates xorriso squashfs-tools dosfstools mtools curl python3 openssl cargo rustc g++ pkg-config qt6-base-dev qt6-declarative-dev libwayland-dev libkf6kio-dev cmake make

mkdir -p "$WORK" "$OUT"
cd "$WORK"

lb config \
    --distribution trixie \
    --architecture "$ARCH" \
    --archive-areas "main non-free-firmware" \
    --binary-image iso-hybrid \
    --bootloaders "$starters" \
    --debian-installer none \
    --memtest none \
    --firmware-chroot false \
    --checksums sha256 \
    --image-name wisos \
    --iso-application WisOs \
    --iso-volume WISOS \
    --bootappend-live "boot=live components quiet splash username=wisos user-fullname=WisOs hostname=wisos"

cp -a "$SRC"/platform/common/. "$SRC/platform/$ARCH/." "$SRC/image/hooks" config/
# Our own parts go in as packages, so that updates can replace them. Only the
# installer's files stay loose, because Debian's packages own some of them.
"$SRC/packaging/packages.sh" "$PWD/config/packages.chroot" "$VERSION" system engine speech themes
"$SRC/components/windows/freerdp.sh" "$PWD/config/packages.chroot"
printf 'wisos-system\nwisos-engine\nwisos-speech\nwisos-themes\n' > config/package-lists/wisos.list.chroot
"$SRC/image/assemble.sh" all-files
loose=config/includes.chroot
for path in etc/calamares usr/share/applications/calamares-install-debian.desktop etc/systemd/system/wisos-installer-features.service; do
    mkdir -p "$loose/$(dirname "$path")"
    mv "all-files/$path" "$loose/$path"
done
rm -r all-files
chmod 0755 config/hooks/normal/0500-wisos.hook.chroot config/hooks/normal/0600-wisos-menu.hook.binary

# The stock boot menu waits forever. Start automatically after five seconds.
mkdir -p config/bootloaders
cp -a /usr/share/live/build/bootloaders/grub-pc config/bootloaders/
printf '\nset timeout=5\n' >> config/bootloaders/grub-pc/config.cfg
# The same look as the menu of an installed WisOs.
menu=config/bootloaders/grub-pc
cp "$SRC"/components/desktop/files/boot/grub/themes/wisos/* "$menu/live-theme/"
sed -i 's/gfxmode=800x600/gfxmode=1280x800,1024x768,800x600,auto/' "$menu/config.cfg"
cat > "$menu/theme.cfg" <<'END'
loadfont /boot/grub/live-theme/wisos-20.pf2
set theme=/boot/grub/live-theme/theme.txt
END

lb build

iso="$(find . -maxdepth 1 -name 'wisos*.iso' -print -quit)"
if [[ -z "$iso" ]]; then
    echo "live-build finished but produced no ISO." >&2
    exit 1
fi
cp "$iso" "$OUT/wisos-$ARCH.iso"
cp chroot.packages.live "$OUT/wisos-$ARCH.packages" 2>/dev/null || true
cd "$OUT"
sha256sum "wisos-$ARCH.iso" > SHA256SUMS
ls -lh "$OUT"
