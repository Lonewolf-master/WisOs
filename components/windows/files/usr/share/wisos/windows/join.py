"""WisOs's addition to WinPodX: opens a program in the Windows sign-in that
already shows programs. Windows allows one sign-in at a time, so a second
connection would take the first program's window away.

components/windows/winpodx.sh copies this file into WinPodX as winpodx/core/wisos_join.py.
"""
import base64
import json
import logging
import re
import uuid
from pathlib import Path

log = logging.getLogger(__name__)
SCRIPT = Path("/usr/share/wisos/windows/open-in-session.ps1")


def request(app_executable, launch_uri, default_args, file_unc):
    """What Windows is asked to start: a program and its words."""
    if launch_uri:  # a program from the Microsoft Store, by its family name
        if not re.fullmatch(r"[A-Za-z0-9._-]+![A-Za-z0-9._-]+", launch_uri.strip()):
            raise ValueError(f"not the name of a Store program: {launch_uri!r}")
        # WinPodX's own starter. Explorer would open a folder instead.
        return {"program": r"C:\Windows\System32\wscript.exe",
                "arguments": r"C:\Users\Public\winpodx\launchers\launch_uwp.vbs " + launch_uri.strip()}
    words = [default_args or ""]
    if file_unc:
        words.append(f'"{file_unc}"')
    if app_executable.startswith("\\\\"):
        # A file of the user. Only the sign-in itself can reach it, so
        # something inside that sign-in must start it.
        words.insert(0, f'/d /c start "" "{app_executable}"')
        app_executable = r"C:\Windows\System32\cmd.exe"
    return {"program": app_executable, "arguments": " ".join(word for word in words if word)}


def powershell(wanted):
    """Hands the request over as a file, so that no name is read as a command."""
    ident = uuid.uuid4().hex
    script = base64.b64encode(SCRIPT.read_bytes()).decode()
    data = base64.b64encode(json.dumps(wanted).encode()).decode()
    return rf"""$ErrorActionPreference = 'Stop'
$d = 'C:\ProgramData\WisOs'; New-Item -ItemType Directory $d -Force | Out-Null
[IO.File]::WriteAllBytes("$d\open.ps1", [Convert]::FromBase64String('{script}'))
[IO.File]::WriteAllBytes("$d\{ident}.json", [Convert]::FromBase64String('{data}'))
$a = New-ScheduledTaskAction -Execute powershell.exe -Argument "-NoProfile -ExecutionPolicy Bypass -File $d\open.ps1 -Request $d\{ident}.json"
Register-ScheduledTask -Force -TaskName 'WisOs {ident}' -User SYSTEM -RunLevel Highest -Action $a | Out-Null
Start-ScheduledTask 'WisOs {ident}'
foreach ($i in 1..60) {{ if (Test-Path "$d\{ident}.json.done") {{ break }}; Start-Sleep -Milliseconds 300 }}
if (Test-Path "$d\{ident}.json.done") {{ Get-Content "$d\{ident}.json.done" }} else {{ 'no answer' }}
Unregister-ScheduledTask 'WisOs {ident}' -Confirm:$false
Remove-Item "$d\{ident}.json*" -Force -ErrorAction SilentlyContinue
"""


def join(cfg, app_executable, launch_uri=None, default_args=None, file_unc=None):
    """True if the program was opened beside the others. False means that a
    connection of its own is needed."""
    from winpodx.core.agent import AgentClient, AgentError
    from winpodx.core.process import list_active_sessions

    if not list_active_sessions() or not (app_executable or launch_uri):
        return False
    try:
        answer = AgentClient(cfg).exec(powershell(request(app_executable, launch_uri, default_args, file_unc)), timeout=40)
    except (AgentError, OSError, ValueError) as error:
        log.warning("could not join the open program: %s", error)
        return False
    log.info("join: %s", answer.stdout.strip())
    return "opened in session" in answer.stdout
