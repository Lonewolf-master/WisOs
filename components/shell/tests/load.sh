#!/bin/bash
# Loads every window of our shell once, in a plain Debian 13 container without a screen.
# Takes minutes; the test on a whole desktop takes much longer and only starts after it.
#   docker run --rm -v "$PWD:/w:ro" debian:trixie /w/components/shell/tests/load.sh
set -euo pipefail
echo "deb http://deb.debian.org/debian trixie-backports main" >/etc/apt/sources.list.d/backports.list
apt-get update -qq
apt-get install -y -qq --no-install-recommends quickshell/trixie-backports qml6-module-org-kde-kirigami qml6-module-org-kde-draganddrop \
    qml6-module-qtquick-shapes qml6-module-qtcore milou plasma-workspace plasma-desktop kwin-wayland qt6-declarative-dev-tools qalc python3 dbus-daemon udev >/dev/null
cp -a /w/components/shell/files/. /
cp -a /w/components/desktop/files/usr/share/icons/hicolor /usr/share/icons/ 2>/dev/null || true
useradd -m wisos
status=0
for one in /usr/share/wisos/shell/*.qml /usr/share/wisos/shell/*.js; do
    /usr/lib/qt6/libexec/qmlcachegen --only-bytecode -o /tmp/read "$one" || { echo "FAIL  Qt cannot read $one"; status=1; }
done
load() { # DESIGN FILE
    local log="/tmp/$1-$2.log"
    runuser -u wisos -- env XDG_RUNTIME_DIR=/tmp/run-wisos QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software WISOS_DESIGN="$1" \
        dbus-run-session -- timeout 12 quickshell -p "/usr/share/wisos/shell/$2.qml" >"$log" 2>&1 || true
    if grep -q "Configuration Loaded" "$log" && ! grep -E "ERROR|ReferenceError|TypeError|is not a type|is not defined|Cannot assign|non-existent" "$log" | grep -vE "[Ww]ayland|layershell|[Ll]ayer ?shell|DBus|dbus" >"$log.bad"; then
        echo "ok    $2 in $1"
    else
        echo "FAIL  $2 in $1"
        sort -u "$log.bad" 2>/dev/null | head -n 15
        grep -q "Configuration Loaded" "$log" || tail -n 25 "$log"
        touch /tmp/failed
    fi
}
install -d -o wisos -m 700 /tmp/run-wisos
for one in $(cd /usr/share/wisos/shell && grep -l "^ShellRoot\|^Ground" ./*.qml | sed 's/^..//; s/.qml$//'); do
    case "$one" in
        waterline | horizon) load "$one" "$one" ;;
        *) load waterline "$one"; load horizon "$one" ;;
    esac
done
if [[ -e /tmp/failed ]]; then status=1; fi
exit $status
