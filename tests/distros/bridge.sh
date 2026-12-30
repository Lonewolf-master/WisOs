#!/bin/bash
# DistroBridge with four real Linux versions: the same editor from each, opened
# from its Start menu entry on a file of the user. Runs as a normal user.
set -uo pipefail
out="$HOME/results"
export DISPLAY=:9
mkdir -p "$out" "$HOME/Documents"
say() { printf '%s  %s\n' "$(date -u +%H:%M:%S)" "$*" | tee -a "$out/steps.txt"; }
failed=0
check() {
    local what="$1"; shift
    if "$@" >> "$out/log.txt" 2>&1; then say "yes  $what"; else say "NO   $what"; failed=1; fi
}
Xvfb :9 -screen 0 1400x900x24 -ac > /dev/null 2>&1 &
sleep 2
openbox > /dev/null 2>&1 &

one() {
    local name="$1" began
    began=$(date +%s)
    if ! { distrobridge create "$name" && distrobridge install "$name" mousepad; } >> "$out/$name.log" 2>&1; then
        tail -5 "$out/$name.log"
        return 1
    fi
    say "     $name: ready with an editor after $(($(date +%s) - began)) seconds"
}
declare -A jobs
for name in debian ubuntu fedora arch; do one "$name" & jobs[$name]=$!; done
for name in "${!jobs[@]}"; do check "$name: installs a program" wait "${jobs[$name]}"; done
distrobridge programs | tee "$out/programs.txt"

opens() {
    local entry="$HOME/.local/share/applications/distrobridge-$1-org.xfce.mousepad.desktop"
    desktop-file-validate "$entry" && cp "$entry" "$out/" && grep -q "^Name=Mousepad (" "$entry" || return 1
    echo "a letter for $1" > "$HOME/Documents/$1.txt"
    gio launch "$entry" "$HOME/Documents/$1.txt" > "$out/$1-open.log" 2>&1 &
    for _ in $(seq 30); do
        if wmctrl -lx | grep "$1.txt"; then return 0; fi
        sleep 1
    done
    cat "$out/$1-open.log"
    return 1
}
for name in debian ubuntu fedora arch; do check "$name: opens the user's file from the Start menu" opens "$name"; done
sleep 1
import -window root "$out/four-editors.png"
pictures() { [ "$(find "$HOME/.local/share/icons" -name 'distrobridge-*' -size +0 | wc -l)" = 4 ]; }
check "each has its picture" pictures
closed() {
    local seen
    # "pulse" must be there: it proves that the command ran and saw the folder.
    seen="$(distrobridge run debian -- ls "/run/user/$(id -u)" /run)"
    echo "$seen"
    grep -qx pulse <<< "$seen" && ! grep -qE '^(bus|systemd|podman)$' <<< "$seen"
}
check "a program cannot reach the switches of the session" closed
check "nothing is wrong" distrobridge doctor
again() { distrobridge stop arch && distrobridge run arch -- true; }
check "stops and starts again" again
separate() {
    distrobridge create debian --name private --no-home && distrobridge run private -- test -d "$HOME" \
        && ! distrobridge run private -- test -e "$HOME/Documents"
}
check "sharing the files can be turned off" separate
gone() {
    distrobridge remove private --yes && distrobridge remove ubuntu --yes && [ -e "$HOME/Documents/ubuntu.txt" ] \
        && [ -z "$(find "$HOME/.local/share/applications" -name '*ubuntu*')" ]
}
check "removing one keeps the user's files and tidies the menu" gone
unknown() { ! distrobridge install debian no-such-program-here; }
check "an unknown program gives a message, not a crash" unknown
distrobridge list | tee "$out/list.txt"
if [ "$failed" = 0 ]; then say PASSED; else say "NOT PASSED"; exit 1; fi
