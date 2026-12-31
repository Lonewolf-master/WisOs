#!/bin/bash
# Joins the finished images for AMD64 and ARM64 into one that starts on both.
# Every PC reads only its own part. Nothing in the two systems is changed.
#   both.sh AMD64.iso ARM64.iso OUT.iso        (needs xorriso and mtools)
set -euo pipefail
amd64="$(realpath "$1")" arm64="$(realpath "$2")" out="$(realpath -m "$3")"
mkdir -p "$(dirname "$out")"
work="$(mktemp -d "${WORK:-$(dirname "$out")}/both.XXXXXX")"
trap 'chmod -R u+w "$work" && rm -rf "$work"' EXIT
take() { xorriso -osirrox on -indev "$1" -extract "$2" "$3" 2>/dev/null; chmod -R u+w "$3"; }

mkdir "$work/disc"
take "$amd64" / "$work/disc"
for part in live boot .disk; do take "$arm64" "/$part" "$work/arm64-$part"; done
cd "$work"

mv arm64-live disc/live-arm64
find arm64-.disk disc/.disk -type f -exec head -v -n 2 {} +
cp -r --update=none arm64-.disk/. disc/.disk/
mv arm64-boot/grub/arm64-efi disc/boot/grub/

# Both starters read boot/grub/grub.cfg, which now only chooses.
mkdir disc/boot/grub/arm64 disc/boot/grub/amd64
mv disc/boot/grub/grub.cfg disc/boot/grub/amd64/grub.cfg
sed 's#/live/#/live-arm64/#g; s#\(boot=live\)#\1 live-media-path=/live-arm64#g' arm64-boot/grub/grub.cfg >disc/boot/grub/arm64/grub.cfg
grep -q 'live-media-path=/live-arm64' disc/boot/grub/arm64/grub.cfg
cat >disc/boot/grub/grub.cfg <<'END'
if [ "$grub_cpu" = "arm64" ]; then
    source /boot/grub/arm64/grub.cfg
else
    source /boot/grub/amd64/grub.cfg
fi
END
# Only the menu differs. The files it reads must be the same on both sides.
for file in arm64-boot/grub/*.cfg; do
    name="$(basename "$file")"
    [[ "$name" == grub.cfg ]] || diff "$file" "disc/boot/grub/$name" || { echo "$name differs between the two images." >&2; exit 1; }
done
grep -hE '^\s*(linux|initrd|source|configfile)' arm64-boot/grub/*.cfg | sort -u
grep -ohE '/live-arm64/[A-Za-z0-9._+~-]+' disc/boot/grub/arm64/grub.cfg | sort -u | while read -r file; do
    [[ -e "disc$file" ]] || { echo "The menu names $file, which is not there." >&2; exit 1; }
done

# The starters themselves, in one small FAT part. UEFI picks by file name.
mkdir -p starters
mcopy -s -n -i disc/boot/grub/efi.img '::/*' starters/
mcopy -s -n -i arm64-boot/grub/efi.img '::/EFI/boot/*aa64.efi' starters/EFI/boot/
ls -R starters
find starters -name grub.cfg -exec cat {} +
rm disc/boot/grub/efi.img
size=$((($(du -sk starters | cut -f1) + 1025) / 2 * 2))  # whole blocks of the disc
mkfs.vfat -C disc/boot/grub/efi.img "$size" >/dev/null
mcopy -s -m -i disc/boot/grub/efi.img starters/* ::/

(cd disc && rm -f sha256sum.txt && find . -type f ! -name sha256sum.txt ! -path './boot/grub/stage2*' ! -path './boot/grub/grub_eltorito' -print0 | sort -z | xargs -0 sha256sum >"$work/sums" && mv "$work/sums" sha256sum.txt)

# The same way of writing the disc as the AMD64 image, as xorriso reports it.
xorriso -indev "$amd64" -report_el_torito as_mkisofs 2>/dev/null | grep -vE '^(-o|-V|--modification-date)' | tee options
# The part with the starters has grown. With the old size UEFI would read half of it.
sed -i '/efi\.img/,$ s/^-boot-load-size .*/-boot-load-size '$((size * 2))'/' options
grep -c "^-boot-load-size $((size * 2))\$" options
eval "set -- $(tr '\n' ' ' <options)"
xorriso -as mkisofs -R -r -J -joliet-long -l -iso-level 3 -V WISOS "$@" -o "$out" disc 2>&1 | tail -4
ls -l "$out"
