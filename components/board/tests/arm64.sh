#!/bin/bash
# Installs WisOs in a fresh Debian 13 for ARM64, as on a board. No screen and no
# real board: this proves that the parts fit together, not how fast they are.
set -euo pipefail
cd "$(dirname "$0")/../../.."
[[ "$(uname -m)" == aarch64 ]] || { echo "Run this on an ARM64 computer."; exit 1; }
mkdir -p out/wisos-board
docker run --rm -v "$PWD:/src:ro" -v "$PWD/out/wisos-board:/bundle" debian:trixie bash -euc '
    check() { if "${@:2}"; then echo "yes  $1"; else echo "NO   $1"; exit 1; fi; }
    apt-get update -q >/dev/null
    apt-get install -qy --no-install-recommends git gtk-update-icon-cache ca-certificates curl python3 openssl systemd debconf-utils >/dev/null
    git config --global --add safe.directory /src
    SOURCE_DATE_EPOCH=$(date +%s) /src/packaging/packages.sh /tmp/parts 0.1.0-dev+board system themes
    before=$(df --output=used -m / | tail -1)
    /src/components/board/install.sh /tmp/parts >/tmp/log 2>&1 || { tail -n 40 /tmp/log; exit 1; }
    tail -n 1 /tmp/log
    echo "WisOs took $(($(df --output=used -m / | tail -1) - before)) MB"
    check "the parts are installed" sh -c "dpkg -s wisos-system wisos-themes >/dev/null"
    check "nothing is half installed" test -z "$(dpkg --audit)"
    check "the desktop signs in with SDDM" test "$(cat /etc/X11/default-display-manager)" = /usr/bin/sddm
    check "SDDM starts" test -e /etc/systemd/system/display-manager.service
    check "no installer for disks" sh -c "! command -v calamares"
    check "no Windows and Android parts" sh -c "! command -v podman && ! command -v waydroid"
    check "no icons of what cannot work" grep -q Hidden=true /usr/local/share/applications/wisos-repair.desktop
    check "the browser is there" test -x /usr/bin/chromium
    check "the hardware check runs" sh -c "wisos-hwcheck --json >/tmp/facts; test \$? -ne 1 && grep -q aarch64 /tmp/facts"
    check "the firewall is on" grep -q "^ENABLED=yes" /etc/ufw/ufw.conf
    cp /tmp/parts/*.deb /src/components/board/install.sh /bundle/
    echo PASS'
