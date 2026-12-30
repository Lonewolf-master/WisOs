#!/bin/bash
# Puts umu-launcher into the image: it runs Proton outside Steam.
# Usage: umu.sh TARGET, where TARGET is the image's root folder.
# umu-launcher 1.4.4, GPL-3.0, used unchanged. The single-file version holds its
# Python parts, so the image needs no 32-bit packages. Proton itself (about
# 2.3 GB on disk) is fetched when the user opens the first Windows program.
set -euo pipefail
target="$1"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
curl -fsSL --retry 3 -o "$work/umu.tar" \
    https://github.com/Open-Wine-Components/umu-launcher/releases/download/1.4.4/umu-launcher-1.4.4-zipapp.tar
echo "eb590691841f7fad3fc3ad8fd5db4ccb87849fe7948e62b28ece7a4ee48cc851  $work/umu.tar" | sha256sum -c --quiet
tar -xf "$work/umu.tar" -C "$work"
install -D -m 0755 "$work/umu/umu-run" "$target/usr/local/bin/umu-run"
mkdir -p "$target/usr/share/doc/umu-launcher"
echo "umu-launcher 1.4.4, GPL-3.0, unchanged. Source: https://github.com/Open-Wine-Components/umu-launcher/tree/1.4.4" > "$target/usr/share/doc/umu-launcher/SOURCE"
