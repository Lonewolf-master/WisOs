#!/usr/bin/env python3
"""Waterline, our own desktop, after a true sign-in on a finished ISO.

  shell_test.py ISO FOLDER      FOLDER holds Quickshell's files, unpacked

Takes pictures, uses the mouse and keys, changes the style, makes the desktop
crash, and measures memory and processor time.
"""
import argparse
import base64
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import boot_test
import install_test

PARTS = [Path(__file__).parents[2] / "components" / part / "files" for part in ("shell", "desktop")]
COMMON = r"""say() { if "${@:2}"; then echo "WISOS-SHELL $1 pass"; else echo "WISOS-SHELL $1 fail"; fi; }
as_user() { runuser -u wisos -- env XDG_RUNTIME_DIR=/run/user/$(id -u wisos) WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u wisos)/bus XDG_CURRENT_DESKTOP=KDE "$@"; }
mkdir -p /run/new && mount -o ro /dev/disk/by-label/WISOSNEW /run/new && cp -r --no-preserve=ownership --preserve=mode /run/new/. / && ldconfig
for ((i = 0; i < 90; i++)); do pgrep -u wisos -x plasmashell && break; sleep 1; done
sleep 6
"""
PLAYER = r"""cat >/run/player.py <<'END'
# A pretend music player: what the island shows must come from a program.
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
DBusGMainLoop(set_as_default=True)
BASE, PLAYER, PROPS = "org.mpris.MediaPlayer2", "org.mpris.MediaPlayer2.Player", "org.freedesktop.DBus.Properties"
name = dbus.service.BusName(BASE + ".wisostest", dbus.SessionBus())
class Player(dbus.service.Object):
    state = "Playing"
    def all(self, face):
        if face == BASE:
            return {"Identity": "Test", "CanQuit": False, "CanRaise": False, "HasTrackList": False}
        track = dbus.Dictionary({"mpris:trackid": dbus.ObjectPath("/one"), "xesam:title": "A song for the test", "xesam:artist": dbus.Array(["WisOs"], signature="s"), "mpris:length": dbus.Int64(180000000)}, signature="sv")
        return {"PlaybackStatus": self.state, "Metadata": track, "Rate": 1.0, "MinimumRate": 1.0, "MaximumRate": 1.0, "Volume": 1.0, "Position": dbus.Int64(0), "CanControl": True, "CanPlay": True, "CanPause": True, "CanGoNext": True, "CanGoPrevious": False, "CanSeek": False}
    @dbus.service.method(PROPS, in_signature="ss", out_signature="v")
    def Get(self, face, key): return self.all(face)[key]
    @dbus.service.method(PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, face): return self.all(face)
    @dbus.service.signal(PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, face, new, old): pass
    def turn(self, state):
        self.state = state
        open("/tmp/player-state", "w").write(state)
        self.PropertiesChanged(PLAYER, {"PlaybackStatus": state}, dbus.Array([], signature="s"))
    @dbus.service.method(PLAYER)
    def Pause(self): self.turn("Paused")
    @dbus.service.method(PLAYER)
    def Play(self): self.turn("Playing")
    @dbus.service.method(PLAYER)
    def PlayPause(self): self.turn("Paused" if self.state == "Playing" else "Playing")
Player(name, "/org/mpris/MediaPlayer2")
GLib.MainLoop().run()
END
as_user systemd-run --user --collect python3 /run/player.py; sleep 4
"""
WATERLINE = r"""exec >/dev/ttyS0 2>&1
COMMONas_user kbuildsycoca6 >/dev/null 2>&1; fc-cache -f
/usr/lib/wisos/program-names
for one in /usr/share/applications/*.desktop; do
  ours="/usr/local/share/applications/${one##*/}"; [ -e "$ours" ] && one="$ours"
  grep -q '^NoDisplay=true' "$one" || echo "WISOS-INFO program ${one##*/}: $(grep -m1 '^Name=' "$one")"
done
as_user kbuildsycoca6 >/dev/null 2>&1
# A true sign-in: KDE itself must start our desktop.
# Only here Quickshell writes down why it crashed; people would get a window about it.
mkdir -p /etc/environment.d; echo WISOS_CRASHES=1 >/etc/environment.d/99-test.conf; as_user systemctl --user set-environment WISOS_CRASHES=1
chmod 755 /usr/lib/wisos/* /usr/bin/wisos-*
systemctl restart sddm; sleep 10
for ((i = 0; i < 60; i++)); do pgrep -u wisos -x quickshell && break; sleep 1; done
sleep 12
style() { as_user env QT_QPA_PLATFORM=offscreen XDG_CONFIG_DIRS=/usr/share/wisos/xdg:/etc/xdg wisos-style "$1"; }
desk_of() { one="$1"; shift; as_user quickshell ipc -p "/usr/share/wisos/shell/$one.qml" call "$@"; }
line() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call line "$@"; }
# As the desktop itself asks: from the user's own session, with the rights that has.
quick() { as_user systemd-run --user --wait --pipe --collect --quiet /usr/lib/wisos/shell-quick "$@"; }
notices() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call notices "$@"; }
say signs-in sh -c "pgrep -u wisos -x quickshell && ! pgrep -u wisos -x plasmashell"
say splash-gone sh -c "! pgrep -u wisos -x ksplashqml"
echo "WISOS-ASK picture rest"; sleep 4
# The W, the time and the controls answer to the mouse; a click beside closes.
echo "WISOS-ASK click 24 970"; sleep 3
say opens-programs test "$(line state)" = programs
echo "WISOS-ASK picture programs"; sleep 4
echo "WISOS-ASK keys esc"; sleep 2
echo "WISOS-ASK keys meta_l"; sleep 4
as_user grep -A3 -E "wisos.programs|application launcher" /home/wisos/.config/kglobalshortcutsrc
say windows-key test "$(line state)" = programs
[ "$(line state)" = programs ] || { line rise programs; sleep 2; }
echo "WISOS-ASK keys equal 1 2 minus 5"; sleep 7
echo "WISOS-ASK picture sum"; sleep 4
line titles | head -n 3; say sum sh -c "echo '$(line titles | head -n 1)' | grep -qw 7"
# Something that can be done by typing it, and the web below; then out again.
echo "WISOS-ASK keys backspace backspace backspace backspace backspace d i s t u r b"; sleep 5; echo "WISOS-ASK picture typed-deed"; sleep 4; echo "WISOS-INFO below the deed: $(line titles | head -n 2 | tr "\n" "|")"; say search-not-kde sh -c "! echo '$(line titles | tr '\n' '|')' | grep -q Notifications"; echo "WISOS-ASK keys ret"; sleep 2
say typed-deed test "$(notices isQuiet)" = true; notices quiet false
line rise programs; sleep 3; echo "WISOS-ASK picture programs-lately"; sleep 4
echo "WISOS-ASK keys esc"; sleep 2
say escape-closes test -z "$(line state)"
echo "WISOS-ASK click 24 970"; sleep 2
echo "WISOS-ASK keys c a l c u l"; sleep 7
echo "WISOS-ASK picture search"; sleep 4
echo "WISOS-ASK keys ret"; sleep 8
say opens-calculator pgrep -u wisos -f shell/calculator.qml
for one in 'wisos-program text' wisos-files; do as_user systemd-run --user --collect --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP $one; done; sleep 9
echo "WISOS-ASK picture windows"; sleep 4
# A right click on a program: its windows, its own actions and its place.
echo "WISOS-ASK click 65 970 right"; sleep 3
say dock-menu test "$(line state)" = task
line choices; echo "WISOS-ASK picture dock-menu"; sleep 4
echo "WISOS-ASK keys esc"; sleep 2
line menu 1; sleep 2; line choices; say dock-actions sh -c "echo '$(line choices)' | grep -qi private"
echo "WISOS-ASK keys esc"; sleep 2
where() { echo "WISOS-INFO memory $1: $(awk '/^Pss/ {printf "%s %d MB, ", $1, $2 / 1024}' /proc/$(pgrep -o -u wisos -x quickshell)/smaps_rollup)"; }
where "after the menus"
echo "WISOS-ASK click 969 970"; sleep 3
say opens-controls test "$(line state)" = controls
echo "WISOS-ASK picture controls"; sleep 4; where "after the controls"
echo "WISOS-ASK click 400 60"; sleep 3
line rise wallpaper; sleep 3
echo "WISOS-ASK picture wallpaper"; sleep 4; where "after the wallpapers"
echo "WISOS-ASK keys esc"; sleep 2
say click-beside-closes test -z "$(line state)"
PLAYERas_user wisos-activity photos "Copying photos" 40 "12 of 30"; sleep 2
as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call activities titles | grep -q photos; say activity test $? = 0
echo "WISOS-ASK picture wave"; sleep 4
echo "WISOS-ASK click 500 36"; sleep 3
say opens-now test "$(line state)" = happens
echo "WISOS-ASK picture now"; sleep 4
# The Island finds and does: a sum, then a timer that it shows itself.
echo "WISOS-ASK keys equal 1 2 minus 5"; sleep 7; echo "WISOS-ASK picture island-search"; sleep 4; say island-search sh -c "echo '$(line titles | head -n 1)' | grep -qw 7"
echo "WISOS-ASK keys backspace backspace backspace backspace backspace t i m e r spc 9 ret"; sleep 5; say island-timer grep -qE '"all": ?540' /home/wisos/.config/wisos-alarms.json; echo "WISOS-ASK picture island-timer"; sleep 4
line rise happens; sleep 3; echo "WISOS-ASK picture island-open"; sleep 4; rm -f /home/wisos/.config/wisos-alarms.json; as_user systemctl --user stop 'wisos-timer-*.timer'
echo "WISOS-ASK keys esc"; sleep 2; as_user wisos-activity photos --end; where "after the Island"
# The sign-in and the loading screen, each in a window over everything.
as_user timeout 14 sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/wisos >/run/greeter.log 2>&1 &
sleep 7; echo "WISOS-ASK picture sign-in"; sleep 8
grep -iE "error|\.qml" /run/greeter.log | head; say sign-in-screen sh -c "! grep -qE 'Error|is not a type|not defined|not installed' /run/greeter.log"
as_user env XDG_CONFIG_DIRS=/usr/share/wisos/xdg:/etc/xdg timeout 12 ksplashqml org.wisos.desktop --window --test >/run/splash.log 2>&1 &
sleep 3; echo "WISOS-ASK picture loading"; sleep 10; cat /run/splash.log | head
say loading-screen sh -c "! grep -qE 'Error|is not a type|not defined|not installed' /run/splash.log"
# KDE's file manager tells about copying in its own way.
as_user systemd-run --user --collect --unit=fake-copy python3 -c '
import dbus, time
bus = dbus.SessionBus()
server = dbus.Interface(bus.get_object("org.kde.kuiserver", "/JobViewServer"), "org.kde.JobViewServerV2")
path = server.requestView("org.kde.dolphin", 0, dbus.Dictionary({"immediate": True}, signature="sv"))
dbus.Interface(bus.get_object("org.kde.kuiserver", path), "org.kde.JobViewV3").update(dbus.Dictionary({"title": "Copying", "percent": dbus.UInt32(62)}, signature="sv"))
time.sleep(12)'; sleep 5
as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call activities titles | tee /run/titles; say kde-copying grep -q 62 /run/titles
echo "WISOS-ASK picture copying"; sleep 8
as_user pactl set-sink-volume @DEFAULT_SINK@ 40%; echo "WISOS-ASK keys volumeup"; sleep 3
as_user pactl get-sink-volume @DEFAULT_SINK@; say volume-key as_user sh -c '! pactl get-sink-volume @DEFAULT_SINK@ | grep -q " 40%"'
as_user notify-send --app-name=Letters "A new letter" "From the test. <b>Not bold</b>, only text."; sleep 2
echo "WISOS-ASK picture message"; sleep 8
echo "WISOS-INFO messages go to: $(as_user busctl --user status org.freedesktop.Notifications | grep -E "^(Comm|PID)=" | tr "\n" " ")"
say message-kept test "$(notices count)" = 1
echo "WISOS-ASK picture message-gone"; sleep 4
where "after the messages"
as_user plasma-apply-colorscheme BreezeDark; sleep 3
where "after the dark colours"
echo "WISOS-ASK click 969 970"; sleep 3
echo "WISOS-ASK picture night"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
# Opened ten times more: what grows each time is a leak, what stays is only a stock.
for what in controls wallpaper programs controls wallpaper; do
  for one in 1 2 3 4 5 6 7 8 9 10; do line rise $what; sleep 0.7; line rise $what; sleep 0.7; done; echo "WISOS-ASK keys esc"; sleep 13
  where "after ten times $what"
done
pid=$(as_user systemctl --user show -p MainPID --value plasma-plasmashell)
before=$(awk '{print $14 + $15}' /proc/$pid/stat); sleep 20; after=$(awk '{print $14 + $15}' /proc/$pid/stat)
memory=$(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$pid/smaps_rollup)
echo "WISOS-INFO waterline: $memory MB, $(( (after - before) * 100 / 20 / $(getconf CLK_TCK) )) % of one core at rest"
where "at the end"; say memory test "$memory" -lt 168
say still-running test "$(as_user systemctl --user show -p NRestarts --value plasma-plasmashell)" = 0
# After a crash it comes back, and no window is lost.
before=$(pgrep -u wisos -x kcalc); pkill -KILL -u wisos -x quickshell; sleep 6
say comes-back line state
mine() { as_user systemctl --user show -p MainPID --value plasma-plasmashell; }
# What Quickshell itself wrote down about its crashes.
crashes() { for one in /home/wisos/.cache/quickshell/crashes/*/report.txt; do [ -e "$one" ] && { echo "WISOS-INFO crash $one"; grep -vE '^ *$' "$one" | head -n 90 | cut -c1-220; mv "$one" "$one.seen"; for other in $(pgrep -u wisos -x quickshell); do [ "$other" = "$(mine)" ] || kill "$other"; done; }; done; }
crashes; upright=$(mine)
say window-kept test "$before" = "$(pgrep -u wisos -x kcalc)"
# Copied text: remembered, secrets not, and still there after its program closed.
cat >/run/clip.sh <<'END'
printf untyped | wl-copy; sleep 2; echo "WISOS-INFO without a type: $(wl-paste --list-types | tr '\n' ' ')"; wisos-clipboard forget; sleep 1
printf first | wl-copy --type text/plain; sleep 2; echo "WISOS-INFO after one: $(wl-paste --list-types | tr '\n' ' ') $(wisos-clipboard list)"; printf second | wl-copy --type text/plain; sleep 2
printf geheim | wl-copy --type x-kde-passwordManagerHint; sleep 2
wl-copy --clear; sleep 1; printf second | wl-copy --type text/plain; sleep 2; pkill wl-copy; sleep 3
END
as_user sh /run/clip.sh; as_user systemctl --user --no-pager status wisos-clipboard.service | head -n 20
echo "WISOS-INFO copied: $(as_user wisos-clipboard list), to paste: $(as_user wl-paste)"
say clipboard-remembers test "$(as_user wisos-clipboard list)" = '["second","first"]'
say clipboard-stays test "$(as_user timeout 5 wl-paste --no-newline)" = second
speech() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call speech "$@"; }
speech choose 16777272; sleep 3; echo "WISOS-ASK keys f9"; sleep 4; echo "WISOS-INFO speaking key: $(speech chosen)"; say speech-key sh -c "echo '$(speech chosen)' | grep -qE '^16777272 [1-9]'"
speech choose 268435542; sleep 2; echo "WISOS-INFO speaking key taken: $(speech chosen)"; say speech-key-taken sh -c "echo '$(speech chosen)' | grep -qE '^16777272 .*belongs'"
line rise speak; sleep 3; echo "WISOS-ASK picture speech-key"; sleep 4; line rise speak; sleep 1
was=$(speech chosen | cut -d' ' -f2); speech choose ctrl; sleep 2; echo "WISOS-ASK keys f9"; sleep 4; say speech-key-back test "$(speech chosen | cut -d' ' -f1,2)" = "ctrl $was"
line rise clipboard; sleep 3
echo "WISOS-ASK picture clipboard"; sleep 4
echo "WISOS-ASK keys 2"; sleep 3
say clipboard-used test "$(as_user timeout 5 wl-paste --no-newline)" = first
say clipboard-for-android test "$(as_user busctl --user call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardContents)" = 's "first"'
journalctl -b --no-pager -o cat _SYSTEMD_USER_UNIT=wisos-clipboard.service | tail -n 12
# Wi-Fi with two pretend radios: one is the network, the other one of this PC.
if modprobe mac80211_hwsim radios=2; then
  sleep 4; set -- $(ls /sys/class/net | grep ^wl)
  nmcli connection add type wifi ifname "$2" con-name pretend ssid WisOsTest mode ap wifi-sec.key-mgmt wpa-psk wifi-sec.psk waterline1 ipv4.method manual ipv4.addresses 10.9.0.1/24 ipv6.method disabled
  nmcli --wait 20 connection up pretend; sleep 3
  line rise networks; sleep 12; echo "WISOS-ASK picture networks"; sleep 4
  # There is no server for addresses, so "getting an address" is as far as it can come. Before that stands the password.
  echo "WISOS-ASK click 786 828"; sleep 3; echo "WISOS-ASK keys w a t e r l i n e 1"; sleep 3; echo "WISOS-ASK picture wifi-password"; sleep 4
  echo "WISOS-ASK keys ret"; sleep 12; nmcli -t -f DEVICE,STATE,CONNECTION device | cat
  say wifi-connects sh -c "nmcli -t -g GENERAL.STATE device show '$1' | grep -qE '^(7|8|9|10)0'"
  quick airplane on; say airplane-on sh -c "nmcli radio wifi | grep -qx disabled"
  line rise controls; sleep 4; echo "WISOS-ASK picture airplane"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
  quick airplane off; say airplane-off sh -c "nmcli radio wifi | grep -qx enabled"
  nmcli connection down pretend; nmcli connection delete WisOsTest
fi
say networks-no-crash test "$(mine)" = "$upright"; crashes; upright=$(mine)
echo "WISOS-ASK keys esc"; sleep 2
line rise power; sleep 3; echo "WISOS-ASK picture power"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
# Desktops, corners, the stage, the menu bar and stacks.
desk() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call desk "$@"; }
for what in system desks corners stack; do
  line rise $what; sleep 4; say panel-$what test "$(line state)" = $what
  echo "WISOS-ASK picture desk-$what"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
done
spaces() { as_user busctl --user get-property org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager count | cut -d" " -f2; }
was="$(desk count)"; echo "WISOS-INFO desktops: ours $was, KWin $(spaces)"; desk add; sleep 2; echo "WISOS-INFO after adding: ours $(desk count), KWin $(spaces)"; say desktop-added test "$(desk count)" = $((was + 1))
desk remove; sleep 2; say desktop-removed test "$(desk count)" = "$was"
as_user systemd-run --user --wait --pipe --collect --quiet /usr/lib/wisos/shell-desk corner bottomright windows
say hot-corner sh -c "runuser -u wisos -- env HOME=/home/wisos /usr/lib/wisos/shell-desk state | grep -q '\"bottomright\": \"windows\"'"
# Programs give their menus away only when they start after the bar came.
desk bar true; sleep 4
as_user systemd-run --user --collect dolphin /home/wisos; sleep 9
# Dolphin keeps its own menus hidden, so Calculator is asked.
as_user systemd-run --user --collect --unit=menus kcalc; sleep 7
# Where a menu gets lost: in the program, in KWin, or in our bar.
echo 'for (const one of workspace.windowList()) if (one.normalWindow) print("WISOS-KWIN " + one.resourceClass + " in front " + one.active + " menu " + one.hasApplicationMenu)' >/run/front.js; chmod 644 /run/front.js
menus_of() { number=$(as_user busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss /run/front.js "front$1" | cut -d" " -f2); as_user busctl --user call org.kde.KWin "/Scripting/Script$number" org.kde.kwin.Script run; sleep 1; journalctl -b --no-pager -o cat | grep "WISOS-KWIN" | tail -n 6; }
menus_of 1; echo "WISOS-INFO in front: $(desk front)"; as_user busctl --user list --no-legend | grep -i -E "menu|registrar" | cut -c1-120
echo "WISOS-INFO titles in the bar: $(desk menus)"; say program-menus sh -c "echo '$(desk menus)' | grep -qE 'File|Edit'"
echo "WISOS-ASK picture menu-bar"; sleep 4
desk open "$(desk menus | cut -d' ' -f1)"; sleep 3; echo "WISOS-INFO in the first menu: $(desk page)"; say menu-filled test -n "$(desk page)"
echo "WISOS-ASK picture menu-open"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
desk open window; sleep 2; echo "WISOS-ASK picture menu-window"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
desk stage true; sleep 4; say stage-aside test "$(desk aside)" -ge 1
echo "WISOS-ASK picture stage"; sleep 4
desk stage false; sleep 3; say stage-ends test "$(as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call windows shown)" -ge 2
desk bar false
for one in a.png b.png c.pdf d.pdf e.mp3; do as_user touch "/home/wisos/Desktop/$one"; done
desk tidy true; sleep 4; as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call windows away; sleep 3; echo "WISOS-ASK picture stacks"; sleep 4
as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call windows back; sleep 2
desk tidy false; rm -f /home/wisos/Desktop/{a,b}.png /home/wisos/Desktop/{c,d}.pdf /home/wisos/Desktop/e.mp3
# A full-screen window gets a desktop of its own, and the desktop goes with it.
as_user systemd-run --user --wait --pipe --collect --quiet /usr/lib/wisos/shell-desk fullscreen on; sleep 3
as_user systemd-run --user --collect --unit=filling konsole --fullscreen; sleep 8; say full-screen-desktop test "$(desk count)" = $((was + 1))
as_user systemctl --user stop filling; sleep 4; say full-screen-ends test "$(desk count)" = "$was"
as_user systemd-run --user --wait --pipe --collect --quiet /usr/lib/wisos/shell-desk fullscreen off
pkill -u wisos -x kcalc; pkill -u wisos -x dolphin; pkill -u wisos -f 'shell/(files|text|calculator).qml'; sleep 2
# Our Files. A file must never get lost: not on a full disk, not with equal names.
ours() { as_user quickshell ipc -p /usr/share/wisos/shell/files.qml call files "$@"; }
T=/home/wisos/Trial; as_user mkdir -p $T/Inner "$T/A & B #1"; echo one | as_user tee $T/note.txt >/dev/null; echo other | as_user tee $T/Inner/same.txt >/dev/null; echo mine | as_user tee $T/same.txt >/dev/null
as_user cp /usr/share/wisos/styles/waterline.png $T/photo.png; as_user head -c 6000000 /dev/urandom | as_user tee $T/big.bin >/dev/null; before="$(sha256sum <$T/big.bin)"
as_user systemd-run --user --collect wisos-files $T; sleep 9; ours state
say files-opens sh -c "echo '$(ours state)' | grep -q '^file://$T grid 6 .* good$'"
for what in grid list columns gallery; do ours display $what; ours choose photo.png; sleep 3; say files-view-$what sh -c "echo '$(ours state)' | grep -q ' $what 6 '"; echo "WISOS-ASK picture files-$what"; sleep 4; done
ours display grid; ours choose note.txt; ours details; sleep 1; ours peek; sleep 3; echo "WISOS-ASK picture files-peek"; sleep 4
say files-peek sh -c "echo '$(ours state)' | grep -q ' peek '"; echo "WISOS-ASK keys esc"; sleep 2
ours choose note.txt; ours act copy; sleep 1; ours go "file://$T/Inner"; sleep 2; ours act paste; sleep 4; say files-copy cmp $T/note.txt $T/Inner/note.txt
# The same name: it must ask, and until then both stay as they are.
ours go "file://$T"; sleep 2; ours choose same.txt; ours act copy; sleep 1; ours go "file://$T/Inner"; sleep 2; ours act paste; sleep 4; echo "WISOS-ASK picture files-same-name"; sleep 4
say files-same-name sh -c "grep -qx other $T/Inner/same.txt && grep -qx mine $T/same.txt"; say files-asks-ours pgrep -u wisos -f shell/ask.qml; echo "WISOS-ASK keys ret"; sleep 4
say files-keeps-both sh -c "grep -qx other $T/Inner/same.txt && test \$(grep -lx mine $T/Inner/same*.txt | wc -l) = 1"
# Deleting for good asks first, and Esc leaves everything as it is.
ours choose same.txt; ours act del; sleep 4; echo "WISOS-ASK picture files-delete"; sleep 4; say files-delete-asks pgrep -u wisos -f shell/ask.qml; echo "WISOS-ASK keys esc"; sleep 3; say files-delete-stays test -f $T/Inner/same.txt
# A disk of 3 MB, and a file of 6 MB that is moved there.
truncate -s 3M /run/small.img; mkfs.ext4 -q /run/small.img; mkdir -p /mnt/small; mount -o loop /run/small.img /mnt/small; chown wisos /mnt/small
ours go "file://$T"; sleep 2; ours choose big.bin; ours act cut; sleep 1; ours go file:///mnt/small; sleep 2; ours act paste; sleep 6; echo "WISOS-ASK picture files-full-disk"; sleep 4
say files-full-disk test "$(sha256sum <$T/big.bin)" = "$before"; echo "WISOS-ASK keys esc"; sleep 2
# A stick that is pulled out while a file moves there: the file must still be at home.
truncate -s 90M /run/stick.img; mkfs.ext4 -q /run/stick.img; loop="$(losetup -f --show /run/stick.img)"; modprobe dm-delay; size="$(blockdev --getsz "$loop")"
dmsetup create stick --table "0 $size delay $loop 0 8"; mkdir -p /mnt/stick; mount -o sync /dev/mapper/stick /mnt/stick; chown wisos /mnt/stick
as_user head -c 60000000 /dev/urandom | as_user tee $T/film.bin >/dev/null; film="$(sha256sum <$T/film.bin)"
ours go "file://$T"; sleep 2; ours choose film.bin; ours act cut; sleep 1; ours go file:///mnt/stick; sleep 2; ours act paste; sleep 2
echo "WISOS-INFO on the stick when it goes: $(du -k /mnt/stick/film.bin* 2>/dev/null | cut -f1 | tr '\n' ' ')k of 58594"
dmsetup suspend --noflush --nolockfs stick; dmsetup load stick --table "0 $size error"; dmsetup resume stick; sleep 8; echo "WISOS-ASK picture files-stick-gone"; sleep 4
say files-stick-gone test "$(sha256sum <$T/film.bin)" = "$film"; echo "WISOS-ASK keys esc"; sleep 2; ours go "file://$T"; sleep 2; umount -l /mnt/stick; rm -f $T/film.bin
# A folder that may not be read says so.
mkdir -p /mnt/shut; chmod 700 /mnt/shut; ours go file:///mnt/shut; sleep 3; ours state; say files-closed sh -c "! echo '$(ours state)' | grep -q ' good$'"
ours go "file://$T"; sleep 2; ours choose note.txt; ours act bin; sleep 4; say files-bin sh -c "! test -e $T/note.txt && test -e /home/wisos/.local/share/Trash/files/note.txt"
ours go "filenamesearch:/?search=same&url=file%3A%2F%2F%2Fhome%2Fwisos%2FTrial&title=same"; sleep 6; ours state; say files-search sh -c "echo '$(ours state)' | grep -qE ' grid [1-9]'"
echo "WISOS-INFO files: $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$(pgrep -f -o -u wisos 'quickshell -p .*files.qml')/smaps_rollup) MB"
journalctl -b --no-pager -o cat | grep -E "files.qml|FilesWindow|FolderView|Places.qml|Peek.qml|FileDetails" | sort -u | head -n 20
pkill -u wisos -f files.qml; umount /mnt/small; sleep 2
# What opens when a file is used, whoever asks: ours, never KDE's.
opens() { as_user systemd-run --user --collect --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP kde-open "$2"; sleep 8; say "opens-$1" pgrep -u wisos -f "shell/$1.qml"; }
echo words | as_user tee $T/words.txt >/dev/null
opens files $T; opens pictures $T/photo.png; opens text $T/words.txt; echo "WISOS-ASK picture opened"; sleep 4
for one in audio/mpeg=wisos-player video/mp4=wisos-player image/jpeg=wisos-pictures inode/directory=wisos-files; do test "$(as_user xdg-mime query default "${one%=*}")" = "${one#*=}.desktop" || echo "WISOS-INFO $one opens in $(as_user xdg-mime query default "${one%=*}")"; done | tee /run/others; say opens-the-rest test ! -s /run/others
pkill -u wisos -f 'shell/(files|pictures|text).qml'; sleep 2
# "Show in folder" of a browser.
as_user busctl --user call org.freedesktop.FileManager1 /org/freedesktop/FileManager1 org.freedesktop.FileManager1 ShowItems ass 1 "file://$T/words.txt" ""; sleep 9; ours state; say show-in-folder sh -c "echo '$(ours state)' | grep -qE '^file://$T [a-z]+ [0-9]+ 1 '"; echo "WISOS-ASK picture show-in-folder"; sleep 4; pkill -u wisos -f files.qml; sleep 1
# Questions are asked in our look, and the answer arrives.
question() { rm -f /run/said; (as_user kdialog --title "Test" "$@" >/run/said; echo "ended $?" >>/run/said) & sleep 7; }
question --menu "Which one?" a Apple b Banana c Cherry; say question-ours pgrep -u wisos -f shell/ask.qml; echo "WISOS-ASK picture question-menu"; sleep 4; echo "WISOS-ASK keys c ret"; sleep 4; say question-menu test "$(tr '\n' ' ' </run/said)" = "c ended 0 "
question --password "The password of the disk"; echo "WISOS-ASK keys a b c"; sleep 3; echo "WISOS-ASK picture question-password"; sleep 4; echo "WISOS-ASK keys ret"; sleep 4; say question-password test "$(tr '\n' ' ' </run/said)" = "abc ended 0 "
question --warningcontinuecancel "Everything on this disk will be erased."; echo "WISOS-ASK picture question-warning"; sleep 4; echo "WISOS-ASK keys esc"; sleep 4; say question-cancel test "$(cat /run/said)" = "ended 1"
# Choosing a file: by its first letter, a name that is there already, a folder, and the way browsers ask.
question --title "A picture" --getopenfilename $T "image/png"; echo "WISOS-ASK keys p"; sleep 2; echo "WISOS-ASK picture pick-open"; sleep 4; echo "WISOS-ASK keys ret"; sleep 4; say pick-open test "$(tr '\n' ' ' </run/said)" = "$T/photo.png ended 0 "
question --getopenfilename $T "image/png"; echo "WISOS-ASK keys w o r ret"; sleep 4; say pick-only-what-fits pgrep -u wisos -f shell/pick.qml; echo "WISOS-ASK keys esc"; sleep 4; say pick-cancel test "$(cat /run/said)" = "ended 1"
words="$(sha256sum <$T/words.txt)"; question --getsavefilename $T/words.txt; echo "WISOS-ASK keys ret"; sleep 3; echo "WISOS-ASK picture pick-replace"; sleep 4; say pick-asks-before-replacing pgrep -u wisos -f shell/pick.qml
echo "WISOS-ASK keys ret"; sleep 4; say pick-save test "$(tr '\n' ' ' </run/said)" = "$T/words.txt ended 0 "; say pick-touches-nothing test "$(sha256sum <$T/words.txt)" = "$words"
question --getexistingdirectory $T; echo "WISOS-ASK picture pick-folder"; sleep 4; echo "WISOS-ASK keys esc"; sleep 4
as_user systemctl --user restart xdg-desktop-portal; sleep 4
# Like a browser, the one that asks stays: when it goes, the window goes too.
cat >/run/asks.py <<'END'
import time
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.call_sync("org.freedesktop.portal.Desktop", "/org/freedesktop/portal/desktop", "org.freedesktop.portal.FileChooser", "OpenFile", GLib.Variant("(ssa{sv})", ("", "For a browser", {})), None, 0, 20000)
time.sleep(60)
END
as_user python3 /run/asks.py & sleep 9; say pick-for-browsers pgrep -u wisos -f shell/pick.qml; echo "WISOS-ASK picture pick-browser"; sleep 4
pkill -u wisos -f /run/asks.py; sleep 4; say pick-leaves-with-browser sh -c "! pgrep -u wisos -f shell/pick.qml"
say question-leaves-nothing sh -c '! ls -d /run/user/*/wisos-ask.* 2>/dev/null'
# The list of programs, as the user sees it.
for one in /usr/share/applications/*.desktop; do ours="/usr/local/share/applications/${one##*/}"; test -e "$ours" && one="$ours"; grep -q '^NoDisplay=true' "$one" || sed -n 's/^Name=//p' "$one" | head -n 1; done | sort >/run/names
echo "WISOS-INFO programs: $(tr '\n' ',' </run/names)"; say no-kde-names sh -c "! grep -qiE 'kde|plasma|dolphin|konsole|kate|gwenview|kcalc|spectacle|debian|linux' /run/names"; say no-doubles sh -c 'test -z "$(uniq -d /run/names)"'
# The Wis programs: each opens, does its work, and is looked at.
program() { as_user quickshell ipc -p "/usr/share/wisos/shell/$1.qml" call program "${@:2}"; }
start() { as_user systemd-run --user --collect --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP "$@"; }
start wisos-program calculator; sleep 7; program calculator write "20% of 80"; sleep 3; say calculator test "$(program calculator state)" = 16; echo "WISOS-ASK picture calculator"; sleep 4; pkill -u wisos -f shell/calculator.qml
start wisos-program notes; sleep 7; program notes create; sleep 3; program notes write "- [ ] Buy milk"; sleep 3; program notes state; echo "WISOS-ASK picture notes"; sleep 4
say notes-saved sh -c "grep -rqx -- '- \\[ \\] Buy milk' /home/wisos/Documents/Notes"; program notes todo; sleep 2; echo "WISOS-ASK picture notes-todo"; sleep 4; pkill -u wisos -f shell/notes.qml
start sleep 500; start wisos-program monitor; sleep 12; program monitor state; say monitor sh -c "echo '$(program monitor state)' | grep -qE '^[1-9]'"; echo "WISOS-ASK picture monitor"; sleep 4
echo "WISOS-INFO monitor: $(ps -o %cpu=,rss= -C shell-tasks -C python3 -u wisos 2>/dev/null | head -n 2 | tr '\n' ' ')"; pkill -u wisos -f shell/monitor.qml
as_user mkdir -p /home/wisos/Pictures; as_user cp /usr/share/wisos/styles/waterline.png "/home/wisos/Pictures/a b.png"; start wisos-program pictures "/home/wisos/Pictures/a b.png"; sleep 8; program pictures state; say pictures sh -c "echo '$(program pictures state)' | grep -q 'a b.png shown'"; echo "WISOS-ASK picture pictures"; sleep 4
program pictures change x; sleep 3; echo "WISOS-ASK picture pictures-change"; sleep 4; program pictures save; sleep 5; say pictures-copy test -s "/home/wisos/Pictures/a b (changed).png"; pkill -u wisos -f shell/pictures.qml
# A packed file: look inside, take out all of it, and a part of it. The menu of Files does the same.
A=/home/wisos/Packed; as_user mkdir -p $A/Trip/Day; echo one | as_user tee $A/Trip/one.txt >/dev/null; echo two | as_user tee $A/Trip/Day/two.txt >/dev/null
start wisos-pack zip $A/Trip; sleep 3; say archives-pack test -s $A/Trip.zip
start wisos-program archives $A/Trip.zip; sleep 8; program archives enter Trip; sleep 1; echo "WISOS-INFO archives $(program archives state)"; say archives sh -c "test \"$(program archives state)\" = 'Trip.zip Trip 2 4 0 good -'"
echo "WISOS-ASK picture archives"; sleep 4; program archives choose Trip/one.txt; program archives take; sleep 3; say archives-part sh -c "test \"$(find $A -name 'one*' | wc -l)\" = 2"
pkill -u wisos -f shell/archives.qml; start wisos-pack here $A/Trip.zip; sleep 3; say archives-here grep -qx two "$A/Trip (2)/Day/two.txt"
# A PDF: read it, find words, turn the page; with a password, and damaged.
install -o wisos /usr/share/wisos/three-pages.pdf /home/wisos/book.pdf; say opens-pdf test "$(as_user xdg-mime query default application/pdf)" = wisos-documents.desktop
start wisos-program documents /home/wisos/book.pdf; sleep 9; program documents find river; sleep 2; echo "WISOS-INFO documents $(program documents state)"; say documents sh -c "test \"$(program documents state)\" = 'book.pdf good 1 3 2 width'"
echo "WISOS-ASK picture documents"; sleep 4; program documents page 3; sleep 2; say documents-page sh -c "case \"$(program documents state)\" in *' good 3 3 '*) ;; *) exit 1;; esac"
pkill -u wisos -f shell/documents.qml; head -c 300 /home/wisos/Pictures/"a b.png" | as_user tee /home/wisos/bad.pdf >/dev/null; start wisos-program documents /home/wisos/bad.pdf; sleep 8; say documents-damaged sh -c "case \"$(program documents state)\" in 'bad.pdf trouble '*) ;; *) exit 1;; esac"; pkill -u wisos -f shell/documents.qml
# The parts of this PC and what went wrong.
start wisos-program devices; sleep 8; echo "WISOS-INFO devices $(program devices state)"; say devices sh -c "case \"$(program devices state)\" in good\ [1-9]*) ;; *) exit 1;; esac"; echo "WISOS-ASK picture devices"; sleep 4
program devices look true; sleep 2; echo "WISOS-ASK picture devices-problems"; sleep 4; pkill -u wisos -f shell/devices.qml
as_user python3 -c '
import math, os, struct, wave
os.makedirs("/home/wisos/Music/Band", exist_ok=True); os.makedirs("/home/wisos/Videos", exist_ok=True)
for name, tone in (("1 First", 440), ("2 Second", 330)):
    with wave.open(f"/home/wisos/Music/Band/{name}.wav", "wb") as out:
        out.setparams((1, 2, 16000, 0, "NONE", ""))
        out.writeframes(b"".join(struct.pack("<h", int(3000 * math.sin(i * tone * 6.283 / 16000))) for i in range(16000 * 60)))
# ffmpeg looks inside, not at the name: this one is the simplest kind of film there is.
with open("/home/wisos/Videos/Lake.mkv", "wb") as out:
    out.write(b"YUV4MPEG2 W160 H120 F10:1 Ip A1:1 C420jpeg\n")
    for i in range(300):
        out.write(b"FRAME\n" + bytes((x + y + i * 3) % 256 for y in range(120) for x in range(160)) + bytes([90]) * 4800 + bytes([160]) * 4800)'
start wisos-files /home/wisos/Music/Band; sleep 8; ours go file:///home/wisos/Music/Band; sleep 3; ours choose "1 First.wav"; ours peek; sleep 5; echo "WISOS-ASK picture files-peek-music"; sleep 4
say files-peek-plays sh -c "runuser -u wisos -- env XDG_RUNTIME_DIR=/run/user/1000 pw-dump | grep -q Stream/Output/Audio"; pkill -u wisos -f shell/files.qml; sleep 1
start wisos-program player; sleep 9; program player play 0; sleep 4; program player state; say player-sound sh -c "echo '$(program player state)' | grep -qE '^2 1 plays sound [1-9][0-9]* heard 1 First'"; echo "WISOS-ASK picture player-list"; sleep 4
keys() { as_user busctl --user "$@"; }
say player-keys sh -c "echo '$(keys get-property org.mpris.MediaPlayer2.wisos /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player PlaybackStatus)' | grep -q Playing"; line rise happens; sleep 3; echo "WISOS-ASK picture player-island"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
keys call org.mpris.MediaPlayer2.wisos /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player Next; sleep 3; program player display stage; sleep 2; echo "WISOS-ASK picture player-song"; sleep 4; say player-next sh -c "echo '$(program player state)' | grep -qE 'sound [0-9] heard 2 Second'"
# A file opened from elsewhere goes to the player that is open.
start wisos-program player /home/wisos/Videos/Lake.mkv; sleep 6; program player state; say player-film sh -c "echo '$(program player state)' | grep -qE 'plays film [1-9][0-9]* heard Lake'"; say player-one test "$(pgrep -cu wisos -f shell/player.qml)" = 1; echo "WISOS-ASK picture player-film"; sleep 4
as_user journalctl --user --no-pager -o cat -n 300 | grep -iE "player|multimedia|ffmpeg" | sort -u | head -15; pkill -u wisos -f shell/player.qml
as_user sh -c 'printf "def hello():\n    return \"caf\303\251\302\240x\"\n" >/home/wisos/Documents/try.py'; start wisos-program text /home/wisos/Documents/try.py; sleep 8; program text state; say text-opens sh -c "echo '$(program text state)' | grep -q '^1 try.py saved calm 3 Python'"
program text write "# more"; sleep 1; program text find hello; sleep 2; echo "WISOS-ASK picture text"; sleep 4; program text save; sleep 2; say text-saves sh -c "printf 'def hello():\n    return \"caf\303\251\302\240x\"\n# more' | cmp - /home/wisos/Documents/try.py"
program text write " unsaved"; sleep 3; pkill -9 -u wisos -f shell/text.qml; sleep 1; start wisos-program text; sleep 7; program text state; say text-comes-back sh -c "echo '$(program text state)' | grep -q 'try.py changed'"; pkill -u wisos -f shell/text.qml
start wisos-program calendar; sleep 7; program calendar add "Dentist; 2 o'clock" 14:00 weekly 10; sleep 5; program calendar state; say calendar-keeps sh -c "echo '$(program calendar state)' | grep -qE ' 1 [1-6] good$'"
say calendar-waits sh -c "runuser -u wisos -- env XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active wisos-dates.timer"; echo "WISOS-ASK picture calendar"; sleep 4
echo "WISOS-INFO calendar: $(program calendar days)"; say calendar-days python3 -c "import re, sys; w, h, a, b = map(int, re.findall(r'[0-9]+', sys.argv[1])); sys.exit(not (a - 8 < w <= a and b - 8 < h <= b and a > 300))" "$(program calendar days)"
# Due since a minute, as if the PC had been off: it is told now.
as_user sh -c 'cd ~/.local/share/wisos/calendar && sed -i "s/T140000/T$(date +%H%M)00/; s/-PT10M/-PT0M/" *.ics && echo 1000 >told'; as_user systemctl --user start wisos-dates.service; sleep 3; echo "WISOS-ASK picture calendar-tells"; sleep 4
say calendar-tells test "$(as_user sh -c 'cat ~/.local/share/wisos/calendar/told')" -gt 1000; pkill -u wisos -f shell/calendar.qml
start wisos-screenshot; sleep 9; echo "WISOS-INFO screenshot: $(program shot state)"; say shot-taken sh -c "echo '$(program shot state)' | grep -qE '^[0-9]{3,}x[0-9]{3,} good'"
program shot choose 100 100 400 300; sleep 2; echo "WISOS-ASK picture screenshot"; sleep 4; program shot take save; sleep 4
say shot-saved sh -c "file /home/wisos/Pictures/Screenshots/*.png | grep -q '400 x 300'"; say shot-leaves sh -c "! pgrep -u wisos -f shell/shot.qml && ! ls -d /run/user/1000/wisos-shot.*"
start wisos-program clock; sleep 7; program clock timer 4; sleep 2; program clock display timer; sleep 1; echo "WISOS-ASK picture clock"; sleep 6; say timer-rings pgrep -u wisos -f 'notify-send --app-name=Clock'; echo "WISOS-ASK picture clock-rings"; sleep 4; pkill -u wisos -f app-name=Clock; pkill -u wisos -f shell/clock.qml; sleep 3
seen="$(as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call windows shown)"; start wisos-terminal-window; sleep 7; say terminal-window sh -c "pgrep -u wisos -f terminal/bashrc"; echo "WISOS-ASK keys e c h o spc h i spc minus minus spc w i s o s ret"; sleep 9; echo "WISOS-ASK picture terminal-window"; sleep 6; say terminal-seen test "$(as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call windows shown)" -gt "$seen"; pkill -u wisos -f wisos-terminal-window; sleep 2
# The panels behind the quick controls.
nmcli connection add type wireguard ifname wgtest con-name "Work" autoconnect no wireguard.private-key "$(head -c 32 /dev/urandom | base64)" ipv4.method manual ipv4.addresses 10.8.0.2/32 ipv6.method disabled
missing=0
for what in bluetooth screens ease share speakers vpn night arrange; do
  line rise $what; sleep 4; [ "$(line state)" = $what ] || missing=1
  echo "WISOS-ASK picture quick-$what"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
done
say quick-panels test $missing = 0
quick state; echo
quick vpn "$(nmcli -g connection.uuid connection show Work)" on; say private-network sh -c "nmcli -t -f NAME connection show --active | grep -qx Work"
nmcli connection delete Work
quick sticky on; say keys-stay test "$(as_user kreadconfig6 --file kaccessrc --group Keyboard --key StickyKeys)" = true
quick sticky off
quick warmth 3000; say warmth test "$(as_user kreadconfig6 --file kwinrc --group NightColor --key NightTemperature)" = 3000
# This PC has one screen: it must refuse to switch that one off.
quick screens other; say one-screen-stays test $? = 1
# A question of ours goes by its title, not by the name of KDE's helper.
as_user systemd-run --user --quiet --unit=own-name kdialog --title "About this PC" --msgbox "Test"; sleep 4
echo "WISOS-INFO question: $(desk_of waterline desk front)"; say own-name sh -c "echo '$(desk_of waterline desk front)' | grep -q '\"name\":\"About this PC\"'"; echo "WISOS-ASK picture own-name"; sleep 3
as_user systemctl --user stop own-name.service
# All shapes of the Island, and one of them opened. No message may lie over them.
notices clear; sleep 1; wrong=""
for shape in wave pebble notch pearls dial sunrise leaf facet ribbon thread; do desk_of waterline desk shape $shape; sleep 2; echo "WISOS-INFO shape $(desk_of waterline desk island)"; echo "WISOS-ASK picture shape-$shape"; sleep 3; desk_of waterline desk island | grep -q "^$shape [1-9]" || wrong="$wrong $shape"; done
say island-shapes test -z "$wrong"
desk_of waterline desk shape dial; sleep 1; line rise happens; sleep 3; echo "WISOS-ASK picture shape-dial-open"; sleep 3; say island-opens-in-shape sh -c "echo '$(desk_of waterline desk island)' | grep -qE '^dial 4[0-9][0-9]x[1-9][0-9][0-9]'"; echo "WISOS-ASK keys esc"; sleep 2
line rise island; sleep 2; echo "WISOS-ASK picture island-choice"; sleep 3; echo "WISOS-ASK keys esc"; sleep 2
desk_of waterline desk shape pebble; sleep 1; say island-kept grep -q '"islandWaterline": *"pebble"' /home/wisos/.config/wisos-desk.json
# Quiet for 25 minutes: the island says so, and a message waits without showing.
line rise focus; sleep 3; echo "WISOS-ASK picture focus"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
notices focus 25; sleep 2
as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call activities titles | grep -q "Focus: 25"; say focus-shown test $? = 0
notices quiet false; sleep 1
as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call activities titles | grep -q Focus; say focus-ends test $? = 1
# The lock screen: a wrong password keeps it shut, the right one opens it.
echo "wisos:blue1water" | chpasswd
# What the lock screen really hands over, with the time: the password is only for this test.
cat >/run/said <<'END'
#!/bin/sh
echo "$(date +%T) $(tr -d '\0')" >>/tmp/said
END
chmod 755 /run/said; touch /tmp/said; chmod 666 /tmp/said; [ -e /etc/pam.d/kde ] || cp /usr/lib/pam.d/kde /etc/pam.d/kde; sed -i '0,/^@include common-auth\|^auth/s||auth optional pam_exec.so quiet expose_authtok /run/said\n&|' /etc/pam.d/kde; grep -v '^#' /etc/pam.d/kde | head -4
locked() { as_user busctl --user call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver GetActive | grep -q "$1"; }
as_user busctl --user --expect-reply=no call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver Lock; sleep 8
say locks locked true; echo "WISOS-ASK picture locked"; sleep 4
# Clicks count in thousandths of the screen. The song can be stopped and started again; the PC stays locked.
was="$(cat /tmp/player-state)"; echo "WISOS-ASK click 592 790"; sleep 4; now="$(cat /tmp/player-state)"; echo "WISOS-INFO song while locked: $was, then $now"
say lock-song test -n "$now" -a "$was" != "$now"; echo "WISOS-ASK click 592 790"; sleep 4
say lock-parts sh -c "! journalctl -b --no-pager -o cat | grep -E 'SongCard|PowerSign|KeyboardKey|WaterDate'"
echo "WISOS-ASK keys w r o n g"; sleep 2; echo "WISOS-ASK keys ret"; sleep 3; echo "WISOS-ASK picture locked-wrong"; sleep 5
say lock-holds locked true
echo "WISOS-ASK keys b l u e 1 w a t e r"; sleep 3; echo "WISOS-ASK keys ret"; began=$SECONDS
until locked false || ((SECONDS - began > 25)); do sleep 1; done
echo "WISOS-INFO unlocked after $((SECONDS - began)) s, now $(date +%T), handed over: $(tr "\n" "|" </tmp/said)"; say lock-opens locked false
journalctl -b --no-pager -o cat | grep -iE "pam_unix.*(auth|kde)" | tail -4 | cut -c1-160
journalctl -b --no-pager -o cat | grep -iE "LockScreen|lockscreen|org.wisos.lock" | sort -u | head
say lock-is-ours sh -c "! journalctl -b --no-pager -o cat | grep -qiE 'load lockscreen QML|lockscreen QML outdated'"
locked false || { loginctl unlock-sessions; sleep 3; }
# The right password typed at once after a wrong one: nothing of it may be lost in the short wait.
as_user busctl --user --expect-reply=no call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver Lock; sleep 8
echo "WISOS-ASK keys w r o n g ret b l u e 1 w a t e r ret"; sleep 4; began=$SECONDS
until locked false || ((SECONDS - began > 25)); do sleep 1; done
echo "WISOS-INFO quick, now $(date +%T), handed over: $(tr "\n" "|" </tmp/said)"; say lock-quick locked false; locked false || { echo "WISOS-ASK picture locked-quick"; sleep 4; loginctl unlock-sessions; sleep 3; }
# Widgets: the gallery, and four on the desktop. With real values, and quiet.
echo "WISOS-ASK picture large-date"; sleep 4
line rise widgets; sleep 5; echo "WISOS-ASK picture widgets"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
as_user sh -c "cat >/home/wisos/.config/wisos-widgets.json" <<'END'
[{"id":1,"name":"Hands","look":"Surface","colour":"Own","right":24,"top":40},{"id":2,"name":"Month","look":"Paper","colour":"Coral","right":204,"top":40},{"id":3,"name":"Memory","look":"Colour","colour":"Violet","right":24,"top":220},{"id":4,"name":"Moon","look":"Night","colour":"Own","right":204,"top":220},{"id":5,"name":"Processor","look":"Clear","colour":"Sun","right":24,"top":400}]
END
windows() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call windows "$@"; }
as_user systemd-run --user --collect kcalc; sleep 7; before="$(windows shown)"; sleep 14; windows away; sleep 3
say desk-clear test "$before:$(windows shown)" = "${before/#0/none}:0"
shown=$before
echo "WISOS-ASK picture widgets-desk"; sleep 4
pid=$(pgrep -o -u wisos -x quickshell)
song() { as_user busctl --user call org.mpris.MediaPlayer2.wisostest /org/mpris/MediaPlayer2 org.mpris.MediaPlayer2.Player PlayPause >/dev/null; sleep 3; cat /tmp/player-state; }
busy_part() { before=$(awk '{print $14 + $15}' /proc/$pid/stat); sleep 20; after=$(awk '{print $14 + $15}' /proc/$pid/stat); echo $(( (after - before) * 1000 / 20 / $(getconf CLK_TCK) )); }
# At rest, and with the bars of the music moving: two different things, so measured one by one.
state="$(song)"; [ "$state" = Paused ] || state="$(song)"; part=$(busy_part)
echo "WISOS-INFO with five widgets: $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$pid/smaps_rollup) MB, $part thousandths of one core, song $state"
say widgets-quiet test "$part" -lt 20
state="$(song)"; part=$(busy_part); echo "WISOS-INFO with five widgets and music: $part thousandths of one core, song $state"
say music-quiet test "$state" = Playing -a "$part" -lt 50
desk side true; sleep 7; echo "WISOS-INFO at the side: $(desk gauges)"; say side-shows sh -c "echo '$(desk gauges)' | grep -q 'memory [1-9]'"; echo "WISOS-ASK picture side-tab"; sleep 4
desk gauge memory; sleep 2; say side-chosen sh -c "! echo '$(desk gauges)' | grep -q memory"; desk gauge memory; line rise side; sleep 3; echo "WISOS-ASK picture side-choices"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2; desk side false; sleep 2
# News from what was kept: this virtual PC has no internet. A click turns to the next ones.
as_user sh -c 'mkdir -p ~/.cache/wisos/news; { echo "<feed><title>x</title>"; for i in 1 2 3 4 5 6 7 8; do echo "<entry><title>Headline number $i of the test, which is long enough for two lines</title><link href=\"https://a.example/$i\"/><published>2027-01-01T0$i:00:00Z</published></entry>"; done; echo "</feed>"; } >~/.cache/wisos/news/huggingface.xml; cp ~/.config/wisos-widgets.json /tmp/widgets-before'
say news-kept sh -c "runuser -u wisos -- env HOME=/home/wisos /usr/lib/wisos/shell-news get AI | grep -q 'Headline number 8'"
as_user sh -c 'echo "[{\"id\":1,\"name\":\"AI page\",\"look\":\"Surface\",\"colour\":\"Own\",\"right\":24,\"top\":40},{\"id\":2,\"name\":\"AI top story\",\"look\":\"Colour\",\"colour\":\"Violet\",\"right\":384,\"top\":40}]" >~/.config/wisos-widgets.json'; sleep 6; echo "WISOS-ASK picture widget-news"; sleep 4
as_user cp /tmp/widgets-before /home/wisos/.config/wisos-widgets.json; sleep 3
# The music widget is no picture only: its button reaches the player.
as_user sed -i 's/^\[/[{"id":9,"name":"Music folder","look":"Surface","colour":"Own","right":24,"top":560},/' /home/wisos/.config/wisos-widgets.json; sleep 4; echo "WISOS-ASK picture widget-music"; sleep 4
was="$(cat /tmp/player-state)"; echo "WISOS-ASK click 848 870"; sleep 4; now="$(cat /tmp/player-state)"; echo "WISOS-INFO song: $was, then $now"; say widget-plays test -n "$now" -a "$was" != "$now"
echo "WISOS-ASK click 848 870"; sleep 4
windows back; sleep 3; echo "WISOS-INFO windows: before $shown, back $(windows shown)"; say desk-back test "$(windows shown)" = "$shown"
say desktop-no-crash test "$(mine)" = "$upright"; crashes
# The Terminal and the icons of this design.
as_user systemd-run --user --collect --unit=terminal-test --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP konsole; sleep 7
echo "WISOS-ASK keys l s ret"; sleep 2; echo "WISOS-ASK keys f a l s e ret"; sleep 3; echo "WISOS-ASK picture terminal"; sleep 4
say terminal sh -c "pgrep -u wisos -f 'rcfile /usr/share/wisos/terminal/bashrc' && test '$(as_user env XDG_CONFIG_DIRS=/home/wisos/.config/kdedefaults:/usr/share/wisos/xdg:/etc/xdg kreadconfig6 --file kdeglobals --group Icons --key Theme)' = WisOs-Waterline"
as_user systemctl --user stop terminal-test.service; sleep 1
# Our own Settings: every page opens, and what it leads to exists.
as_user systemd-run --user --collect --unit=settings-test --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP wisos-settings sound; sleep 8
settings() { as_user quickshell ipc -p /usr/share/wisos/shell/settings.qml call settings "$@"; }
say settings-opens test "$(settings state)" = "sound 20 good"; echo "WISOS-ASK picture settings"; sleep 4
broken=""
for page in $(python3 -c 'import json; print(*(one["id"] for one in json.load(open("/usr/share/wisos/shell/settings.json"))))'); do
  as_user wisos-settings "$page"; sleep 1; [ "$(settings state)" = "$page 20 good" ] || broken="$broken $page:$(settings state)"
  case $page in appearance | desktop | network | storage | about) sleep 2; echo "WISOS-ASK picture settings-$page"; sleep 4 ;; esac
done
echo "WISOS-INFO settings pages that fail: ${broken:-none}"; say settings-pages test -z "$broken"
settings find "screen large"; sleep 1; echo "WISOS-INFO settings found: $(settings state)"; say settings-search test "$(settings state | cut -d' ' -f1)" = access
as_user kcmshell6 --list >/run/kcms 2>/dev/null
lost="$(python3 - <<'END'
import json, pathlib
known = {line.split()[0] for line in open("/run/kcms") if line.strip()}
for page in json.load(open("/usr/share/wisos/shell/settings.json")):
    for row in page["rows"]:
        file = row.get("app", "") + ".desktop"
        if row.get("kcm", next(iter(known), "")) not in known or "app" in row and not any((pathlib.Path(p) / file).exists() for p in ("/usr/share/applications", "/usr/local/share/applications")):
            print(row.get("kcm") or row["app"], end=" ")
END
)"
echo "WISOS-INFO settings leads to what is not there: ${lost:-nothing}"; say settings-leads test -z "$lost"
settings page appearance; sleep 2; echo "WISOS-ASK picture settings-appearance"; sleep 4; settings page access; sleep 2; echo "WISOS-ASK picture settings-access"; sleep 4
say settings-choices test "$(settings choices)" -ge 6; settings choose dark dark; sleep 4; say settings-dark grep -q WisOsWaterlineDark /home/wisos/.config/kdeglobals; echo "WISOS-ASK picture settings-dark"; sleep 4; settings choose dark light; sleep 3
say frames-ours grep -q '^ColorScheme=WisOsWaterlineLight' /home/wisos/.config/kdeglobals
settings page general; sleep 3; echo "WISOS-ASK picture settings-general"; sleep 4; settings page devices; sleep 2; echo "WISOS-ASK picture settings-devices"; sleep 4
echo "WISOS-INFO clock: $(timedatectl show | tr '\n' ' ')"; say clock-from-internet sh -c "timedatectl show | grep -qx CanNTP=yes"
settings page people; sleep 3; echo "WISOS-ASK picture settings-people"; sleep 4
cat >/run/people.qml <<'QML'
import QtQuick
import Quickshell
import org.wisos.engine
ShellRoot {
    People {
        id: people
        property int step: 0
        function who(name) { return all.find(one => one.full === name) ?? ({ id: "0" }); }
        Component.onCompleted: refresh()
        onChanged: if (step === 0 && all.length) { step = 1; add("Zoë Test", "water line 1", false); }
        onDone: good => { console.log("PEOPLE", step, good); step++; later.start(); }
    }
    Timer {
        id: later
        interval: 1500
        onTriggered: {
            const me = people.all.find(one => one.me), zoe = people.who("Zoë Test");
            console.log("PEOPLE list", JSON.stringify(people.all));
            if (people.step === 2) people.remove(me.id, false);
            else if (people.step === 3) people.setPassword(zoe.id, "other lake 2");
            else Qt.quit();
        }
    }
}
QML
people="$(as_user systemd-run --user --quiet --wait --pipe --collect --setenv=WAYLAND_DISPLAY=wayland-0 timeout 60 quickshell -p /run/people.qml 2>&1 | grep PEOPLE)"; echo "WISOS-INFO people: $people"
say person-added sh -c "getent passwd zoe | grep -q 'Zoë Test' && getent shadow zoe | grep -q ':.y.'"
say person-password sh -c "echo 'other lake 2' | runuser -u wisos -- su zoe -c true && ! echo 'water line 1' | runuser -u wisos -- su zoe -c true"
say person-not-yourself sh -c "echo '$people' | grep -q 'PEOPLE 2 false' && id wisos"
userdel -r zoe 2>/dev/null
as_user systemd-run --user --quiet --wait --pipe --collect timeout 300 /usr/lib/wisos/shell-language country de_DE.UTF-8; echo "WISOS-INFO country: $(locale -a | tr '\n' ' ') $(tr '\n' ' ' </home/wisos/.config/plasma-localerc)"
say country-set sh -c "locale -a | grep -qx de_DE.utf8 && grep -qx LC_TIME=de_DE.UTF-8 /home/wisos/.config/plasma-localerc && [ \"\$(LC_ALL=de_DE.UTF-8 date -d 2027-03-01 +%B)\" = März ]"
rm -f /home/wisos/.config/plasma-localerc
# The phone's door in the firewall: open, closed again, and the firewall on all the time.
wall() { as_user systemd-run --user --quiet --wait --pipe --collect /usr/lib/wisos/shell-wall "$@"; }
settings page privacy; sleep 3; echo "WISOS-ASK picture settings-privacy"; sleep 4; echo "WISOS-INFO firewall: $(wall state)"
wall set phone; say firewall-opens sh -c "ufw status | grep -q '1714:1764/udp.*ALLOW'"; wall set phone-; say firewall-closes sh -c "ufw status | grep -q 'Status: active' && ! ufw status | grep -q 1714"
# A pretend printer that throws everything away, and one in the network if the tool is there.
paper() { as_user systemd-run --user --quiet --wait --pipe --collect --setenv=USER=wisos /usr/lib/wisos/shell-print "$@"; }
lpadmin -p Pretend -E -v file:/dev/null -m raw; cupsdisable Pretend; paper use Pretend; paper test Pretend
settings page printers; sleep 6; echo "WISOS-ASK picture settings-printers"; sleep 4; echo "WISOS-INFO printers: $(paper state)"
say printer-waits test "$(paper state)" = '{"printers":[{"name":"Pretend","state":"stopped","usual":true}],"jobs":["Pretend-1"]}'
paper go Pretend; sleep 4; say printer-goes-on test "$(paper state)" = '{"printers":[{"name":"Pretend","state":"ready","usual":true}],"jobs":[]}'
paper remove Pretend; say printer-removed sh -c "! lpstat -p Pretend"
if command -v ippeveprinter; then ippeveprinter -d /run WisOsPaper >/dev/null 2>&1 & sleep 5; echo "WISOS-INFO nearby: $(paper nearby)"; kill $!; else echo "WISOS-INFO nearby: no tool for it here"; fi
settings choose sticks on; sleep 4; say sticks-open sh -c "runuser -u wisos -- env XDG_RUNTIME_DIR=/run/user/1000 busctl --user call org.kde.kded6 /kded org.kde.kded6 loadedModules | grep -q device_automounter"; settings choose sticks off
echo "WISOS-INFO lately: $(cut -c1-120 /home/wisos/.local/state/wisos-lately.json)"; settings choose remember off; sleep 4; say lately-forgets grep -qx '{}' /home/wisos/.local/state/wisos-lately.json; settings choose remember on
echo "WISOS-INFO drives: $(as_user /usr/lib/wisos/shell-drives)"; say drives-known sh -c "runuser -u wisos -- /usr/lib/wisos/shell-drives | grep -q '^\['"; say rights-known sh -c "runuser -u wisos -- env HOME=/home/wisos /usr/lib/wisos/shell-rights get | grep -q '^\['"
links() { as_user systemd-run --user --quiet --wait --pipe --collect /usr/lib/wisos/shell-links "$@"; }
# This virtual PC has no cable at all, so one with two ends is made; only one end counts.
ip link add cable0 type veth peer name cable1; ip link set cable1 up; nmcli device set cable0 managed yes
nmcli connection add type ethernet ifname cable0 con-name Cable ipv4.method manual ipv4.addresses 10.0.2.15/24 ipv6.method disabled; nmcli --wait 10 connection up Cable
echo "WISOS-INFO devices: $(nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device | tr '\n' ' ')"
id="$(nmcli -g connection.uuid connection show Cable)"; echo "WISOS-INFO links: $(links get)"
links fixed "$id" 10.0.2.77/24 10.0.2.2 10.0.2.3; say link-own-address sh -c "ip -4 address show cable0 | grep -q 10.0.2.77/24"; settings page network; sleep 4; echo "WISOS-ASK picture settings-network-links"; sleep 4
# Nobody gives out addresses at the other end, so only the question for one can be seen.
links given "$id" & sleep 6; say link-given-address sh -c "test $(nmcli -g ipv4.method connection show Cable) = auto && ! ip -4 address | grep -q 10.0.2.77"
# Away again: its message would lie over the Island.
nmcli connection delete Cable; ip link del cable0; sleep 2
settings choose dark auto; sleep 6; hour=$((10#$(date +%H%M))); echo "WISOS-INFO by the time of day: $hour, $(grep -m1 ColorScheme= /home/wisos/.config/kdeglobals)"
if [ "$hour" -ge 616 ] && [ "$hour" -lt 1815 ]; then want=WisOsWaterlineLight; else want=WisOsWaterlineDark; fi; say follows-the-day grep -q "ColorScheme=$want" /home/wisos/.config/kdeglobals; settings choose dark light; sleep 3
settings choose folders thick; sleep 4; say folders-thick sh -c "grep -qx 'Theme=WisOs-Waterline-Thick' /home/wisos/.config/kdeglobals"; as_user systemd-run --user --collect --unit=thick wisos-files /home/wisos; sleep 7; echo "WISOS-ASK picture folders-thick"; sleep 4; as_user systemctl --user stop thick.service
settings choose folders slim; sleep 3
settings choose accent violet; settings choose clear clear; sleep 4; settings page appearance; sleep 2; echo "WISOS-ASK picture settings-violet"; sleep 4
say accent-kept sh -c "grep -A3 '^.WisOs.$' /home/wisos/.config/kdeglobals | grep -qx Accent=violet"; settings choose accent design; settings choose clear solid
settings page updates; sleep 9; echo "WISOS-ASK picture settings-updates"; sleep 4
echo "WISOS-INFO updates: $(as_user /usr/lib/wisos/shell-updates state | cut -c1-300)"
/usr/lib/wisos/shell-updates change auto-; say updates-by-hand sh -c "runuser -u wisos -- /usr/lib/wisos/shell-updates state | grep -q '\"auto\":false'"
/usr/lib/wisos/shell-updates change auto; say updates-by-themselves sh -c "runuser -u wisos -- /usr/lib/wisos/shell-updates state | grep -q '\"auto\":true'"
settings page storage; sleep 3; echo "WISOS-ASK picture settings-storage"; sleep 4
settings page messages; sleep 2; echo "WISOS-ASK picture settings-messages"; sleep 4
# The desktop has noted who sent something, and does what Settings says from now on.
letter() { as_user notify-send --app-name=Letters "$1"; sleep 2; }
settings messages Letters none; notices clear; sleep 2; before="$(notices count)"; letter dropped; echo "WISOS-INFO rules: $(cat /home/wisos/.config/wisos-messages.json)"; say message-none test "$(notices count)" = "$before"
settings messages Letters quiet; sleep 2; letter listed; say message-only-listed test "$(notices count) $(notices showing)" = "$((before + 1)) 0"
settings messages Letters shown; sleep 2; letter shown; say message-shown-again test "$(notices showing)" -ge 1; notices clear
settings page keyboard; sleep 2; echo "WISOS-ASK picture settings-keyboard"; sleep 8
keys_of() { as_user busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel shortcut as 4 kwin "Show Desktop" "" ""; }
settings press kwin "Show Desktop"; sleep 2; echo "WISOS-ASK keys meta_l+f9"; sleep 3; echo "WISOS-INFO combination: $(keys_of)"; say combination-new sh -c "echo '$(keys_of)' | grep -qx 'ai 1 285212728'"; echo "WISOS-ASK picture settings-keys"; sleep 4
as_user /usr/lib/wisos/shell-keys set us de; sleep 3; echo "WISOS-ASK picture two-layouts"; sleep 4; layouts="$(as_user busctl --user call org.kde.keyboard /Layouts org.kde.KeyboardLayouts getLayoutsList)"; echo "WISOS-INFO layouts: $layouts"
say layouts-two sh -c "echo '$layouts' | grep -q '\"us\".*\"de\"'"; as_user /usr/lib/wisos/shell-keys set us
settings page displays; sleep 3; echo "WISOS-ASK picture settings-displays"; sleep 4
scale() { as_user kscreen-doctor -j | python3 -c 'import json, sys; print(next(one["scale"] for one in json.load(sys.stdin)["outputs"] if one["enabled"]))'; }
name="$(as_user /usr/lib/wisos/shell-quick state | python3 -c 'import json, sys; print(json.load(sys.stdin)["outputs"][0]["name"])')"
settings screen "$name" scale 125; sleep 5; larger="$(scale)"; echo "WISOS-ASK picture settings-larger"; sleep 18; echo "WISOS-INFO screen $name: $larger, then $(scale)"
say screen-larger test "$larger" = 1.25; say screen-goes-back test "$(scale | cut -d. -f1-)" = 1
settings page programs; sleep 3; echo "WISOS-ASK picture settings-programs"; sleep 4
starts() { as_user /usr/lib/wisos/shell-programs "$@"; }
starts add org.kde.kcalc.desktop; say starts-by-itself test -s /home/wisos/.config/autostart/org.kde.kcalc.desktop; starts remove org.kde.kcalc.desktop
editor="$(starts get | python3 -c 'import json, sys; print(next(one["options"] for one in json.load(sys.stdin)["opens"] if one["kind"] == "texts")[0]["id"])')"
starts open texts "$editor"; say opens-what test "$(as_user xdg-mime query default text/plain)" = "$editor"
settings choose round on; sleep 3; say settings-kwin sh -c "busctl --user --machine=wisos@ call org.kde.KWin /KWin org.kde.KWin supportInformation | grep -q 'rollOverDesktops: true'"; echo "WISOS-INFO choices: $(as_user /usr/lib/wisos/shell-choices get | python3 -c 'import json, sys; print(*(one["id"] + "=" + one["now"] for one in json.load(sys.stdin)))')"
pid="$(pgrep -f 'shell/settings.qml' -u wisos | head -1)"; echo "WISOS-INFO settings: $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$pid/smaps_rollup) MB"
as_user journalctl --user --no-pager -o cat _SYSTEMD_USER_UNIT=settings-test.service | grep -iE "warn|error" | sort | uniq -c | head -12
as_user systemctl --user stop settings-test.service; sleep 1
# Horizon: the other design, with the same functions behind it.
style horizon; sleep 12
horizon() { as_user quickshell ipc -p /usr/share/wisos/shell/horizon.qml call "$@"; }
say horizon-starts horizon line state
echo "WISOS-ASK picture horizon"; sleep 4
horizon charging pretend 63; sleep 2; say charging-shows sh -c "echo '$(horizon charging state)' | grep -qx 'true 63 true'"; echo "WISOS-ASK picture horizon-charging"; sleep 6
say charging-calms sh -c "echo '$(horizon charging state)' | grep -qx 'true 63 false'"; echo "WISOS-INFO while charging: $(horizon activities titles)"
horizon charging pretend -1; sleep 1; say charging-ends sh -c "echo '$(horizon charging state)' | grep -q '^false'"
horizon windows away; sleep 3; echo "WISOS-ASK picture horizon-desk"; sleep 4; horizon windows back; sleep 2
horizon line rise programs; sleep 3; say horizon-programs test "$(horizon line state)" = programs
echo "WISOS-ASK picture horizon-programs"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
say horizon-escape test -z "$(horizon line state)"
horizon line menu 0; sleep 3; say horizon-menu test "$(horizon line state)" = task; echo "WISOS-ASK picture horizon-menu"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
horizon line rise controls; sleep 2; echo "WISOS-ASK picture horizon-controls"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
as_user wisos-activity photos "Copying photos" 40 "12 of 30"; sleep 2
say horizon-activity sh -c "echo '$(horizon activities titles)' | grep -q Copying"
echo "WISOS-ASK picture horizon-two"; sleep 4
wrong=""
for shape in wave pebble notch pearls dial sunrise leaf facet ribbon thread; do horizon desk shape $shape; sleep 2; echo "WISOS-INFO horizon-shape $(horizon desk island)"; echo "WISOS-ASK picture horizon-shape-$shape"; sleep 3; horizon desk island | grep -q "^$shape [1-9]" || wrong="$wrong $shape"; done
say horizon-shapes test -z "$wrong"; horizon desk shape pebble; sleep 1
as_user systemd-run --user --collect --unit=terminal-test --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP konsole; sleep 7
echo "WISOS-ASK keys l s ret"; sleep 2; echo "WISOS-ASK keys f a l s e ret"; sleep 3; echo "WISOS-ASK picture horizon-terminal"; sleep 4
say horizon-terminal sh -c "pgrep -u wisos -f 'rcfile /usr/share/wisos/terminal/bashrc' && test '$(as_user env XDG_CONFIG_DIRS=/home/wisos/.config/kdedefaults:/usr/share/wisos/xdg:/etc/xdg kreadconfig6 --file kdeglobals --group Icons --key Theme)' = WisOs-Horizon"
as_user systemctl --user stop terminal-test.service; sleep 1
echo "WISOS-ASK click 500 36"; sleep 3
say horizon-island test "$(horizon line state)" = happens
echo "WISOS-ASK picture horizon-island"; sleep 4; echo "WISOS-ASK keys equal 1 2 minus 5"; sleep 7; echo "WISOS-ASK picture horizon-search"; sleep 4; say horizon-search sh -c "echo '$(horizon line titles | head -n 1)' | grep -qw 7"; echo "WISOS-ASK keys esc"; sleep 2; say horizon-island-closes test -z "$(horizon line state)"; horizon line rise still; sleep 9; say horizon-still test "$(horizon line state)" = still
echo "WISOS-ASK picture horizon-still"; sleep 4; echo "WISOS-INFO still: $(horizon line state), windows to be seen: $(horizon windows shown)"; say horizon-stays-still test "$(horizon line state):$(horizon windows shown)" = still:0; as_user journalctl --user --no-pager -o cat -n 400 | grep -E "horizon|Shore|Stillness|Isle|Scenery" | grep -iE "warn|error" | sort -u | head; echo "WISOS-ASK keys a"; sleep 3
say horizon-wakes test -z "$(horizon line state)"
echo "WISOS-ASK picture horizon-awake"; sleep 4
pid=$(pgrep -o -u wisos -x quickshell)
before=$(awk '{print $14 + $15}' /proc/$pid/stat); sleep 15; after=$(awk '{print $14 + $15}' /proc/$pid/stat)
echo "WISOS-INFO horizon: $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$pid/smaps_rollup) MB, $(( (after - before) * 100 / 15 / $(getconf CLK_TCK) )) % of one core at rest"
# For the style chooser: no windows, no song.
pkill -f /run/player.py; pkill -u wisos -x kcalc; as_user wisos-activity photos --end; echo "WISOS-ASK click 560 560"; sleep 5; echo "WISOS-ASK picture horizon-installer"; sleep 4
# Another style and back.
rm -f /home/wisos/.face /home/wisos/.face.icon; style side; sleep 10
echo "WISOS-ASK keys meta_l"; sleep 4; echo "WISOS-ASK picture side-programs"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
say other-style sh -c "pgrep -u wisos -x plasmashell && ! pgrep -u wisos -f 'quickshell -p [^ ]*/(waterline|horizon)[.]qml'"
first=/home/wisos/.config/kactivitymanagerd-statsrc; echo "WISOS-INFO first in the menu: $(grep -m2 ordering $first | tr '\n' ' ')"
say menu-ours sh -c "grep -q wisos-files $first && ! grep -qE 'dolphin|systemsettings' $first"
echo "WISOS-ASK picture side"; sleep 4
style waterline; sleep 10
say back-again sh -c "pgrep -u wisos -x quickshell && ! pgrep -u wisos -x plasmashell"
echo "WISOS-ASK picture back"; sleep 4
# A chosen picture stays, and one that is gone gives the usual one back.
as_user sh -c 'echo /usr/share/wallpapers/WisOsDawn/contents/images/2560x1440.jpg >/home/wisos/.config/wisos-wallpaper'; sleep 4
echo "WISOS-ASK picture dawn"; sleep 4
as_user sh -c 'echo /gone.jpg >/home/wisos/.config/wisos-wallpaper'; sleep 4
echo "WISOS-ASK picture gone"; sleep 4
# If it cannot start at all, KDE's desktop comes: never an empty screen.
echo broken >/usr/share/wisos/shell/waterline.qml; pkill -KILL -u wisos -x quickshell; sleep 25
say kde-takes-over pgrep -u wisos -x plasmashell
echo "WISOS-ASK picture kde-instead"; sleep 4
echo "WISOS-INFO for comparison, KDE's own desktop, just started: $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$(pgrep -o -u wisos -x plasmashell)/smaps_rollup) MB"
journalctl -b --no-pager -o cat _SYSTEMD_USER_UNIT=plasma-plasmashell.service | grep -vE 'kf.i18n|kf.runner' | tail -n 60
echo "WISOS-SHELL done"
"""
CHECKS = 206


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("iso", type=Path)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    args = parser.parse_args()
    script = WATERLINE.replace("COMMON", COMMON).replace("PLAYER", PLAYER)
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    log = out / "shell.log"
    log.write_text("")
    encoded = base64.b64encode(script.encode()).decode()
    unit = ("[Unit]\nDescription=WisOs shell trial\nAfter=display-manager.service\n[Service]\n"
            f"ExecStart=/bin/bash -c 'echo {encoded} | base64 -d >/run/shell-check; bash /run/shell-check'\n")
    # The self-test would open its own windows in the pictures.
    quiet = "type=11,value=io.systemd.credential:systemd.unit-dropin.wisos-selftest.service=[Unit]\nConditionPathExists=/never\n"
    with tempfile.TemporaryDirectory(prefix="wisos-shell-", dir=out) as tmp:
        work = Path(tmp)
        disk, new = work / "host.img", work / "new.iso"
        boot_test.make_host_disk(disk)
        for part in PARTS:
            shutil.copytree(part, args.folder, dirs_exist_ok=True)
        # Which program opens what: kept with the part for Windows programs.
        (args.folder / "etc/xdg").mkdir(parents=True, exist_ok=True)
        shutil.copy(PARTS[0].parents[1] / "windows/files/etc/xdg/mimeapps.list", args.folder / "etc/xdg")
        shutil.copy(PARTS[0].parents[1] / "shell/tests/three-pages.pdf", args.folder / "usr/share/wisos")
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISOSNEW", "-o", new, args.folder], check=True)
        cmd = boot_test.command(args.iso.resolve(), "uefi", work, disk, log, 4096, [
            "-drive", f"file={new},format=raw,if=virtio,readonly=on", "-audiodev", "none,id=sound", "-device", "intel-hda", "-device", "hda-output,audiodev=sound", "-smbios", quiet, *install_test.start_unit(unit)])
        install_test.watch(cmd, log, r"^WISOS-SHELL done", 2700, work, out / "end.png", firmware="uefi")
    text = log.read_text(errors="replace")
    print(text)
    checks = dict(re.findall(r"^WISOS-SHELL (\S+) (pass|fail)\s*$", text, re.M))
    problems = [name for name, result in checks.items() if result == "fail"]
    if len(checks) != CHECKS:
        problems.append(f"{len(checks)} of {CHECKS} checks reported")
    print("FAIL: " + "; ".join(problems) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
