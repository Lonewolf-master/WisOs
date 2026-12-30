#!/bin/bash
# Builds the WistOS live ISO. Run as root inside Debian 13 (see build-in-container.sh).
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${WORK:-/build}"
OUT="${OUT:-$SRC/out}"
VERSION="${WISTOS_VERSION:-0.1.0-dev}"

# Read in a subshell: os-release also sets VERSION and would replace ours.
# shellcheck source=/dev/null
codename="$(. /etc/os-release && echo "${VERSION_CODENAME:-}")"
if [[ "$codename" != trixie || $EUID -ne 0 ]]; then
    echo "Run this as root on Debian 13 (trixie). Use os/build-in-container.sh." >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    live-build debootstrap apt-utils git gtk-update-icon-cache ca-certificates xorriso squashfs-tools dosfstools mtools cargo curl

mkdir -p "$WORK" "$OUT"
cd "$WORK"

lb config \
    --distribution trixie \
    --architecture amd64 \
    --archive-areas "main non-free-firmware" \
    --binary-image iso-hybrid \
    --bootloaders "grub-pc,grub-efi" \
    --debian-installer none \
    --memtest none \
    --firmware-chroot false \
    --checksums sha256 \
    --image-name wistos \
    --iso-application WistOS \
    --iso-volume WISTOS \
    --bootappend-live "boot=live components quiet username=wistos hostname=wistos"

cp -a "$SRC/os/config/." config/
"$SRC/os/themes.sh" config/includes.chroot
"$SRC/os/winpodx.sh" config/includes.chroot
"$SRC/os/umu.sh" config/includes.chroot
install -D -m 0755 "$SRC/components/hwcheck/wistos-hwcheck" config/includes.chroot/usr/bin/wistos-hwcheck
install -D -m 0644 "$SRC/components/hwcheck/features.json" config/includes.chroot/usr/share/wistos/features.json
CARGO_TARGET_DIR="$WORK/rust" cargo build --release --offline --manifest-path "$SRC/components/windows-service/Cargo.toml"
install -D -m 0755 "$WORK/rust/release/windows-service" config/includes.chroot/usr/lib/wistos/windows-service
echo "WistOS $VERSION" > config/includes.chroot/etc/wistos-release
chmod 0755 config/hooks/normal/0500-wistos.hook.chroot config/includes.chroot/usr/lib/wistos/selftest

# The stock boot menu waits forever. Start automatically after five seconds.
mkdir -p config/bootloaders
cp -a /usr/share/live/build/bootloaders/grub-pc config/bootloaders/
printf '\nset timeout=5\n' >> config/bootloaders/grub-pc/config.cfg

lb build

iso="$(find . -maxdepth 1 -name 'wistos*.iso' -print -quit)"
if [[ -z "$iso" ]]; then
    echo "live-build finished but produced no ISO." >&2
    exit 1
fi
cp "$iso" "$OUT/wistos-amd64.iso"
cp chroot.packages.live "$OUT/wistos-amd64.packages" 2>/dev/null || true
cd "$OUT"
sha256sum wistos-amd64.iso > SHA256SUMS
ls -lh "$OUT"
