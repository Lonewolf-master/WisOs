#!/bin/bash
# Loads every window of our shell once, in a plain Debian 13 container on an invisible screen.
# Takes minutes; the test on a whole desktop takes much longer and only starts after it.
#   docker run --rm -v "$PWD:/w:ro" debian:trixie /w/components/shell/tests/load.sh
set -euo pipefail
echo "deb http://deb.debian.org/debian trixie-backports main" >/etc/apt/sources.list.d/backports.list
apt-get update -qq
apt-get install -y -qq --no-install-recommends quickshell/trixie-backports qml6-module-org-kde-kirigami qml6-module-org-kde-draganddrop \
    qml6-module-qtquick-shapes qml6-module-qtquick-pdf qt6-image-formats-plugin-pdf libarchive-tools qml6-module-qtcore milou plasma-workspace plasma-desktop sway qt6-declarative-dev-tools qalc python3 python3-pil qml6-module-qtquick-effects qml6-module-qtmultimedia qml6-module-org-kde-syntaxhighlighting g++ pkg-config qt6-base-dev qt6-declarative-dev libwayland-dev libkf6kio-dev dbus-daemon udev systemd procps cargo rustc >/dev/null
cp -a /w/components/shell/files/. /
cp /w/components/shell/tests/rules.qml /usr/share/wisos/shell/
/w/components/engine/build-qt.sh /
# The windows ask these for everything they show, such as what is in a packed file.
/w/components/engine/build.sh /
cp -a /w/components/desktop/files/usr/share/icons/hicolor /usr/share/icons/ 2>/dev/null || true
useradd -m wisos
status=0
# The service for copied texts is compiled too, so it is tried here.
python3 -B /w/components/shell/tests/test_clipboard.py >/tmp/copied 2>&1 || status=1
python3 -B /w/components/shell/tests/test_ways.py >/tmp/ways 2>&1 || status=1
# Left out is not passed.
if grep -q skipped /tmp/copied /tmp/ways; then status=1; fi
tail -n 40 /tmp/copied /tmp/ways
for one in /usr/share/wisos/shell/*.qml /usr/share/wisos/shell/*.js; do
    /usr/lib/qt6/libexec/qmlcachegen --only-bytecode -o /tmp/read "$one" || { echo "FAIL  Qt cannot read $one"; status=1; }
done
# This container has no network service, no sound service and no menu of programs.
missing='quickshell\.network: Network will not work|pipewire\.loop: Failed to create pipewire context|"applications\.menu" +not found in'
declare -A files=([documents]=/w/components/shell/tests/three-pages.pdf [archives]=/tmp/two.zip)
declare -A wants=([documents]="three-pages.pdf good 1 3 *" [archives]="two.zip - 2 2 0 good -")
(cd /tmp && echo a >a.txt && echo b >b.txt && python3 -m zipfile -c two.zip a.txt b.txt)
load() { # DESIGN FILE
    local log="/tmp/$1-$2.log" run="/tmp/run-$1-$2"
    install -d -o wisos -m 700 "$run"
    # A small window manager without a monitor: it lets bars and docks take their place.
    printf 'output HEADLESS-1 resolution 1280x800\nxwayland disable\n' >"$run/sway"
    # shellcheck disable=SC2016 # The inner shell fills these in.
    runuser -u wisos -- env XDG_RUNTIME_DIR="$run" LC_ALL=C.UTF-8 WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 \
        QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software WISOS_DESIGN="$1" WISOS_FILE="${files[$2]:-}" WISOS_WANTS="${wants[$2]:-}" NO_COLOR=1 dbus-run-session -- bash -c '
            sway -c "$XDG_RUNTIME_DIR/sway" >"$XDG_RUNTIME_DIR/sway.log" 2>&1 & screen=$!
            for _ in {1..40}; do [[ -S $XDG_RUNTIME_DIR/wayland-1 ]] && break; sleep 0.25; done
            [[ -S $XDG_RUNTIME_DIR/wayland-1 ]] || { echo "ERROR no invisible screen"; tail -n 5 "$XDG_RUNTIME_DIR/sway.log"; }
            # A program with a file must really show it.
            [[ -z "$WISOS_WANTS" ]] || { for _ in {1..12}; do sleep 1; said="$(WAYLAND_DISPLAY=wayland-1 quickshell ipc -p "$0" call program state 2>&1)"; [[ "$said" != $WISOS_WANTS ]] || break; done; [[ "$said" == $WISOS_WANTS ]] || echo "ERROR it shows: $said"; } &
            WAYLAND_DISPLAY=wayland-1 timeout 15 quickshell -p "$0"; kill $screen' "/usr/share/wisos/shell/$2.qml" >"$log" 2>&1 || true
    # It is not the window manager of WisOs, so complaints about that one are right.
    grep -E "ERROR|ReferenceError|TypeError|is not a type|is not defined|Cannot assign|non-existent" "$log" |
        grep -viE "org_kde|plasma.*(protocol|shell)|dbus|$missing" | sort -u >"$log.bad" || true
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
