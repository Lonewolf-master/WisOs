#!/bin/bash
# Asks Debian whether every package we list can be installed together, without
# installing anything. Finds a wrong name in a minute instead of a full build.
# Needs Docker and a network.
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm -v "$PWD/platform:/platform:ro" debian:trixie bash -euc '
    echo "deb http://deb.debian.org/debian trixie main non-free-firmware
deb http://security.debian.org/debian-security trixie-security main non-free-firmware" >/etc/apt/sources.list
    rm -f /etc/apt/sources.list.d/*
    cp /platform/common/archives/*.list.chroot /etc/apt/sources.list.d/backports.list
    apt-get update -qq
    mapfile -t names < <(grep -hvE "^(#|$)" /platform/{common,"$(dpkg --print-architecture)"}/package-lists/*.list.chroot)
    apt-get install -s "${names[@]}" >/tmp/plan || { tail -n 20 /tmp/plan; exit 1; }
    echo "All ${#names[@]} packages can be installed together ($(grep -c ^Inst /tmp/plan) with everything they need)."
    grep -E "^Inst (waydroid|systemd-zram-generator|cups-browsed) " /tmp/plan
'
