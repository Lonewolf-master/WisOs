#!/bin/bash
# How much would an installed WisOs have downloaded for updates in the last DAYS?
# Compares Debian of that day with Debian of today, for exactly our packages.
# Nothing is installed. Needs Docker and a network.
#   data_cost.sh [DAYS]
set -euo pipefail
cd "$(dirname "$0")/.."
docker run --rm -e DAYS="${1:-30}" -v "$PWD/platform:/platform:ro" debian:trixie bash -euo pipefail -c '
    list() { # address of Debian, address of its security repairs
        rm -rf /etc/apt/sources.list.d/* /var/lib/apt/lists/*
        printf "deb %s trixie main contrib non-free-firmware\ndeb %s trixie-security main contrib non-free-firmware\ndeb %s trixie-backports main\n" "$1" "$2" "$1" >/etc/apt/sources.list
        apt-get update -qq -o Acquire::Check-Valid-Until=false -o Acquire::Retries=4
        apt-get install --print-uris -qq "${names[@]}" | awk "{split(\$2, p, \"_\"); print p[1], \$2, \$3}" | sort >"$3"
        test -s "$3"
    }
    mapfile -t names < <(grep -hvE "^(#|$|freerdp3-x11)" /platform/{common,amd64}/package-lists/*.list.chroot)
    then_="$(date -u -d "-$DAYS days" +%Y%m%dT000000Z)"
    list "http://snapshot.debian.org/archive/debian/$then_" "http://snapshot.debian.org/archive/debian-security/$then_" /tmp/old
    list http://deb.debian.org/debian http://security.debian.org/debian-security /tmp/new
    echo "Packages: $(wc -l </tmp/new). Whole system: $(awk "{s += \$3} END {printf \"%.0f MB\", s / 1e6}" /tmp/new)"
    join -a 2 -o 2.1,1.2,2.2,2.3 /tmp/old /tmp/new | awk "\$2 != \$3 && NF == 4" >/tmp/changed
    awk -v days="$DAYS" "{s += \$4} END {printf \"Updates in %s days: %d packages, %.0f MB\n\", days, NR, s / 1e6}" /tmp/changed
    echo "The largest:"
    sort -k4,4 -rn /tmp/changed | head -8 | awk "{printf \"  %5.0f MB  %s\n\", \$4 / 1e6, \$1}"
    echo "Lists of packages, for each look at an updated list: $(du -cm /var/lib/apt/lists | tail -1 | cut -f1) MB unpacked"'
