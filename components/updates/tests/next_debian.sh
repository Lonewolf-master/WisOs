#!/bin/bash
# Moves the packages of WisOs from Debian 13 to Debian's preview of 14, with the
# same program as an installed WisOs. In a container: no start, no pictures.
# An early warning: a failure can also be a passing fault of the preview.
set -euo pipefail
cd "$(dirname "$0")/../../.."
docker run --rm -v "$PWD:/src:ro" debian:trixie bash -euo pipefail -c '
    export DEBIAN_FRONTEND=noninteractive
    rm -f /etc/apt/sources.list.d/*
    rm -f /etc/apt/apt.conf.d/docker-clean  # only containers throw downloaded packages away
    printf "deb http://deb.debian.org/debian trixie main non-free-firmware\ndeb http://security.debian.org/debian-security trixie-security main non-free-firmware\ndeb http://deb.debian.org/debian trixie-backports main\n" >/etc/apt/sources.list
    cp /src/platform/common/archives/backports.pref.chroot /etc/apt/preferences.d/backports
    apt-get update -q >/dev/null
    mapfile -t names < <(grep -hvE "^(#|$|live-|calamares|firmware-)" /src/platform/common/package-lists/*.list.chroot)
    apt-get install -qy --no-install-recommends "${names[@]}" >/tmp/log 2>&1 || { tail -n 30 /tmp/log; exit 1; }
    cp -r /src/components/updates/files/usr/lib/wisos /usr/lib/
    mkdir -p /usr/share/wisos && echo "{\"codename\": \"forky\"}" >/usr/share/wisos/next.json
    cat >/tmp/move.py <<END
import sys
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
loader = SourceFileLoader("tool", "/usr/lib/wisos/next-version")
tool = module_from_spec(spec_from_loader("tool", loader))
loader.exec_module(tool)
tool.prepare(ask=False)
print("downloaded; still", tool.codename())
assert tool.codename() == "trixie"
sys.exit(tool.apply(restart=False))
END
    dpkg-query -W -f "\${Package}\n" | sort >/tmp/before
    python3 /tmp/move.py || { cat /home/.wisos-next-version; exit 1; }
    cat /home/.wisos-next-version
    grep PRETTY_NAME /etc/os-release
    dpkg-query -W -f "\${db:Status-Abbrev} \${Package}\n" | awk "/^ii/{print \$2}" | sort >/tmp/after
    missing=""
    for name in "${names[@]}"; do grep -qx "$name" /tmp/after || missing+=" $name"; done
    echo "Our packages that the next Debian removed:${missing:- none}"
    test -z "$missing" && echo PASS'
