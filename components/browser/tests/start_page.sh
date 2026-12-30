#!/bin/bash
# Opens Debian's Chromium with WisOs's files and asks which start page it shows:
# the first time, and again after it was closed.
# Runs inside a Debian 13 container; WisOs's folder is in /wisos.
set -uo pipefail
export DEBIAN_FRONTEND=noninteractive
{ apt-get update -qq && apt-get install -y -qq --no-install-recommends chromium webext-plasma-browser-integration xvfb curl python3 openssl xauth procps; } >/dev/null 2>&1 || exit 1
chromium --version
grep -hv '^#' /etc/chromium.d/* | grep -v '^$'
grep -aoE 'NtpFooter[A-Za-z]*' /usr/lib/chromium/chromium | sort | uniq -c
python3 /wisos/components/browser/pack-wistoria / || exit 1
cp /wisos/components/browser/files/etc/chromium.d/wistoria /etc/chromium.d/
home="$(mktemp -d)"
status=0
for time in first second third; do
    HOME="$home" timeout 40 xvfb-run -a chromium --no-sandbox --ozone-platform=x11 --remote-debugging-port=9333 \
        --user-data-dir="$home/.config/chromium" --enable-logging=stderr >"$home/log" 2>&1 &
    for _ in $(seq 15); do
        sleep 1
        page="$(curl -sf http://127.0.0.1:9333/json | python3 -c '
import json, sys
print(" | ".join(one["title"] + " " + one["url"] for one in json.load(sys.stdin) if one["type"] == "page"))' 2>/dev/null)"
        [[ "$page" != 'Wistoria '* ]] || break
    done
    if [[ "$page" == 'Wistoria '* ]]; then echo "yes  $time time: $page"; else echo "NO   $time time: $page"; status=1; fi
    # Chromium's own strip below our page, with its name and a button to change it.
    if curl -sf http://127.0.0.1:9333/json | grep -i 'newtab-footer'; then echo "NO   $time time: Chromium's strip is there"; status=1; fi
    grep -iE 'crx|manifest' "$home/log" | head -5
    ls "$home/.config/chromium/Default/Extensions" 2>/dev/null
    sleep 3
    # Closes it as a user would: only the main program is asked, and it saves its settings.
    pkill -TERM -of "^/usr/lib/chromium/chromium .*user-data-dir=$home/"
    wait
done
exit $status
