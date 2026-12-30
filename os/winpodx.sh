#!/bin/bash
# Puts WinPodX into the image: Windows programs in their own windows.
# Usage: winpodx.sh TARGET, where TARGET is the image's root folder.
#
# WinPodX 0.13.0 by Kim DaeHyun, MIT licence. Fetched by its exact commit, which
# Git checks by itself. It needs only Python's own parts, so no venv. The image
# holds no part of Windows: setup-windows-apps uses the user's own file.
set -euo pipefail
commit=c17842d443a7321eb4b027f22082c0a7652064b4
target="$(mkdir -p "$1" && cd "$1" && pwd)"
place="$target/opt/winpodx"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

git init -q "$work"
for try in 1 2 3; do
    if git -C "$work" fetch -q --depth 1 https://github.com/kernalix7/winpodx.git "$commit"; then break; fi
    if ((try == 3)); then echo "Could not fetch WinPodX" >&2; exit 1; fi
    sleep 5
done
git -C "$work" checkout -q FETCH_HEAD

rm -rf "$place"
mkdir -p "$place" "$target/usr/local/bin"
cp -r "$work"/{src,config,scripts,data,LICENSE,THIRD_PARTY_LICENSES.md,pyproject.toml} "$place/"

# Changed by WistOS, see DECISIONS.md 17:
# - without the part that replaces a file of Windows itself (rdprrap);
rm "$place"/config/oem/rdprrap-*.zip "$place"/config/oem/rdprrap_version.txt
# - without the menu entries that open a full Windows desktop.
python3 - "$place/src/winpodx/desktop/entry.py" <<'PY'
import sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
for old, new in (
    ('{folder_line}Actions=WindowsDesktop;\n\n[Desktop Action WindowsDesktop]\nName={desktop_action_name}\n'
     'Exec={winpodx_exe} app run desktop\n"""', '{folder_line}"""'),
    ('def install_desktop_shortcut(', 'def install_desktop_shortcut(*_args, **_kwargs):\n'
     '    """WistOS: never shows a full Windows desktop."""\n    return None\n\n\ndef _unused_desktop_shortcut('),
):
    if text.count(old) != 1:
        sys.exit(f"WinPodX changed: {old[:50]!r} found {text.count(old)} times")
    text = text.replace(old, new)
open(path, "w", encoding="utf-8").write(text)
PY
# - with one sign-in that all programs share. WinPodX asks Windows for several,
#   which only works with rdprrap; without it, Windows ends every program after
#   30 seconds because "another user is signed in".
python3 - "$place" <<'PY'
import sys
for name, old, new in (
    ("config/oem/install.bat", "/v fSingleSessionPerUser /t REG_DWORD /d 0 /f", "/v fSingleSessionPerUser /t REG_DWORD /d 1 /f"),
    ("scripts/windows/rdp_setup.reg", '"fSingleSessionPerUser"=dword:00000000', '"fSingleSessionPerUser"=dword:00000001'),
    ("src/winpodx/core/provisioner.py", "$single -eq 0)", "$single -eq 1)"),
    ("src/winpodx/core/provisioner.py", "if ($single -ne 0) {", "if ($single -ne 1) {"),
    ("src/winpodx/core/provisioner.py", '"-Value 0 -Type DWord -Force\\n"\n        "}\\n"\n        \'Write-Output "max_sessions:',
     '"-Value 1 -Type DWord -Force\\n"\n        "}\\n"\n        \'Write-Output "max_sessions:'),
):
    path = f"{sys.argv[1]}/{name}"
    text = open(path, encoding="utf-8", newline="").read()
    if text.count(old) != 1:
        sys.exit(f"WinPodX changed: {old[:50]!r} found {text.count(old)} times in {name}")
    open(path, "w", encoding="utf-8", newline="").write(text.replace(old, new))
PY
# - freeing that sign-in from the hidden screen before a program is opened.
#   Otherwise the hidden screen keeps it. The helper goes on working there.
python3 - "$place/src/winpodx/core/rdp.py" <<'PY'
import re
import sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
new = '''_SESSION_STATE_PS = (
    "if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { 'NOSHELL'; return }; "
    # A line "console  NAME  ID" means that somebody is signed in there.
    "$screen = query session | Select-String '^[ >]console\\\\s+\\\\S*[^\\\\d\\\\s]\\\\S*\\\\s+(\\\\d+)'; "
    "if ($screen) { tsdiscon $screen.Matches[0].Groups[1].Value; Start-Sleep 1 }; "
    "'READY'"
)
'''
text, count = re.subn(r"^_SESSION_STATE_PS = \(\n.*?^\)\n", lambda _: new, text, flags=re.M | re.S)
if count != 1 or text.count('if state == "READY":') != 1:
    sys.exit("WinPodX changed: the check of the Windows session")
# tsdiscon may print something before the last word.
text = text.replace('if state == "READY":', 'if state.endswith("READY"):')
open(path, "w", encoding="utf-8").write(text)
PY
# - opening a program beside those that are open, in the same sign-in.
install -m 0644 "$(dirname "$0")/config/includes.chroot/usr/share/wistos/windows/join.py" "$place/src/winpodx/core/wistos_join.py"
python3 - "$place/src/winpodx/core/rdp.py" <<'PY'
import sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
old = "    existing = _find_existing_session(app_name)\n    if existing is not None:\n        if not (file_path and app_executable):\n"
if text.count(old) != 1:
    sys.exit("WinPodX changed: opening a program")
text = text.replace(old, '''    if app_name != "desktop":
        from winpodx.core.wistos_join import join

        unc = None
        if file_path and app_executable:
            unc = file_path if url_scheme_of(file_path) else linux_to_unc(file_path, cfg.pod.home_share)
        if join(cfg, app_executable, launch_uri, default_args, unc):
            return RDPSession(app_name=app_name)

''' + old)
open(path, "w", encoding="utf-8").write(text)
PY
echo "https://github.com/kernalix7/winpodx commit $commit, changed by WistOS (see os/winpodx.sh)" > "$place/SOURCE"
python3 -m compileall -q "$place/src"

cat > "$target/usr/local/bin/winpodx" <<'SH'
#!/bin/sh
PYTHONPATH=/opt/winpodx/src exec python3 -m winpodx "$@"
SH
chmod 0755 "$target/usr/local/bin/winpodx"
chmod -R u=rwX,go=rX "$place"
