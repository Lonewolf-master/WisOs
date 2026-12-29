#!/bin/bash
# Opens WistOS in a window, without installing it and without touching this
# PC's disks. Usage: preview.sh [ISO]     Needs QEMU and 8 GB of free memory
# (Android apps need that much).
set -euo pipefail
iso="${1:-$(dirname "$0")/out/wistos-amd64.iso}"
if [[ ! -f "$iso" ]]; then echo "No ISO at $iso" >&2; exit 1; fi
if [[ ! -w /dev/kvm ]]; then echo "Hardware virtualization is off or not allowed (/dev/kvm)." >&2; exit 1; fi
exec qemu-system-x86_64 -name "WistOS preview" -machine q35 -enable-kvm -cpu host -smp 4 -m 8192 \
    -vga virtio -display gtk -usb -device usb-tablet -nic user \
    -cdrom "$iso" -boot d
