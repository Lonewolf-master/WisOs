#!/bin/bash
# Steam through "wis install steam": it must get as far as its sign-in window.
# Playing needs an account and a graphics card, so the founder tests that.
set -uo pipefail
out="$HOME/results"
export DISPLAY=:9 PATH="$HOME/.local/bin:$PATH"
mkdir -p "$out"
say() { printf '%s  %s\n' "$(date -u +%H:%M:%S)" "$*" | tee -a "$out/steps.txt"; }
Xvfb :9 -screen 0 1400x900x24 -ac +extension GLX > /dev/null 2>&1 &
sleep 2
openbox > /dev/null 2>&1 &
if ! wis install steam -y > "$out/install.log" 2>&1; then tail -8 "$out/install.log"; say "NOT PASSED: Steam was not installed"; exit 1; fi
say "yes  wis installs Steam: $(flatpak list --user --app --columns=application,version | tr '\t' ' ')"
say "     space used: $(du -sh "$HOME/.local/share/flatpak" | cut -f1)"
dbus-run-session -- flatpak run com.valvesoftware.Steam > "$out/steam.log" 2>&1 & steam=$!
seen=""
for n in $(seq 60); do
    sleep 5
    wmctrl -l >> "$out/windows.txt" 2>&1
    if ! kill -0 "$steam" 2> /dev/null; then say "     Steam ended by itself after $((n * 5)) seconds"; break; fi
    if wmctrl -l | grep -i 'sign in'; then seen=1; sleep 15; break; fi
    if ((n % 12 == 0)); then import -window root "$out/after-$((n * 5)).png"; fi
done
import -window root "$out/steam.png"
{ free -m; df -h /dev/shm; } > "$out/memory.txt"
# Steam's own logs say how far it came. Nobody is signed in, so they hold nothing private.
mkdir -p "$out/logs"
cp "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/logs/"*.txt "$out/logs/" 2> /dev/null
ps -eo etimes,pcpu,rss,args --sort=-pcpu | cut -c1-220 | head -25 > "$out/processes.txt"
if [ -n "$seen" ]; then say "yes  Steam opens and shows its sign-in window"; say PASSED; else tail -15 "$out/steam.log"; say "NOT PASSED: no sign-in window"; exit 1; fi
