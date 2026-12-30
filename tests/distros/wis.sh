#!/bin/bash
# "wis install NAME" with real servers: the user names a program and nothing
# else. Runs after bridge.sh, as the same normal user.
set -uo pipefail
out="$HOME/results"
export DISPLAY=:9 PATH="$HOME/.local/bin:$PATH"
say() { printf '%s  %s\n' "$(date -u +%H:%M:%S)" "$*" | tee -a "$out/steps.txt"; }
failed=0
check() {
    local what="$1"; shift
    if "$@" >> "$out/wis.txt" 2>&1; then say "yes  $what"; else say "NO   $what"; tail -5 "$out/wis.txt"; failed=1; fi
}
distrobridge remove arch --yes > /dev/null 2>&1
check "wis finds a program that only Arch has, adds Arch and installs it" wis install yazi -y
works() { local said; said="$(cd "$HOME/Documents" && yazi --version)" && echo "$said" && grep -qi yazi <<< "$said"; }
check "its command works on the WistOS command line" works
listed() { wis list | grep -P '^yazi\tArch$'; }
check "wis list says where it came from" listed
own() { [ "$(command -v bash)" != "$HOME/.local/bin/bash" ] && [ ! -e "$HOME/.local/bin/ls" ]; }
check "WistOS's own commands are not replaced" own
none() { local said; said="$(wis install no-such-program-here -y 2>&1)" && return 1; echo "$said"; grep -q 'was not found' <<< "$said"; }
check "an unknown name gives a clear message" none
updates() { wis update --only arch; }
check "wis update works for one Linux version" updates
removed() { wis remove yazi -y && [ ! -e "$HOME/.local/bin/yazi" ]; }
check "wis remove takes the program and its command away" removed
own_package() { ! command -v hello && wis install hello -y && hello && wis remove hello -y; }
check "wis installs one of WistOS's own packages" own_package
store() {
    wis install clocks -y && flatpak list --user --app | grep org.gnome.clocks && wis list | grep -i clocks || return 1
    dbus-run-session -- flatpak run --socket=x11 --nosocket=wayland org.gnome.clocks > "$out/clocks.log" 2>&1 &
    for _ in $(seq 40); do
        if wmctrl -l | grep -i clocks; then sleep 3; import -window root "$out/app-store.png"; return 0; fi
        sleep 1
    done
    tail -5 "$out/clocks.log"
    return 1
}
check "wis installs a program from the app store and it opens" store
if [ "$failed" = 0 ]; then say "WIS PASSED"; else say "WIS NOT PASSED"; exit 1; fi
