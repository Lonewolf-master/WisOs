#!/bin/bash
# Adds the Android system (LineageOS for Waydroid, without Google apps) to the
# image, so Android apps work with no internet.
# Usage: android.sh TARGET, where TARGET is the image's root folder.
#
# Waydroid uses files in this folder instead of downloading its own.
set -euo pipefail
images="$1/usr/share/waydroid-extra/images"
docs="$1/usr/share/doc/wistos-android"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$images" "$docs"
site=https://sourceforge.net/projects/waydroid/files/images

fetch() { # path sha256 file
    curl -fsSL --retry 5 --retry-all-errors --connect-timeout 30 "$site/$1/download" -o "$work/$3.zip"
    echo "$2  $work/$3.zip" | sha256sum -c --quiet
    unzip -q -o "$work/$3.zip" "$3" -d "$images"
    rm "$work/$3.zip"
    test -s "$images/$3"
    echo "$3: $site/$1 sha256 $2" >>"$docs/SOURCE"
}

: >"$docs/SOURCE"
fetch system/lineage/waydroid_x86_64/lineage-20.0-20260927-VANILLA-waydroid_x86_64-system.zip \
    053552725bf4ae25e2d3f7e6f1947203294aa9d73dc17fe1f3abe646e5d3bd8a system.img
fetch vendor/waydroid_x86_64/lineage-20.0-20261022-MAINLINE-waydroid_x86_64-vendor.zip \
    91663c337013145208b6c533d7e1fa2a915a9864ddc8fc56966f40cd759648ac vendor.img
echo "Built by the Waydroid project from LineageOS source: https://github.com/waydroid" >>"$docs/SOURCE"
chmod 0644 "$images"/*.img
