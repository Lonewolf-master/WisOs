#!/bin/bash
# The smallest proof that Proton runs ordinary Windows programs on Debian 13,
# without Steam and without Windows. Runs as a normal user.
# Usage: slice.sh online | offline   (the downloaded files are expected in /opt/files)
set -euo pipefail
mode="$1"
out="$HOME/results"
base="$HOME/.local/share/wistos/windows-apps"
export DISPLAY=:9 GAMEID=umu-default UMU_LOG=1
# The full path of one version: the short name would fetch the newest one.
export PROTONPATH="$base/proton/GE-Proton11-20-x86_64"
mkdir -p "$out" "$base/proton" "$base/programs"
say() { printf '%s  %s  %s\n' "$(date -u +%H:%M:%S)" "$mode" "$*" | tee -a "$out/steps.txt"; }
finish() {
    code=$?
    [ "$code" = 0 ] || say "FAILED (code $code)"
    import -window root "$out/$mode-end.png" || true
    jobs -p | xargs -r kill 2>/dev/null || true
}
trap finish EXIT

failed=""
# A closed-off program must not see this file. In the same run it lists the
# folder it may see, so a program that never ran cannot look like a pass.
reach() {
    local prefix
    mkdir -p "$HOME/Windows files"
    cp -f "$base"/proton/*/files/lib/wine/x86_64-windows/cmd.exe "$HOME/Downloads/cmd.exe" || { say "NO   cmd.exe not found"; failed=1; return; }
    # Separate words, so that cmd.exe itself reads the > and the &.
    /opt/windows-app try "$HOME/Downloads/cmd.exe" /c type "$1" '>C:\private.txt' '&' dir 'Z:\home\tester' '>C:\list.txt' > "$out/reach-closed.txt" 2>&1 || true
    prefix="$(find "$base/programs" -maxdepth 1 -name 'cmd-*')/drive_c"
    { ls -l "$prefix"; cat "$prefix/list.txt"; } >> "$out/reach-closed.txt" 2>&1
    if ! grep -q "Windows files" "$prefix/list.txt" 2>/dev/null; then say "NO   the reach test did not run"; failed=1
    elif grep -q "private words" "$prefix/private.txt"; then say "NO   a closed-off program can read $1"; failed=1
    else say "yes  a closed-off program sees its shared folder, but not $1"; fi
    rm -rf "${prefix%/drive_c}"
}
# Notes a result and goes on, so that one run answers every question.
check() {
    local what="$1"
    shift
    if "$@"; then say "yes  $what"; else say "NO   $what"; failed=1; fi
}
# Runs a Windows program in its own prefix: run PREFIX PROGRAM [arguments]
run() {
    local prefix="$base/programs/$1"
    if [ -n "${MENU:-}" ]; then
        gio launch "${@: -1}"
        sleep 2  # it comes back at once; the program goes on
        while pgrep -f 'windows-app click' > /dev/null; do sleep 1; done
        return
    fi
    shift
    if [ -n "${WISTOS:-}" ]; then /opt/windows-app open "$@"; return; fi
    mkdir -p "$prefix"
    WINEPREFIX="$prefix" umu-run "$@"
}
# Opens a program, waits for a window with this title, takes a picture, closes it.
opens() {
    local prefix="$1" title="$2" name="$3" start shown="" job
    shift 3
    start=$(date +%s)
    run "$prefix" "$@" > "$out/$mode-$name.log" 2>&1 & job=$!
    for _ in $(seq 240); do
        if wmctrl -lx | grep -i -- "$title" >> "$out/windows.txt"; then shown=1; break; fi
        kill -0 "$job" 2>/dev/null || break
        sleep 1
    done
    say "     $name: ${shown:+window after }$(($(date +%s) - start)) seconds"
    sleep 4  # time to draw
    import -window root "$out/$mode-$name.png"
    wmctrl -lx | tee -a "$out/$mode-windows-all.txt"
    if [ -n "$shown" ]; then wmctrl -c "$title" || true; fi
    timeout 40 tail --pid="$job" -f /dev/null || { say "     $name did not end by itself"; kill "$job" || true; }
    [ -n "$shown" ]
}

Xvfb :9 -screen 0 1280x800x24 > "$out/screen.log" 2>&1 &
sleep 2
openbox > /dev/null 2>&1 &
sleep 1

if [ "$mode" = online ]; then
    say "Unpacking Proton"
    tar -xzf /opt/files/proton.tar.gz -C "$base/proton"
    [ -x "$PROTONPATH/proton" ] || { ls "$base/proton"; exit 1; }
    mkdir -p "$HOME/npp" && unzip -q /opt/files/npp.zip -d "$HOME/npp"
    check "a program that needs no installing opens (Notepad++, 64-bit)" opens npp 'notepad++' notepad-plus-plus "$HOME/npp/notepad++.exe"
    say "     downloaded by umu: $(du -sh "$HOME/.local/share/umu" | cut -f1); Proton: $(du -sh "$PROTONPATH" | cut -f1); one prefix: $(du -sh "$base/programs/npp" | cut -f1)"
    check "an installer runs (7-Zip, 64-bit)" run sevenzip /opt/files/7z-x64.exe /S > "$out/install-7zip.log" 2>&1
    check "an installer runs (7-Zip, 32-bit)" run sevenzip32 /opt/files/7z-x86.exe /S > "$out/install-7zip32.log" 2>&1
fi

c64="$base/programs/sevenzip/drive_c/Program Files/7-Zip/7zFM.exe"
c32="$base/programs/sevenzip32/drive_c/Program Files (x86)/7-Zip/7zFM.exe"
check "the installed 64-bit program opens" opens sevenzip '7-zip' seven-zip "$c64"
check "the installed 32-bit program opens" opens sevenzip32 '7-zip' seven-zip-32 "$c32"
check "Notepad++ opens again" opens npp 'notepad++' notepad-again "$HOME/npp/notepad++.exe"

if [ "$mode" = online ]; then
    # Not a pass or a fail: it tells us how much closing off is needed.
    echo "private words" > "$HOME/private.txt"
    run npp cmd.exe /c type "Z:\\home\\tester\\private.txt" > "$out/reach.txt" 2>&1 || true
    if grep -q "private words" "$out/reach.txt"; then say "     a Windows program CAN read the user's files"; else say "     a Windows program could not read the user's files"; fi
fi
# The same through the command that WistOS uses.
app=/opt/windows-app
if [ "$mode" = online ]; then
    rm -rf "$PROTONPATH" "$HOME/.local/share/umu"  # as on a new PC
    check "WistOS gets Proton ready" env WISTOS_PROTON_FILE=/opt/files/proton.tar.gz "$app" prepare
    mkdir -p "$HOME/Downloads" && cp /opt/files/7z-x64.exe "$HOME/Downloads/7-Zip setup.exe"
    check "WistOS runs an installer" "$app" open "$HOME/Downloads/7-Zip setup.exe" /S > "$out/closed-install.log" 2>&1
    # One storage: Windows programs read and write the user's own files.
    mkdir -p "$HOME/Documents" && echo "a letter from WistOS" > "$HOME/Documents/letter.txt"
    cp -f "$base"/proton/*/files/lib/wine/x86_64-windows/cmd.exe "$HOME/Downloads/shared.exe"
    "$app" open "$HOME/Downloads/shared.exe" /c copy 'C:\users\steamuser\Documents\letter.txt' 'C:\users\steamuser\Documents\from-windows.txt' > "$out/one-storage.log" 2>&1 || true
    check "a Windows program reads and writes the user's Documents" cmp "$HOME/Documents/letter.txt" "$HOME/Documents/from-windows.txt"
    cp "$HOME/private.txt" "$HOME/Downloads/private.txt"
    for place in 'Z:\home\tester\private.txt' 'Z:\home\tester\Downloads\private.txt'; do
        reach "$place"
    done
fi
installed="$(find "$base/programs" -path '*7-zip-setup-*' -name 7zFM.exe | head -1)"
say "     installed at: $installed"
through_wistos() { WISTOS=1 opens none '7-zip' wistos-seven-zip "$installed"; }
check "WistOS opens the installed program" through_wistos
WISTOS=1 check "WistOS opens Notepad++" opens none 'notepad++' wistos-notepad "$HOME/npp/notepad++.exe"
in_menu() {
    # The test itself installed 7-Zip in other places too; this one came through WistOS.
    entry="$(find "$HOME/.local/share/applications" -name 'wistos-windows-7-zip-setup-*-7-zip-file-manager.desktop')"
    [ -f "$entry" ] && desktop-file-validate "$entry" && cp "$entry" "$out/" || return 1
    cp "$HOME/.local/share/icons/hicolor/128x128/apps/$(basename "$entry" .desktop).png" "$out/icon.png" && [ -s "$out/icon.png" ]
}
from_menu() { MENU=1 opens none '7-zip' from-start-menu "$entry"; }
check "7-Zip is in the Start menu with its picture" in_menu
check "7-Zip opens from its Start menu entry" from_menu
free -m > "$out/$mode-memory.txt"
[ -z "$failed" ] || { say "NOT PASSED"; exit 1; }
say "PASSED"
