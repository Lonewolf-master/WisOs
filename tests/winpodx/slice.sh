#!/bin/bash
# The smallest proof that WinPodX works on Debian 13: one Windows, one helper,
# one Start menu entry, and Notepad in its own window. Runs as a normal user.
# Then the same with our small Windows.
# Usage: slice.sh WINDOWS.iso   (WinPodX and trim.ps1 are expected in /opt)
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
r = AgentClient(Config.load()).exec(sys.argv[1] + '\ncmd /c exit 0', timeout=280)
print(r.stdout, r.stderr)
sys.exit(0 if r.ok else 1)
PY
}
# Waits until a window with this text in its name or class is shown.
window() {
    for _ in $(seq 35); do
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
winpodx config set rdp.multimon off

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

failed=""
# Notes a result and goes on, so that one run answers every question.
check() {
    local what="$1"
    shift
    if "$@"; then say "yes  $what"; else say "NO   $what"; failed="$failed; $what"; fi
}
# shellcheck disable=SC2016  # PowerShell's $_
who='query session; Get-Process | Where-Object { $_.SessionId -gt 0 } | Sort-Object SessionId | Select-Object Name, SessionId, MainWindowTitle | Format-Table | Out-String -Width 150'
# Opens a program from its Start menu entry and waits for its window.
opens() {
    local app="$1" text="$2" shown=1 began
    began=$(date +%s)
    winpodx app run "$app" >> "$out/runs.txt" 2>&1 &
    if window "$text" >> "$out/windows.txt"; then shown=0; say "     $app: window after $(($(date +%s) - began)) seconds"; fi
    sleep 5
    picture "$3"
    { echo "== $3"; wmctrl -lxG; } >> "$out/windows.txt" 2>&1
    { echo "== $3"; inside "$who"; } >> "$out/sessions.txt" 2>&1 || true
    return "$shown"
}
close_all() {
    pkill -f xfreerdp3 || true
    inside 'Stop-Process -Name charmap,msinfo32,notepad,7zFM -Force -ErrorAction SilentlyContinue' > /dev/null 2>&1 || true
    sleep 6
}
second_program() {
    inside 'Start-Process C:\Windows\System32\msinfo32.exe' > /dev/null || return 1
    window 'system information' >> "$out/windows.txt"
}
helper_answers() {
    for _ in $(seq 60); do
        if inside 'exit 0' > /dev/null 2>&1; then return 0; fi
        sleep 5
    done
    return 1
}
# shellcheck disable=SC2016  # PowerShell's variables
size() { say "     $1: $(du -sh --exclude='*.iso' "$HOME/windows" | cut -f1) on disk; inside: $(inside '$o = Get-CimInstance Win32_OperatingSystem; $v = Get-Volume C; "{0:n1} GB used, {1:n1} GB memory in use" -f (($v.Size - $v.SizeRemaining) / 1GB), (($o.TotalVisibleMemorySize - $o.FreePhysicalMemory) / 1MB)' | tr -d '\r' | head -1)"; }

say "1. Normal Windows"
size before
# Only one person can be signed in to Windows. Setup signs in on the hidden
# screen, so our connection has to take that sign-in over. Three ways, best first.
# shellcheck disable=SC2016  # PowerShell's $_
signins() {
    { echo "== $1"; inside '"one session per user: " + (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server").fSingleSessionPerUser
      query session
      Get-WinEvent -LogName "Microsoft-Windows-TerminalServices-LocalSessionManager/Operational" -MaxEvents 25 | Format-Table TimeCreated, Id, Message -Wrap | Out-String -Width 170'; } >> "$out/signins.txt" 2>&1 || true
}
ordinary_opens() {
    if opens character-map 'character map' ordinary; then say "     way: take over the sign-in"; return 0; fi
    signins "take over"; close_all; helper_answers || true
    inside 'tsdiscon 1' > /dev/null 2>&1 || true
    sleep 5
    if opens character-map 'character map' ordinary-2; then say "     way: disconnect the hidden screen first"; return 0; fi
    signins "disconnect first"; close_all; helper_answers || true
    inside 'logoff 1' > /dev/null 2>&1 || true
    sleep 15
    if opens character-map 'character map' ordinary-3; then say "     way: sign out on the hidden screen first"; return 0; fi
    helper_answers || true
    signins "sign out first"
    return 1
}
check "an ordinary program opens in its own window" ordinary_opens
if [ -n "$failed" ]; then say "NOT PASSED, stopped early:$failed"; exit 1; fi
signins "it works"
check "a second program shares the connection" second_program
picture two-programs
close_all
check "a Store program opens (Notepad)" opens notepad notepad store-program
close_all

say "2. Can Windows reach this PC and the network around it?"
python3 -m http.server 8099 --bind 0.0.0.0 -d "$HOME/WinShare" > /dev/null 2>&1 &
for address in $(hostname -I) 10.0.2.2; do
    say "     $address: $(inside "(Test-NetConnection $address -Port 8099 -WarningAction SilentlyContinue).TcpTestSucceeded" | head -1 || true)"
done

say "3. Making Windows small"
trim="$(base64 -w0 /opt/trim.ps1)"
inside "New-Item -ItemType Directory C:\\ProgramData\\WistOS -Force | Out-Null
[IO.File]::WriteAllBytes('C:\\ProgramData\\WistOS\\trim.ps1', [Convert]::FromBase64String('$trim'))
schtasks /Create /F /TN WistOSTrim /SC ONCE /ST 00:00 /RU SYSTEM /RL HIGHEST /TR 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\ProgramData\\WistOS\\trim.ps1'
schtasks /Run /TN WistOSTrim" > "$out/trim-start.txt" 2>&1 || true
trimmed() {
    for _ in $(seq 120); do
        if inside 'Test-Path C:\ProgramData\WistOS\trim.done' 2>/dev/null | grep -q True; then return 0; fi
        sleep 15
    done
    return 1
}
check "trimming finished" trimmed
inside 'Get-Content C:\ProgramData\WistOS\trim.json' > "$out/trim.json" 2>&1 || true
inside 'Get-Content C:\ProgramData\WistOS\trim.log -Tail 200' > "$out/trim.log" 2>&1 || true
# Visual C++, from Microsoft, and 7-Zip as a small everyday program.
# shellcheck disable=SC2016
inside '[Net.ServicePointManager]::SecurityProtocol = "Tls12"; $ProgressPreference = "SilentlyContinue"
Invoke-WebRequest https://aka.ms/vs/17/release/vc_redist.x64.exe -OutFile C:\vc.exe -UseBasicParsing
$p = Start-Process C:\vc.exe "/install /quiet /norestart" -Wait -PassThru; "Visual C++: " + $p.ExitCode' >> "$out/runtimes.txt" 2>&1 || true
# shellcheck disable=SC2016
inside '$ProgressPreference = "SilentlyContinue"; Invoke-WebRequest https://www.7-zip.org/a/7z2409-x64.msi -OutFile C:\7z.msi -UseBasicParsing
$p = Start-Process msiexec "/i C:\7z.msi /qn" -Wait -PassThru; "7-Zip: " + $p.ExitCode
"WebView2: " + (Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" -ErrorAction SilentlyContinue).pv' >> "$out/runtimes.txt" 2>&1 || true
cat "$out/runtimes.txt"

say "4. Small Windows, started again"
winpodx pod restart > "$out/restart.txt" 2>&1 || true
check "the helper answers after a restart" helper_answers
sleep 45
size after
inside '"defender: " + (Get-Service WinDefend -ErrorAction SilentlyContinue).Status; "update: " + (Get-Service wuauserv).StartType; "remote desktop: " + (Get-Service TermService).Status' | tee "$out/after.txt" || true
winpodx app refresh > "$out/refresh.txt" 2>&1 || true
winpodx app list > "$out/apps-after.txt" 2>&1 || true
say "     programs in the Start menu: $(($(wc -l < "$out/apps-after.txt") - 2))"
check "Notepad opens in its own window" opens notepad notepad notepad
close_all
check "7-Zip opens in its own window" opens 7-zip-file-manager '7-zip' small-tool
close_all
check "the Microsoft Store opens in its own window" opens microsoft-store 'store' store
close_all

say "5. Pausing and waking"
pauses() {
    python3 -c 'from winpodx.core.config import Config; from winpodx.core.daemon import suspend_pod; assert suspend_pod(Config.load())' &&
        [ "$(podman inspect --format '{{.State.Status}}' winpodx-windows)" = paused ]
}
check "Windows pauses" pauses
check "it wakes when a program is opened" opens character-map 'character map' after-pause
close_all
check "Windows shuts down" winpodx pod stop
if [ -n "$failed" ]; then
    say "NOT PASSED${failed}"
    exit 1
fi
say "PASSED"
