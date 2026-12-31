#!/bin/bash
# Shows WisOs's start screen in a window that nobody sees, asks for a password
# twice and takes pictures. Runs as root in a throwaway Debian 13 container:
#   docker run --rm --privileged -v "$PWD:/wisos:ro" -v "$PWD/shots:/shots" debian:trixie /wisos/components/desktop/tests/start_screen.sh
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive DISPLAY=:7
{ apt-get update -qq && apt-get install -y -qq --no-install-recommends plymouth plymouth-label plymouth-x11 plymouth-themes xvfb xdotool imagemagick fonts-noto-core procps; } >/tmp/apt.log 2>&1 ||
    { tail -20 /tmp/apt.log; exit 1; }
cp -r /wisos/components/desktop/files/usr/share/plymouth/themes/wisos /usr/share/plymouth/themes/
mkdir -p /etc/wisos
echo "Ada, +237 600 000 000" >/etc/wisos/owner
DESTDIR="" /wisos/components/disk-password/files/etc/initramfs-tools/hooks/wisos-owner
grep -qx 'finder = "Ada, +237 600 000 000";' /usr/share/plymouth/themes/wisos/wisos.script
plymouth-set-default-theme wisos
[[ "$(plymouth-set-default-theme)" == wisos ]]
Xvfb :7 -screen 0 1280x800x24 >/dev/null 2>&1 &
sleep 2
trap 'chmod -R a+rX /shots' EXIT
plymouthd --no-daemon --mode=boot --debug --debug-file=/shots/log.txt --kernel-command-line="splash plymouth.ignore-serial-consoles" >/dev/null 2>&1 &
sleep 2
plymouth show-splash
picture() { sleep 2; import -window root "/shots/$1.png"; }
picture 1-starting
plymouth ask-for-password --prompt="Please unlock disk wisos: " >/tmp/answer &
sleep 1
window="$(xdotool search --onlyvisible --name '.*' | tail -1)"
xdotool type --window "$window" --delay 60 "wrongword" || true
picture 2-password
plymouth display-message --text="cryptsetup: ERROR: wisos: cryptsetup failed, bad password or options?"
picture 3-wrong
plymouth display-message --text="cryptsetup: wisos: set up successfully"
picture 4-opened
plymouth quit || echo "It had already stopped"
if grep -A1 "Parser error" /shots/log.txt; then exit 1; fi
colours="$(identify -format '%k' /shots/3-wrong.png)"
echo "Colours in the picture: $colours"
if [[ "$colours" -le 50 ]]; then grep -vE 'udev|keyboard' /shots/log.txt | cut -c14-220 | head -150; exit 1; fi
cmp -s /shots/2-password.png /shots/3-wrong.png && { echo "The message is not shown"; exit 1; }
echo "Start screen drawn"
