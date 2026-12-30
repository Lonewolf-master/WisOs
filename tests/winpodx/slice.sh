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
# Every window with its class and name. Not wmctrl: that crashes on windows of
# Windows programs.
windows() {
    local id
    for id in $(xprop -root _NET_CLIENT_LIST 2>/dev/null | grep -o '0x[0-9a-f]*'); do
        echo "$id $(xprop -id "$id" WM_CLASS _NET_WM_NAME WM_NAME 2>/dev/null | tr '\n' ' ')"
    done
}
# The size of the window with this text in its name, as "WIDTH HEIGHT".
size_of() {
    local id
    id="$(windows | grep -i "_NET_WM_NAME[^=]*= \"[^\"]*$1" | head -1 | cut -d' ' -f1)"
    [ -n "$id" ] && xwininfo -id "$id" | awk '/Width:/{w=$2} /Height:/{print w, $2}'
}
# A Store program first opens as a tiny window and then grows. Opens one three
# times and wants a whole window each time.
whole_window() {
    local app="$1" name="$2" least_w="$3" least_h="$4" w h n good=0
    for n in 1 2 3; do
        close_all
        winpodx app run "$app" >> "$out/runs.txt" 2>&1 &
        window "$name" > /dev/null || true
        sleep 6
        read -r w h <<< "$(size_of "$name" || echo 0 0)"
        say "     $app, time $n: ${w:-0} x ${h:-0}"
        picture "whole-$app-$n"
        if [ "${w:-0}" -ge "$least_w" ] && [ "${h:-0}" -ge "$least_h" ]; then good=$((good + 1)); fi
    done
    [ "$good" = 3 ]
}
# Waits until a window with this text in its name or class is shown.
window() {
    for _ in $(seq 45); do
        if windows | grep -i -- "$1"; then return 0; fi
        sleep 2
    done
    return 1
}

Xvfb :9 -screen 0 1600x900x24 > "$out/screen.log" 2>&1 &
sleep 2
openbox > /dev/null 2>&1 &

# A pretend microphone that hears a steady tone, and pretend loudspeakers.
loudest() { python3 -c 'import sys, wave, array; w = wave.open(sys.argv[1]); a = array.array("h", w.readframes(w.getnframes())); print(max(map(abs, a), default=0))' "$1"; }
sound_here() {
    systemctl --user start pipewire pipewire-pulse wireplumber || return 1
    for _ in $(seq 20); do pactl info > /dev/null 2>&1 && break; sleep 1; done
    pactl load-module module-null-sink sink_name=voice && pactl load-module module-null-sink sink_name=speakers || return 1
    pactl set-default-source voice.monitor && pactl set-default-sink speakers || return 1
    python3 -c '
import array, math, wave
w = wave.open("/tmp/tone.wav", "wb"); w.setparams((1, 2, 48000, 0, "NONE", ""))
w.writeframes(array.array("h", (int(12000 * math.sin(2 * math.pi * 440 * i / 48000)) for i in range(48000 * 60))).tobytes())'
    ( while paplay --device=voice /tmp/tone.wav; do :; done ) &
    sleep 2
    # The same way FreeRDP does it: through ALSA.
    arecord -q -d 2 -f S16_LE -r 44100 -c 1 /tmp/heard.wav || return 1
    [ "$(loudest /tmp/heard.wav)" -gt 3000 ]
}
sound_here > "$out/sound-here.txt" 2>&1 || { cat "$out/sound-here.txt"; say "the test machine has no working sound"; exit 1; }
say "Setting up"
WINPODX_NO_PROVISION=1 winpodx setup --non-interactive --backend podman --storage-path "$HOME/windows" --win-iso "$iso"
rm -f "$iso"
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
    { echo "== $3"; windows; } >> "$out/windows.txt" 2>&1
    { echo "== $3"; inside "$who"; } >> "$out/sessions.txt" 2>&1 || true
    return "$shown"
}
close_all() {
    pkill -f xfreerdp3 || true
    inside 'Stop-Process -Name charmap,msinfo32,notepad,7zFM,CalculatorApp,WinStore.App -Force -ErrorAction SilentlyContinue' > /dev/null 2>&1 || true
    sleep 6
}
# A second program from the Start menu, while the first one is open.
second_program() {
    winpodx app run system-information >> "$out/runs.txt" 2>&1
    window 'system information' >> "$out/windows.txt" && windows | grep -i 'character map' >> "$out/windows.txt" || return 1
    # Both in one connection: a second one would have taken the first away.
    [ "$(pgrep -c xfreerdp)" = 1 ]
}
# One storage: Windows works on the user's own files. A program among the
# user's files is opened by its Linux path, as a double-click does.
one_storage() {
    mkdir -p "$HOME/Documents" && echo "a letter from WisOs" > "$HOME/Documents/letter.txt"
    PYTHONPATH=/opt/winpodx/src python3 -c 'from winpodx.core.config import Config
from winpodx.core.rdp import launch_app
launch_app(Config.load(), r"C:\Windows\System32\cmd.exe", default_args=r"/c copy \\tsclient\home\Documents\letter.txt \\tsclient\home\Documents\from-windows.txt")'
    for _ in $(seq 15); do [ -s "$HOME/Documents/from-windows.txt" ] && break; sleep 2; done
    cmp "$HOME/Documents/letter.txt" "$HOME/Documents/from-windows.txt"
}
own_file() {
    python3 -m zipfile -e /opt/npp.zip "$HOME/Downloads/npp" || return 1
    timeout 120 /usr/lib/wisos/windows-app windows "$HOME/Downloads/npp/notepad++.exe" >> "$out/runs.txt" 2>&1
    window 'notepad++' >> "$out/windows.txt"
}
helper_answers() {
    export -f inside
    for _ in $(seq 40); do
        if timeout 20 bash -c "inside 'exit 0'" > /dev/null 2>&1; then return 0; fi
        sleep 5
    done
    return 1
}
# shellcheck disable=SC2016  # PowerShell's variables
size() { say "     $1: $(du -sh --exclude='*.iso' "$HOME/windows" | cut -f1) on disk; inside: $(inside '$o = Get-CimInstance Win32_OperatingSystem; $v = Get-Volume C; "{0:n1} GB used, {1:n1} GB memory in use" -f (($v.Size - $v.SizeRemaining) / 1GB), (($o.TotalVisibleMemorySize - $o.FreePhysicalMemory) / 1MB)' | tr -d '\r' | head -1)"; }

if [ -e /opt/probe.sh ]; then
    # shellcheck source=/dev/null
    . /opt/probe.sh
    exit 0
fi

say "1. Normal Windows"
size before
# shellcheck disable=SC2016  # PowerShell's $_
signins() {
    { echo "== $1"; inside '"one session per user: " + (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server").fSingleSessionPerUser
      query session
      Get-WinEvent -LogName "Microsoft-Windows-TerminalServices-LocalSessionManager/Operational" -MaxEvents 25 | Format-Table TimeCreated, Id, Message -Wrap | Out-String -Width 170'; } >> "$out/signins.txt" 2>&1 || true
}
check "an ordinary program opens in its own window" opens character-map 'character map' ordinary
if [ -n "$failed" ]; then signins "failed"; say "NOT PASSED, stopped early:$failed"; exit 1; fi
signins "it works"
check "a second program shares the connection" second_program
picture two-programs
check "Windows reads and writes the user's Documents" one_storage
mkdir -p "$HOME/Downloads"
check "a program among the user's files opens in Windows" own_file
picture own-file
close_all
check "a Store program opens (Notepad)" opens notepad notepad store-program
# The Store's window opens even when the Store does not work: then it shows a
# plain page with an apology. Real content has thousands of colours.
store_works() {
    local colours=0
    close_all
    winpodx app run microsoft-store >> "$out/runs.txt" 2>&1 &
    window 'store' > /dev/null || return 1
    for _ in $(seq 12); do
        sleep 5
        import -window root "$out/$1.png"
        colours="$(identify -format %k "$out/$1.png")"
        if [ "$colours" -gt 6000 ]; then break; fi
    done
    say "     $1: $colours colours"
    { echo "== $1"; inside "foreach (\$place in 'storeedgefd.dsx.mp.microsoft.com', 'displaycatalog.mp.microsoft.com', 'www.microsoft.com') { \"\$place \" + (Test-NetConnection \$place -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue) }
Get-Date; Get-Service wuauserv, bits, ClipSVC, AppXSvc, InstallService, LicenseManager, wlidsvc, TokenBroker, DoSvc, CryptSvc | Format-Table Name, Status, StartType -AutoSize | Out-String
Get-WinEvent -LogName Microsoft-Windows-Store/Operational -MaxEvents 25 -ErrorAction SilentlyContinue | Where-Object Level -le 3 | Format-List TimeCreated, Id, Message | Out-String -Width 300"; } >> "$out/store.txt" 2>&1
    inside "Get-Process WinStore.App -ErrorAction SilentlyContinue | Stop-Process -Force" > /dev/null 2>&1
    [ "$colours" -gt 6000 ]
}
# Our setup tool's own steps, not a copy of them.
say "     country of Windows: $(PYTHONPATH=/opt/winpodx/src python3 -B -c 'import importlib.util as u
from importlib.machinery import SourceFileLoader as L
l = L("setup", "/opt/setup-windows-apps"); m = u.module_from_spec(u.spec_from_loader("setup", l)); l.exec_module(m)
m.connect_microphone()
m.share_folders()
print(m.country(), m.set_country(m.country()).strip())' 2>&1 | tail -1)"
if store_works store-before; then say "     the Store works before trimming"; else say "     the Store does not work before trimming either"; fi
close_all

say "2. Can Windows reach this PC and the network around it?"
python3 -m http.server 8099 --bind 0.0.0.0 -d "$HOME/WinShare" > /dev/null 2>&1 &
for address in $(hostname -I) 10.0.2.2; do
    say "     $address: $(inside "(Test-NetConnection $address -Port 8099 -WarningAction SilentlyContinue).TcpTestSucceeded" | head -1 || true)"
done

say "3. Making Windows small"
trim="$(base64 -w0 /opt/trim.ps1)"
inside "New-Item -ItemType Directory C:\\ProgramData\\WisOs -Force | Out-Null
[IO.File]::WriteAllBytes('C:\\ProgramData\\WisOs\\trim.ps1', [Convert]::FromBase64String('$trim'))
schtasks /Create /F /TN WisOsTrim /SC ONCE /ST 00:00 /RU SYSTEM /RL HIGHEST /TR 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\\ProgramData\\WisOs\\trim.ps1'
schtasks /Run /TN WisOsTrim" > "$out/trim-start.txt" 2>&1 || true
trimmed() {
    for _ in $(seq 120); do
        if inside 'Test-Path C:\ProgramData\WisOs\trim.done' 2>/dev/null | grep -q True; then return 0; fi
        sleep 15
    done
    return 1
}
check "trimming finished" trimmed
inside 'Get-Content C:\ProgramData\WisOs\trim.json' > "$out/trim.json" 2>&1 || true
inside 'Get-Content C:\ProgramData\WisOs\trim.log -Tail 200' > "$out/trim.log" 2>&1 || true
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
check "the Microsoft Store opens and shows its programs" store_works store
check "Calculator opens beside the Store" opens calculator '"Calculator"' calculator
check "Calculator shows its whole window, three times" whole_window calculator Calculator 300 400
check "the Store shows its whole window, three times" whole_window microsoft-store 'Microsoft Store' 480 500
close_all

say "5. Sound and microphone"
sound() {
    local script answer=""
    script="$(base64 -w0 /opt/sound.ps1)"
    close_all
    winpodx app run character-map >> "$out/runs.txt" 2>&1 &
    window 'character map' > /dev/null || return 1
    inside "Remove-Item C:\\Users\\Public\\sound.txt -ErrorAction SilentlyContinue; [IO.File]::WriteAllBytes('C:\\Users\\Public\\sound.ps1', [Convert]::FromBase64String('$script'))" || return 1
    timeout 60 parecord --device=speakers.monitor --file-format=wav /tmp/speakers.wav &
    python3 -c '
from winpodx.core.config import Config
from winpodx.core.wisos_join import join
assert join(Config.load(), r"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", default_args=r"-NoProfile -ExecutionPolicy Bypass -File C:\Users\Public\sound.ps1")' || return 1
    for _ in $(seq 20); do
        sleep 2
        answer="$(inside 'Get-Content C:\Users\Public\sound.txt -ErrorAction SilentlyContinue' | head -1)"
        case "$answer" in microphone*) break ;; esac
    done
    pkill parecord; sleep 1
    say "     $answer"
    say "     loudspeakers: loudest $(loudest /tmp/speakers.wav)"
}
sound > "$out/sound.txt" 2>&1 || true
cat "$out/sound.txt"
microphone_works() { awk '/microphone loudest/ { for (i = 1; i < NF; i++) { if ($i == "loudest") l = $(i+1); if ($i == "tone") t = $(i+1) } } END { exit !(l > 1000 && t > 420 && t < 460) }' "$out/sound.txt"; }
speakers_work() { awk '/loudspeakers: loudest/ { l = $NF } END { exit !(l > 1000) }' "$out/sound.txt"; }
check "Windows hears the microphone" microphone_works
check "sound from Windows is heard" speakers_work

say "6. One storage"
# A program asks Windows for "Documents" and writes there, as every program does.
own_documents() {
    local script line
    rm -f "$HOME/Documents/by-windows.txt"
    # shellcheck disable=SC2016  # PowerShell's variables
    script="$(printf '%s' '$shell = New-Object -ComObject Shell.Application
$text = foreach ($name in "Personal", "My Pictures", "My Music", "My Video", "Downloads") { $name + "=" + $shell.NameSpace("shell:" + $name).Self.Path }
[IO.File]::WriteAllLines([Environment]::GetFolderPath("MyDocuments") + "\by-windows.txt", $text)' | iconv -f UTF-8 -t UTF-16LE | base64 -w0)"
    winpodx app run character-map >> "$out/runs.txt" 2>&1 &
    window 'character map' > /dev/null || return 1
    python3 -c '
import sys
from winpodx.core.config import Config
from winpodx.core.wisos_join import join
assert join(Config.load(), r"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", default_args="-NoProfile -EncodedCommand " + sys.argv[1])' "$script" || return 1
    for _ in $(seq 15); do [ -s "$HOME/Documents/by-windows.txt" ] && break; sleep 2; done
    tee "$out/own-documents.txt" < "$HOME/Documents/by-windows.txt" || return 1
    for line in 'Personal=\\tsclient\home\Documents' 'My Pictures=\\tsclient\home\Pictures' 'My Music=\\tsclient\home\Music' \
        'My Video=\\tsclient\home\Videos' 'Downloads=\\tsclient\home\Downloads'; do
        tr -d '\r' < "$out/own-documents.txt" | grep -qxF "$line" || return 1
    done
}
close_all
check "Documents in Windows is the user's Documents" own_documents
close_all

say "7. Pausing and waking"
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
