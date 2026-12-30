# Read by slice.sh when PROBE is set: finds out why programs that join the open
# sign-in stop when Documents is the user's own folder.
# shellcheck shell=bash disable=SC2016,SC2154
probe() {
    local label="$1" script
    say "== probe: $label"
    script="$(printf '%s\r\n' '@echo off' 'set o=C:\Users\Public\probe.txt' 'echo start %time% > %o%' 'whoami /groups | findstr /i "level" >> %o% 2>&1' \
        'echo home %time% >> %o%' 'dir /b \\tsclient\home >> %o% 2>&1' 'echo documents %time% >> %o%' 'dir \\tsclient\home\Documents >> %o% 2>&1' \
        'echo missing %time% >> %o%' 'dir \\tsclient\home\Documents\WindowsPowerShell >> %o% 2>&1' \
        'echo write %time% >> %o%' 'echo hello > \\tsclient\home\Documents\probe-write.txt 2>> %o%' \
        'echo powershell %time% >> %o%' 'powershell -NoProfile -Command "Get-Date; [Environment]::GetFolderPath(5)" >> %o% 2>&1' \
        'echo end %time% >> %o%' | base64 -w0)"
    inside "Remove-Item C:\\Users\\Public\\probe.txt -ErrorAction SilentlyContinue; [IO.File]::WriteAllBytes('C:\\Users\\Public\\probe.cmd', [Convert]::FromBase64String('$script'))"
    python3 -c '
import logging
logging.basicConfig(level=logging.INFO)
from winpodx.core.config import Config
from winpodx.core.wisos_join import join
print("joined:", join(Config.load(), r"C:\Windows\System32\cmd.exe", default_args=r"/c C:\Users\Public\probe.cmd"))' 2>&1 | tail -3
    sleep 25
    inside 'Get-Content C:\Users\Public\probe.txt; "---"; (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders").Personal; query session
Get-CimInstance Win32_Process | Where-Object { $_.SessionId -gt 0 -and $_.Name -match "powershell|cmd|WerFault|conhost" } | Format-Table ProcessId, SessionId, Name, CommandLine -AutoSize | Out-String -Width 220' || true
    picture "probe-${label// /-}"
    ls -la "$HOME/Documents"
}
open_one() {
    close_all
    winpodx app run character-map >> "$out/runs.txt" 2>&1 &
    window 'character map' > /dev/null || say "Character Map did not open"
    sleep 3
}
mkdir -p "$HOME/Documents" "$HOME/Downloads"
open_one; probe "before"
PYTHONPATH=/opt/winpodx/src python3 -B -c 'import importlib.util as u
from importlib.machinery import SourceFileLoader as L
l = L("setup", "/opt/setup-windows-apps"); m = u.module_from_spec(u.spec_from_loader("setup", l)); l.exec_module(m)
print(m.share_folders())'
probe "same sign-in"
open_one; probe "opened again"
winpodx pod restart > "$out/restart.txt" 2>&1 || true
helper_answers; sleep 30
open_one; probe "after restart"
sleep 40; probe "after restart, later"
winpodx pod stop || true
say "PROBE DONE"
