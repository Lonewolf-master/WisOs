#!/bin/bash
# Opens Debian's Chromium with WisOs's files and asks which start page it shows.
# Runs inside a Debian 13 container; the WisOs files are in /wisos.
# Each way gets its own profile, screen and port, so they run side by side.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
{ apt-get update -qq && apt-get install -y -qq --no-install-recommends chromium webext-plasma-browser-integration xvfb curl python3 xauth; } >/dev/null 2>&1 || exit 1
chromium --version
cp -r /wisos/usr/share/chromium/extensions/wistoria /usr/share/chromium/extensions/
cp /wisos/etc/chromium.d/wistoria /etc/chromium.d/
ls -l /usr/share/chromium/extensions
number=0
way() { # name, then extra words for the browser
    local name="$1" home port page; shift
    number=$((number + 1)); port=$((9300 + number))
    home="$(mktemp -d)"
    (
        export HOME="$home"
        [[ $name != *"developer mode" ]] || { mkdir -p "$home/.config/chromium/Default"
            echo '{"extensions":{"ui":{"developer_mode":true}}}' >"$home/.config/chromium/Default/Preferences"; }
        if [[ $name == "opened before"* ]]; then  # and stopped while it was open
            echo '<title>page</title>' >"$home/page.html"
            timeout 12 xvfb-run -a chromium --no-sandbox --ozone-platform=x11 --user-data-dir="$home/.config/chromium" "$home/page.html" >/dev/null 2>&1
            pkill -f "user-data-dir=$home/" ; sleep 1
        fi
        timeout 45 xvfb-run -a chromium --no-sandbox --ozone-platform=x11 --remote-debugging-port=$port \
            --user-data-dir="$home/.config/chromium" --enable-logging=stderr "$@" >"$home/log" 2>&1 &
        for _ in $(seq 25); do
            sleep 1
            page="$(curl -sf "http://127.0.0.1:$port/json" | python3 -c '
import json, sys
print(" | ".join(one["type"] + " " + one["title"] + " " + one["url"] for one in json.load(sys.stdin)))' 2>/dev/null)"
            [[ "$page" != *'page Wistoria '* ]] || break
        done
        echo "== $name: $page"
        grep -iE 'extension|manifest' "$home/log" | head -5
        [[ "$page" == *'page Wistoria '* ]]
    ) &
    jobs_[$!]="$name"
}
declare -A jobs_
way "as shipped"
way "opened before"
if [[ "${1:-}" == all ]]; then
    way "opened before, developer mode"
    way "opened before, only ours" --load-extension=/usr/share/chromium/extensions/wistoria
fi
status=0
for id in "${!jobs_[@]}"; do
    if wait "$id"; then echo "yes  ${jobs_[$id]}"; else echo "NO   ${jobs_[$id]}"; [[ "${jobs_[$id]}" == try* ]] || status=1; fi
done
exit $status
