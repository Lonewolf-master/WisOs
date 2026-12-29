#!/bin/bash
# The smallest proof that WinPodX works on Debian 13: one Windows, one helper,
# one Start menu entry, and Notepad in its own window. Runs as a normal user.
# Usage: slice.sh WINDOWS.iso   (WinPodX itself is expected in /opt/winpodx)
set -euo pipefail
iso="$1"
out="$HOME/results"
mkdir -p "$out" "$HOME/WinShare"
export PYTHONPATH=/opt/winpodx/src DISPLAY=:9
say() { printf '%s  %s\n' "$(date -u +%H:%M:%S)" "$*" | tee -a "$out/steps.txt"; }
picture() { import -window root "$out/$1.png" || true; }
finish() {
    code=$?
    [ "$code" = 0 ] || say "FAILED (code $code)"
    picture end
    cp -r "$XDG_RUNTIME_DIR/winpodx" "$out/connections" 2>/dev/null || true
    podman logs winpodx-windows > "$out/windows-container.txt" 2>&1 || true
    cp "$HOME"/.local/share/applications/*.desktop "$out/" 2>/dev/null || true
    jobs -p | xargs -r kill 2>/dev/null || true
    find "$HOME/.local" "$HOME/.config/winpodx" -name '*.log' -size -5M -exec cp {} "$out/" \; 2>/dev/null || true
}
trap finish EXIT

# Runs a PowerShell script inside Windows, through the helper. The last line is
# there because some Windows commands, such as query, report an error when they
# worked.
inside() {
    python3 - "$1" <<'PY'
import sys
from winpodx.core.agent import AgentClient
from winpodx.core.config import Config
r = AgentClient(Config.load()).exec(sys.argv[1] + '\ncmd /c exit 0', timeout=60)
print(r.stdout, r.stderr)
sys.exit(0 if r.ok else 1)
PY
}
# Waits until a window with this text in its name or class is shown.
window() {
    for _ in $(seq 60); do
        if wmctrl -lxG 2>/dev/null | grep -i -- "$1"; then return 0; fi
        sleep 2
    done
    wmctrl -lxG || true
    return 1
}

Xvfb :9 -screen 0 1600x900x24 > "$out/screen.log" 2>&1 &
sleep 2
openbox > /dev/null 2>&1 &

say "Setting up"
WINPODX_NO_PROVISION=1 winpodx setup --non-interactive --backend podman --storage-path "$HOME/windows" --win-iso "$iso"
rm -f "$iso"
# Windows may see one folder, not everything the user has.
winpodx config set pod.home_share "$HOME/WinShare"

say "Installing Windows"
( while sleep 120; do
      curl -s -m 5 http://127.0.0.1:8007/ > /dev/null && say "still installing: $(du -sh "$HOME/windows" | cut -f1) on disk"
  done ) & ticker=$!
winpodx provision --require-agent --no-reverse-open --wait-timeout 4800
kill "$ticker"
say "Windows is ready, using $(du -sh --exclude='*.iso' "$HOME/windows" | cut -f1) on disk"
free -m | tee "$out/memory-ready.txt"

# shellcheck disable=SC2016  # PowerShell's $PID, not the shell's
inside '(Get-CimInstance Win32_OperatingSystem).Caption; query session; "helper session: " + (Get-Process -Id $PID).SessionId; "patched: " + (Test-Path "C:\Program Files\RDP Wrapper")' | tee "$out/inside.txt"
winpodx app list | tee "$out/apps.txt"
entry="$(grep -l -i '^Name=Notepad' "$HOME"/.local/share/applications/*.desktop | head -1)"
desktop-file-validate "$entry" || true
say "Start menu entry: $(grep ^Exec= "$entry")"
name="$(sed -n 's/^Exec=.* app run \([^ ]*\).*/\1/p' "$entry" | head -1)"

say "Opening Notepad"
winpodx app run "$name" > "$out/notepad.txt" 2>&1 &
window notepad | tee "$out/window.txt"
say "Notepad has its own window"
sleep 8
picture notepad

# Can a second program share the first one's connection? Windows then needs no
# change to its own system files. Nothing here decides whether the test passes.
say "Opening a second program over the same connection"
inside 'Start-Process C:\Windows\System32\charmap.exe; Start-Sleep 4; Get-Process charmap,notepad | Select-Object Name,SessionId | Out-String; query session' | tee "$out/second.txt" || true
if window 'character map' | tee "$out/window2.txt"; then say "SECOND PROGRAM: yes, both have a window"; else say "SECOND PROGRAM: no window"; fi
picture two-programs

say "Can Windows reach this PC and the network around it?"
python3 -m http.server 8099 --bind 0.0.0.0 -d "$HOME/WinShare" > /dev/null 2>&1 &
for address in $(hostname -I) 10.0.2.2; do
    inside "(Test-NetConnection $address -Port 8099 -WarningAction SilentlyContinue).TcpTestSucceeded" | sed "s/^/$address: /" | tee -a "$out/network.txt" || true
done

say "Pausing and waking"
pkill -f xfreerdp3 || true
sleep 5
python3 -c 'from winpodx.core.config import Config; from winpodx.core.daemon import suspend_pod; assert suspend_pod(Config.load())'
podman inspect --format '{{.State.Status}}' winpodx-windows | tee "$out/paused.txt"
grep -q paused "$out/paused.txt"
free -m > "$out/memory-paused.txt"
began=$(date +%s)
winpodx app run "$name" > "$out/notepad-again.txt" 2>&1 &
window notepad
say "Woke and opened Notepad in $(( $(date +%s) - began )) seconds"
picture after-pause
pkill -f xfreerdp3 || true

say "Shutting down"
winpodx pod stop
say "PASSED"
