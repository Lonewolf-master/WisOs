#!/bin/bash
# Is WistOS ready for programs from other Linux versions (DistroBridge)?
# Four of them at once, each without special rights, sharing the user's home
# and screen: install a program with the distribution's own tool and open it.
# Runs as a normal user.
set -uo pipefail
out="$HOME/results"
export DISPLAY=:9
mkdir -p "$out" "$HOME/Documents"
echo "from WistOS" > "$HOME/Documents/shared.txt"
say() { printf '%s  %s\n' "$(date -u +%H:%M:%S)" "$*" | tee -a "$out/steps.txt"; }
Xvfb :9 -screen 0 1000x700x24 -ac > /dev/null 2>&1 &
sleep 2
openbox > /dev/null 2>&1 &

declare -A image=([debian]=docker.io/library/debian:13 [ubuntu]=docker.io/library/ubuntu:24.04
    [fedora]=registry.fedoraproject.org/fedora:43 [arch]=docker.io/library/archlinux:latest)
declare -A install=([debian]="apt-get update -qq && apt-get install -y -qq --no-install-recommends x11-apps"
    [ubuntu]="apt-get update -qq && apt-get install -y -qq --no-install-recommends x11-apps"
    [fedora]="dnf install -y -q xeyes" [arch]="pacman -Syu --noconfirm xorg-xeyes")
# The few rights that package tools need. Nothing else, and never --privileged.
rights=(--cap-drop all --security-opt no-new-privileges)
for right in CHOWN DAC_OVERRIDE FOWNER FSETID SETUID SETGID SETFCAP SYS_CHROOT KILL; do rights+=(--cap-add "$right"); done

one() {
    local name="$1" box="try-$1" log="$out/$1.log" began
    began=$(date +%s)
    podman pull -q "${image[$name]}" >> "$log" 2>&1 || { say "NO   $name: download"; return 1; }
    podman run -d --name "$box" --userns keep-id "${rights[@]}" -v "$HOME:$HOME" -v /tmp/.X11-unix:/tmp/.X11-unix:ro \
        -e DISPLAY -e HOME="$HOME" "${image[$name]}" sleep infinity >> "$log" 2>&1 || { say "NO   $name: start"; return 1; }
    podman exec -u root "$box" sh -c "${install[$name]}" >> "$log" 2>&1 || { say "NO   $name: installing a program"; tail -4 "$log"; return 1; }
    podman exec "$box" sh -c 'cat "$HOME/Documents/shared.txt" && echo "from '"$name"'" > "$HOME/Documents/'"$name"'.txt"' >> "$log" 2>&1 || { say "NO   $name: shared folder"; return 1; }
    [ "$(stat -c %U "$HOME/Documents/$name.txt")" = "$(id -un)" ] || { say "NO   $name: the file does not belong to the user"; return 1; }
    podman exec -d "$box" xeyes -title "eyes from $name" >> "$log" 2>&1
    for _ in $(seq 20); do
        if wmctrl -l | grep -q "eyes from $name"; then say "yes  $name: installs, shares files and opens a window ($(($(date +%s) - began)) seconds with download)"; return 0; fi
        sleep 1
    done
    say "NO   $name: no window"
    return 1
}
declare -A jobs
for name in "${!image[@]}"; do one "$name" & jobs[$name]=$!; done
failed=0
for name in "${!jobs[@]}"; do wait "${jobs[$name]}" || failed=1; done
sleep 1
import -window root "$out/four-at-once.png"
if podman exec try-arch sh -c 'ls /run/podman /run/user 2>/dev/null | grep -q sock'; then say "NO   a container can reach Podman"; failed=1; else say "yes  no container can reach Podman"; fi
began=$(date +%s%N); podman stop -t 1 try-debian > /dev/null; podman start try-debian > /dev/null
say "     stopping and starting again: $((($(date +%s%N) - began) / 1000000)) ms"
podman ps -a --size --format '{{.Names}} {{.Size}}' | tee "$out/size.txt"
podman stats --no-stream --format '{{.Name}} {{.MemUsage}} {{.CPUPerc}}' 2>&1 | tee "$out/memory.txt"
if [ "$failed" = 0 ]; then say PASSED; else say "NOT PASSED"; exit 1; fi
