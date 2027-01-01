#!/bin/bash
# What of our desktop works on Wayfire? Decision 44. Runs in a fresh Debian 13
# container, never on a real PC:  probe.sh FOLDER-FOR-RESULTS
# Starts Wayfire on a pretend screen, puts our shell on it, and takes pictures.
set -euo pipefail
out=${1:?folder for the results}
here=$(cd "$(dirname "$0")/../../.." && pwd)
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
echo 'deb http://deb.debian.org/debian trixie-backports main' >/etc/apt/sources.list.d/backports.list
apt-get update -qq
apt-get install -qqy --no-install-recommends wayfire foot grim wayland-utils wlrctl dbus-user-session dbus-x11 libgl1-mesa-dri \
    fonts-atkinson-hyperlegible breeze-icon-theme dolphin milou plasma-workspace plasma-desktop qml6-module-org-kde-kirigami procps >/dev/null
apt-get install -qqy --no-install-recommends -t trixie-backports quickshell >/dev/null
echo "WISOS-INFO wayfire $(dpkg-query -W -f '${Version}' wayfire), quickshell $(dpkg-query -W -f '${Version}' quickshell)"

useradd -m tester
usermod -aG video,render tester 2>/dev/null || true
chmod a+rw /dev/dri/* 2>/dev/null || true
mkdir -p /run/tester && chown tester /run/tester && chmod 700 /run/tester
cp -r "$here/components/shell/trial/usr/." /usr/
cat >/home/tester/wayfire.ini <<'END'
[core]
plugins = animate autostart blur cube decoration expo fast-switcher foreign-toplevel grid idle ipc ipc-rules move place resize scale session-lock simple-tile stipc switcher vswitch wayfire-shell window-rules wm-actions wobbly xdg-activation
[output:HEADLESS-1]
mode = 1280x800
END

cat >/run/inside.sh <<'END'
#!/bin/bash
# Runs as the user, with a message channel of its own.
say() { if "${@:2}"; then echo "WISOS-WAYFIRE $1 pass"; else echo "WISOS-WAYFIRE $1 fail"; fi; }
export XDG_RUNTIME_DIR=/run/tester XDG_CURRENT_DESKTOP=Wayfire WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER_ALLOW_SOFTWARE=1
# Without a real graphics card it must be told which device to draw with.
for device in /dev/dri/renderD* /dev/dri/card*; do
    [[ -e "$device" ]] || continue
    WLR_RENDER_DRM_DEVICE=$device wayfire -c ~/wayfire.ini >~/wayfire.log 2>&1 &
    way=$!
    for ((i = 0; i < 15; i++)); do [[ -S /run/tester/wayland-1 ]] && break 2; kill -0 $way 2>/dev/null || break; sleep 1; done
    echo "WISOS-INFO $device did not work"; tail -n 12 ~/wayfire.log
    kill $way 2>/dev/null || true
done
say starts test -S /run/tester/wayland-1
if [[ ! -S /run/tester/wayland-1 ]]; then tail -n 40 ~/wayfire.log; exit 0; fi
shot() { grim -o HEADLESS-1 "/run/results/$1.png" || { sleep 2; grim -g '0,0 1280x800' "/run/results/$1.png"; } || echo "WISOS-INFO no picture of $1"; }
export WAYLAND_DISPLAY=wayland-1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
wayland-info | sed -n "s/^interface: '\([^']*\)'.*version: *\([0-9]*\).*/WISOS-INFO offers \1 \2/p" | sort
# Each of these is what a part of WisOs rests on.
offers() { wayland-info | grep -q "interface: '$1'"; }
say layers-for-our-shell offers zwlr_layer_shell_v1
say list-of-windows offers zwlr_foreign_toplevel_manager_v1
say kde-list-of-windows offers org_kde_plasma_window_management
say night-light offers zwlr_gamma_control_manager_v1
say lock-screen offers ext_session_lock_manager_v1
say pictures-of-the-screen offers zwlr_screencopy_manager_v1
say clipboard-history offers zwlr_data_control_manager_v1
say uneven-sizes offers wp_fractional_scale_manager_v1
foot sh -c 'echo A program on Wayfire; sleep 300' >/dev/null 2>&1 &
sleep 4
wlrctl toplevel list
say a-program-opens sh -c 'wlrctl toplevel list | grep -q foot'
shot wayfire-alone
WISOS_ALONE=1 quickshell -p /usr/share/wisos/shell/waterline.qml >~/shell.log 2>&1 &
shell=$!
sleep 12
say our-shell-runs kill -0 $shell
shot waterline-on-wayfire
quickshell ipc -p /usr/share/wisos/shell/waterline.qml call line show programs; sleep 4
shot programs-on-wayfire
say line-rises sh -c '[ "$(quickshell ipc -p /usr/share/wisos/shell/waterline.qml call line state)" = programs ]'
echo "WISOS-INFO wayfire $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$way/smaps_rollup) MB, shell $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$shell/smaps_rollup) MB"
grep -E 'WARN|ERROR' ~/shell.log | grep -v kf.i18n | tail -n 40
grep -E '^(EE|WW)' ~/wayfire.log | sort | uniq -c | tail -n 20
END
chmod 755 /run/inside.sh
mkdir -p /run/results && chown tester /run/results
runuser -u tester -- timeout 150 dbus-run-session -- bash /run/inside.sh | tee "$out/wayfire.log" || true
cp /run/results/* "$out/" 2>/dev/null || true
# A trial reports; it only fails when Wayfire does not even start.
grep -q 'WISOS-WAYFIRE starts pass' "$out/wayfire.log"
