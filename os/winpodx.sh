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
echo "https://github.com/kernalix7/winpodx commit $commit, changed by WistOS (see os/winpodx.sh)" > "$place/SOURCE"
python3 -m compileall -q "$place/src"

cat > "$target/usr/local/bin/winpodx" <<'SH'
#!/bin/sh
PYTHONPATH=/opt/winpodx/src exec python3 -m winpodx "$@"
SH
chmod 0755 "$target/usr/local/bin/winpodx"
chmod -R u=rwX,go=rX "$place"
