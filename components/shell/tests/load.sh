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
    local log="/tmp/$1-$2.log" run="/tmp/run-$1-$2"
    install -d -o wisos -m 700 "$run"
    runuser -u wisos -- env XDG_RUNTIME_DIR="$run" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software WISOS_DESIGN="$1" NO_COLOR=1 \
        dbus-run-session -- timeout 15 quickshell -p "/usr/share/wisos/shell/$2.qml" >"$log" 2>&1 || true
    # Without a screen and its window manager some complaints are right.
    grep -E "ERROR|ReferenceError|TypeError|is not a type|is not defined|Cannot assign|non-existent" "$log" |
        grep -viE "wayland|layer ?shell|dbus|panelwindow" | sort -u >"$log.bad" || true
    if grep -q "Configuration Loaded" "$log" && [[ ! -s "$log.bad" ]]; then
        echo "ok    $2 in $1"
    else
        echo "FAIL  $2 in $1"
        head -n 15 "$log.bad"
        if ! grep -q "Configuration Loaded" "$log"; then tail -n 25 "$log"; fi
        touch /tmp/failed
    fi
}
# Each has its own folders, so several can start at once.
mapfile -t all < <(cd /usr/share/wisos/shell && grep -l "^ShellRoot" ./*.qml | sed 's/^..//; s/.qml$//')
for one in "${all[@]}"; do
    case "$one" in
        waterline | horizon) load "$one" "$one" >"/tmp/$one.says" & ;;
        *) { load waterline "$one"; load horizon "$one"; } >"/tmp/$one.says" & ;;
    esac
    while (($(jobs -rp | wc -l) >= 4)); do wait -n || true; done
done
wait
cat /tmp/*.says
if [[ -e /tmp/failed ]]; then status=1; fi
exit $status
