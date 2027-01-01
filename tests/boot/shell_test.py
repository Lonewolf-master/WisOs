#!/usr/bin/env python3
"""Trial of our own shell on a finished ISO's desktop.

  shell_test.py ISO FOLDER [--waterline]      FOLDER holds Quickshell's files, unpacked

Without --waterline: the first trial with a Dock. With it: the design of Classic WisOs.

Takes pictures, clicks an icon, and measures memory and processor time.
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

TRIAL = Path(__file__).parents[2] / "components/shell/trial"
SCRIPT = r"""exec >/dev/ttyS0 2>&1
COMMONsay libraries sh -c "! ldd /usr/bin/quickshell | grep 'not found'"
as_user kbuildsycoca6 >/dev/null 2>&1
as_user systemd-run --user --unit=beside --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP wisos-shell
sleep 6
say running as_user systemctl --user is-active beside.service
echo "WISOS-ASK picture dock-alone"; sleep 5
as_user systemd-run --user --collect kate; as_user systemd-run --user --collect konsole
sleep 10
echo "WISOS-ASK picture dock-windows"; sleep 5
# Thousandths of the screen: the first icon, the file manager.
echo "WISOS-ASK click 409 890"; sleep 8
say click pgrep -u wisos -x dolphin
echo "WISOS-ASK picture dock-pointed"; sleep 6
PLAYERecho "WISOS-ASK picture island-playing"; sleep 4
echo "WISOS-ASK click 500 20"; sleep 4
echo "WISOS-ASK picture island-open"; sleep 4
echo "WISOS-ASK click 500 132"; sleep 4
say island-pauses grep -qx Paused /tmp/player-state
echo "WISOS-ASK picture island-paused"; sleep 4
echo "WISOS-ASK click 27 20"; sleep 4
echo "WISOS-ASK picture apps-all"; sleep 4
echo "WISOS-ASK keys k c a l c"; sleep 4
echo "WISOS-ASK picture apps-search"; sleep 4
echo "WISOS-ASK keys ret"; sleep 6
say apps-opens pgrep -u wisos -x kcalc
echo "WISOS-ASK picture apps-opened"; sleep 4
powerprofilesctl set balanced
echo "WISOS-ASK click 937 20"; sleep 4
echo "WISOS-ASK picture control"; sleep 4
echo "WISOS-ASK click 797 199"; sleep 3
say saves-power test "$(powerprofilesctl get)" = power-saver
echo "WISOS-ASK click 859 383"; sleep 3
say sound-half as_user sh -c 'pactl get-sink-volume @DEFAULT_SINK@ | grep -qE " (49|50|51)%"'
echo "WISOS-INFO light: $(as_user /usr/lib/wisos/shell-light state)"
echo "WISOS-ASK click 797 289"; sleep 3
night="$(as_user /usr/lib/wisos/shell-light state)"; echo "WISOS-INFO light after the click: $night"
# A virtual PC may not be able to change its colours; then the switch must be grey.
say night-light sh -c "echo '$night' | grep -qE ' (on|none) '"
echo "WISOS-ASK click 921 289"; sleep 2
echo "WISOS-ASK click 859 453"; sleep 3
echo "WISOS-INFO light after the slider: $(as_user /usr/lib/wisos/shell-light state)"
echo "WISOS-ASK picture control-changed"; sleep 4
# What do others see? The slider once showed 50 % while the system said 100 %.
as_user wpctl status | sed -n '/Audio/,/Video/p' | head -n 25; as_user wpctl get-volume @DEFAULT_AUDIO_SINK@; as_user pactl get-default-sink; as_user pactl list sinks | grep -E 'Name|Volume'
echo "WISOS-ASK keys esc"; sleep 2
say still-running as_user systemctl --user is-active beside.service
pid=$(as_user systemctl --user show -p MainPID --value beside.service)
before=$(awk '{print $14 + $15}' /proc/$pid/stat); sleep 20; after=$(awk '{print $14 + $15}' /proc/$pid/stat)
memory=$(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$pid/smaps_rollup)
echo "WISOS-INFO shell: $memory MB, $(( (after - before) * 100 / 20 / $(getconf CLK_TCK) )) % of one core at rest (no graphics card here)"
awk '/^(Pss_|Private)/ {printf "%s %d MB; ", $1, $2 / 1024} END {print ""}' /proc/$pid/smaps_rollup
mkdir -p /run/bare; echo 'import Quickshell; ShellRoot {}' >/run/bare/shell.qml
as_user systemd-run --user --unit=bare --setenv=WAYLAND_DISPLAY quickshell -p /run/bare; sleep 4
echo "WISOS-INFO bare shell: $(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$(as_user systemctl --user show -p MainPID --value bare.service)/smaps_rollup) MB"
pss() { awk '/^Pss:/ {print int($2 / 1024)}' /proc/$1/smaps_rollup; }
echo "WISOS-INFO KDE's own desktop: $(pss $(pgrep -u wisos -x plasmashell | head -n 1)) MB"
# The same shell with other ways of drawing. Each is measured alone.
as_user systemctl --user stop beside bare
way() { # name, settings
    as_user systemd-run --user --unit="way-$1" --setenv=WAYLAND_DISPLAY --setenv=XDG_CURRENT_DESKTOP "${@:2}" quickshell -p /usr/share/wisos/shell
    sleep 8
    echo "WISOS-INFO way $1: $(pss $(as_user systemctl --user show -p MainPID --value way-$1)) MB"
    as_user systemctl --user stop way-$1; sleep 1
}
way usual
way one-thread --setenv=QSG_RENDER_LOOP=basic
way no-graphics-card --setenv=QT_QUICK_BACKEND=software
# Without KDE's desktop: our own wallpaper, and the messages come to us.
as_user systemctl --user stop plasma-plasmashell; pkill -u wisos -x plasmashell; sleep 2
as_user systemctl --user daemon-reload; as_user systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
as_user systemctl --user stop wisos-shell; as_user systemctl --user reset-failed wisos-shell
as_user systemctl --user start wisos-shell.service; sleep 7
call() { as_user quickshell ipc -p /usr/share/wisos/shell call notices "$@"; }
as_user notify-send --app-name=Letters "A new letter" "From the test. <b>Not bold</b>, only text."; sleep 2
echo "WISOS-ASK picture notice-popup"; sleep 4
say notice-kept test "$(call count)" = 1
call quiet true; as_user notify-send --app-name=Letters "A quiet letter" "Does not pop up."; sleep 8
echo "WISOS-ASK picture notice-quiet"; sleep 4
call toggle; sleep 2
echo "WISOS-ASK picture notice-center"; sleep 4
say notices-two test "$(call count)" = 2
call clear; sleep 1
say notices-cleared test "$(call count)" = 0
call toggle; sleep 1
# Search: a sum, then a settings page opened with the keyboard alone.
search() { as_user quickshell ipc -p /usr/share/wisos/shell call search "$@"; }
search toggle; sleep 3
echo "WISOS-ASK keys equal 1 2 minus 5"; sleep 6
echo "WISOS-ASK picture search-sum"; sleep 4
search titles; say search-sum sh -c "echo '$(search titles | head -n 1)' | grep -qw 7"
echo "WISOS-ASK keys esc"; sleep 3
search toggle; sleep 3
echo "WISOS-ASK keys b l u e t o o t h"; sleep 6
echo "WISOS-ASK picture search-settings"; sleep 4
search titles | head -n 8
echo "WISOS-ASK keys ret"; sleep 8
say search-opens pgrep -u wisos "systemsettings|kcmshell6"
echo "WISOS-ASK picture search-opened"; sleep 4
pkill -u wisos "systemsettings|kcmshell6"; sleep 6
echo "WISOS-INFO alone: $(pss $(as_user systemctl --user show -p MainPID --value wisos-shell)) MB"
journalctl -b --no-pager -o cat _SYSTEMD_USER_UNIT=wisos-shell.service | grep -E 'WARN|ERROR' | tail -n 15
# All windows at once, from the Menu Bar.
echo "WISOS-ASK click 129 20"; sleep 4
effects="$(as_user busctl --user get-property org.kde.KWin /Effects org.kde.kwin.Effects activeEffects)"; echo "WISOS-INFO effects: $effects"
echo "WISOS-ASK picture workspaces"; sleep 4
say workspaces sh -c "echo '$effects' | grep -q overview"
echo "WISOS-ASK keys esc"; sleep 2
# The Island shows what any program says it does.
as_user wisos-activity photos "Copying photos" 40 "12 of 30"; sleep 2
echo "WISOS-ASK picture activity-pill"; sleep 4
as_user wisos-activity film "<b>Saving</b> a film"; sleep 1
echo "WISOS-ASK click 500 20"; sleep 2
echo "WISOS-ASK picture activity-open"; sleep 4
activities() { as_user quickshell ipc -p /usr/share/wisos/shell call activities titles; }
activities; say activities-two test "$(activities | grep -c .)" = 2
as_user wisos-activity photos --end; as_user wisos-activity film --end; sleep 1
say activities-end test -z "$(activities)"
# The desktop: a file opens with two clicks, and the free place has KDE's menu.
as_user sh -c 'echo hello >/home/wisos/Desktop/"A note.txt"'; sleep 3
echo "WISOS-ASK picture desktop-icons"; sleep 4
echo "WISOS-ASK click 50 118 twice"; sleep 10
echo "WISOS-ASK picture desktop-opened"; sleep 4
say desktop-opens sh -c "pgrep -u wisos -x kate || pgrep -u wisos -x kwrite || pgrep -u wisos -x kdialog"
echo "WISOS-ASK click 70 550 right"; sleep 3
echo "WISOS-ASK picture desktop-menu"; sleep 4
echo "WISOS-ASK keys esc"; sleep 2
# After a crash it comes back by itself, and no window is lost.
before=$(pgrep -u wisos -x kcalc); pkill -KILL -u wisos -x quickshell; sleep 3
say comes-back as_user quickshell ipc -p /usr/share/wisos/shell call notices count
say window-kept test "$before" = "$(pgrep -u wisos -x kcalc)"
sleep 3; echo "WISOS-ASK picture after-crash"; sleep 4
# If it cannot start at all, KDE's desktop takes over.
mv /usr/share/wisos/shell/shell.qml /tmp/; pkill -KILL -u wisos -x quickshell; sleep 20
say kde-takes-over pgrep -u wisos -x plasmashell
as_user systemctl --user status wisos-shell plasma-plasmashell --no-pager -n 12; as_user systemctl --user show wisos-shell -p Result -p NRestarts -p OnFailure -p ActiveState
echo "WISOS-ASK picture kde-again"; sleep 4
say memory test "$memory" -lt 120
journalctl -b --no-pager -o cat _SYSTEMD_USER_UNIT=wisos-shell.service | tail -n 40
echo "WISOS-SHELL done"
"""
CHECKS = 22
COMMON = r"""say() { if "${@:2}"; then echo "WISOS-SHELL $1 pass"; else echo "WISOS-SHELL $1 fail"; fi; }
as_user() { runuser -u wisos -- env XDG_RUNTIME_DIR=/run/user/$(id -u wisos) WAYLAND_DISPLAY=wayland-0 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u wisos)/bus XDG_CURRENT_DESKTOP=KDE "$@"; }
mkdir -p /run/new && mount -o ro /dev/disk/by-label/WISOSNEW /run/new && cp -r --no-preserve=ownership --preserve=mode /run/new/. / && ldconfig
for ((i = 0; i < 90; i++)); do pgrep -u wisos -x plasmashell && break; sleep 1; done
sleep 12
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
as_user systemctl --user stop plasma-plasmashell; pkill -u wisos -x plasmashell; sleep 2
mkdir -p /etc/systemd/user/wisos-shell.service.d
printf '[Service]\nExecStart=\nExecStart=/usr/bin/wisos-shell --alone --waterline\n' >/etc/systemd/user/wisos-shell.service.d/waterline.conf
as_user systemctl --user daemon-reload; as_user systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
as_user systemctl --user start wisos-shell.service; sleep 8
line() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call line "$@"; }
notices() { as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call notices "$@"; }
say running as_user systemctl --user is-active wisos-shell
echo "WISOS-ASK picture rest"; sleep 4
# The W, the time and the controls answer to the mouse; a click beside closes.
echo "WISOS-ASK click 24 970"; sleep 3
say opens-programs test "$(line state)" = programs
echo "WISOS-ASK picture programs"; sleep 4
echo "WISOS-ASK keys equal 1 2 minus 5"; sleep 7
echo "WISOS-ASK picture sum"; sleep 4
line titles | head -n 3; say sum sh -c "echo '$(line titles | head -n 1)' | grep -qw 7"
echo "WISOS-ASK keys esc"; sleep 2
say escape-closes test -z "$(line state)"
echo "WISOS-ASK click 24 970"; sleep 2
echo "WISOS-ASK keys k c a l c"; sleep 7
echo "WISOS-ASK picture search"; sleep 4
echo "WISOS-ASK keys ret"; sleep 8
say opens-calculator pgrep -u wisos -x kcalc
as_user systemd-run --user --collect kate; as_user systemd-run --user --collect dolphin; sleep 8
echo "WISOS-ASK picture windows"; sleep 4
echo "WISOS-ASK click 969 970"; sleep 3
say opens-controls test "$(line state)" = controls
echo "WISOS-ASK picture controls"; sleep 4
echo "WISOS-ASK click 400 60"; sleep 3
say click-beside-closes test -z "$(line state)"
PLAYERas_user wisos-activity photos "Copying photos" 40 "12 of 30"; sleep 2
as_user quickshell ipc -p /usr/share/wisos/shell/waterline.qml call activities titles | grep -q photos; say activity test $? = 0
echo "WISOS-ASK picture wave"; sleep 4
echo "WISOS-ASK click 500 965"; sleep 3
say opens-now test "$(line state)" = happens
echo "WISOS-ASK picture now"; sleep 4
echo "WISOS-ASK keys esc"; sleep 2; as_user wisos-activity photos --end
as_user notify-send --app-name=Letters "A new letter" "From the test. <b>Not bold</b>, only text."; sleep 2
echo "WISOS-ASK picture message"; sleep 8
say message-kept test "$(notices count)" = 1
echo "WISOS-ASK picture message-gone"; sleep 4
as_user plasma-apply-colorscheme BreezeDark; sleep 3
echo "WISOS-ASK click 969 970"; sleep 3
echo "WISOS-ASK picture night"; sleep 4; echo "WISOS-ASK keys esc"; sleep 2
pid=$(as_user systemctl --user show -p MainPID --value wisos-shell)
before=$(awk '{print $14 + $15}' /proc/$pid/stat); sleep 20; after=$(awk '{print $14 + $15}' /proc/$pid/stat)
memory=$(awk '/^Pss:/ {print int($2 / 1024)}' /proc/$pid/smaps_rollup)
echo "WISOS-INFO waterline: $memory MB, $(( (after - before) * 100 / 20 / $(getconf CLK_TCK) )) % of one core at rest"
say memory test "$memory" -lt 140
say still-running test "$(as_user systemctl --user show -p NRestarts --value wisos-shell)" = 0
journalctl -b --no-pager -o cat _SYSTEMD_USER_UNIT=wisos-shell.service | grep -vE 'kf.i18n|kf.runner' | tail -n 60
echo "WISOS-SHELL done"
"""
WATERLINE_CHECKS = 12


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("iso", type=Path)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--out", type=Path, default=Path("boot-results"))
    parser.add_argument("--waterline", action="store_true")
    args = parser.parse_args()
    script, expected = (WATERLINE, WATERLINE_CHECKS) if args.waterline else (SCRIPT, CHECKS)
    script = script.replace("COMMON", COMMON).replace("PLAYER", PLAYER)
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
        shutil.copytree(TRIAL, args.folder, dirs_exist_ok=True)
        subprocess.run(["xorriso", "-as", "mkisofs", "-quiet", "-R", "-V", "WISOSNEW", "-o", new, args.folder], check=True)
        cmd = boot_test.command(args.iso.resolve(), "uefi", work, disk, log, 4096, [
            "-drive", f"file={new},format=raw,if=virtio,readonly=on", "-audiodev", "none,id=sound", "-device", "intel-hda", "-device", "hda-output,audiodev=sound", "-smbios", quiet, *install_test.start_unit(unit)])
        install_test.watch(cmd, log, r"^WISOS-SHELL done", 510, work, out / "end.png", firmware="uefi")
    text = log.read_text(errors="replace")
    print(text)
    checks = dict(re.findall(r"^WISOS-SHELL (\S+) (pass|fail)\s*$", text, re.M))
    problems = [name for name, result in checks.items() if result == "fail"]
    if len(checks) != expected:
        problems.append(f"{len(checks)} of {expected} checks reported")
    print("FAIL: " + "; ".join(problems) if problems else "PASS")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
