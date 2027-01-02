#!/bin/bash
# Compiles the parts of WisOs that are written in C++ for Qt into TARGET, for this kind of processor.
# Usage: build-qt.sh TARGET_FOLDER     Needs g++, pkg-config, qt6-base-dev, qt6-declarative-dev, libwayland-dev and libkf6kio-dev.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
target="$(mkdir -p "$1" && cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# shellcheck disable=SC2054 # The commas belong to the linker's words.
safe=(-std=c++17 -O2 -Wall -Wextra -Werror -D_FORTIFY_SOURCE=2 -fstack-protector-strong -Wl,-z,relro,-z,now)
read -ra headers <<<"$(pkg-config --cflags-only-I Qt6Quick Qt6DBus)"
read -ra flags <<<"$(pkg-config --cflags --libs Qt6Quick Qt6DBus)"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/engine.cpp" "${headers[@]}" -o "$work/engine.moc"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/people.h" "${headers[@]}" -o "$work/people.cpp"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/combos.h" "${headers[@]}" -o "$work/combos.cpp"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/radio.h" "${headers[@]}" -o "$work/radio.cpp"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/pressed.h" "${headers[@]}" -o "$work/pressed.cpp"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/fingers.h" "${headers[@]}" -o "$work/fingers.cpp"
# How to ask KDE's window manager about Ctrl, made from KDE's own description (LGPL-2.1+).
wayland-scanner client-header "$here/qt/keystate.xml" "$work/keystate.h"
wayland-scanner private-code "$here/qt/keystate.xml" "$work/keystate.c"
gcc -O2 -fPIC -c "$work/keystate.c" -o "$work/keystate.o"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/held.h" "${headers[@]}" -o "$work/held.cpp"
g++ "${safe[@]}" -fPIC -shared \
    -I"$work" -I"$here/qt" "$here/qt/engine.cpp" "$work/people.cpp" "$work/radio.cpp" "$work/combos.cpp" "$work/held.cpp" "$work/pressed.cpp" "$work/fingers.cpp" "$work/keystate.o" -o "$work/libwisosengine.so" "${flags[@]}" -lcrypt -lwayland-client
read -ra plain <<<"$(pkg-config --cflags --libs Qt6Core Qt6DBus)"
g++ "${safe[@]}" -fPIC -pie "$here/qt/clipboard.cpp" -o "$work/wisos-clipboard" "${plain[@]}"
g++ "${safe[@]}" -fPIC -pie "$here/qt/folders.cpp" -o "$work/wisos-folders" "${plain[@]}"
g++ "${safe[@]}" -fPIC -pie "$here/qt/chooser.cpp" -o "$work/wisos-chooser" "${plain[@]}"
# Who asks when files are copied. KDE's libraries bring no pkg-config files; their headers stand side by side.
kde=()
for one in /usr/include/KF6/*/; do kde+=(-isystem "${one%/}"); done
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/copies/copies.cpp" "${headers[@]}" -o "$work/copies.moc"
read -ra wide <<<"$(pkg-config --cflags --libs Qt6Quick Qt6Widgets)"
g++ "${safe[@]}" -fPIC -shared -I"$work" "${kde[@]}" "$here/qt/copies/copies.cpp" -o "$work/libwisoscopies.so" \
    "${wide[@]}" -lKF6KIOWidgets -lKF6KIOCore -lKF6JobWidgets -lKF6CoreAddons -lKF6ConfigCore
strip "$work/libwisoscopies.so" "$work/libwisosengine.so" "$work/wisos-clipboard" "$work/wisos-folders" "$work/wisos-chooser"
install -D -m 0755 -t "$target/usr/bin" "$work/wisos-clipboard" "$work/wisos-folders" "$work/wisos-chooser"
folder="$target/usr/lib/$(gcc -print-multiarch)/qt6/qml/org/wisos/engine"
install -D -m 0644 -t "$folder" "$work/libwisosengine.so" "$here/qt/qmldir"
install -D -m 0644 -t "${folder%/engine}/copies" "$work/libwisoscopies.so" "$here/qt/copies/qmldir"
