#!/bin/bash
# Compiles the parts of WisOs that are written in C++ for Qt into TARGET, for this kind of processor.
# Usage: build-qt.sh TARGET_FOLDER     Needs g++, pkg-config, qt6-base-dev and qt6-declarative-dev.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
target="$(mkdir -p "$1" && cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
safe=(-std=c++17 -O2 -Wall -Wextra -Werror -D_FORTIFY_SOURCE=2 -fstack-protector-strong -Wl,-z,relro,-z,now)
read -ra headers <<<"$(pkg-config --cflags-only-I Qt6Quick Qt6DBus)"
read -ra flags <<<"$(pkg-config --cflags --libs Qt6Quick Qt6DBus)"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/engine.cpp" "${headers[@]}" -o "$work/engine.moc"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/people.h" "${headers[@]}" -o "$work/people.cpp"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/combos.h" "${headers[@]}" -o "$work/combos.cpp"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/radio.h" "${headers[@]}" -o "$work/radio.cpp"
g++ "${safe[@]}" -fPIC -shared \
    -I"$work" -I"$here/qt" "$here/qt/engine.cpp" "$work/people.cpp" "$work/radio.cpp" "$work/combos.cpp" -o "$work/libwisosengine.so" "${flags[@]}" -lcrypt
read -ra plain <<<"$(pkg-config --cflags --libs Qt6Core Qt6DBus)"
g++ "${safe[@]}" -fPIC -pie "$here/qt/clipboard.cpp" -o "$work/wisos-clipboard" "${plain[@]}"
strip "$work/libwisosengine.so" "$work/wisos-clipboard"
install -D -m 0755 -t "$target/usr/bin" "$work/wisos-clipboard"
folder="$target/usr/lib/$(gcc -print-multiarch)/qt6/qml/org/wisos/engine"
install -D -m 0644 -t "$folder" "$work/libwisosengine.so" "$here/qt/qmldir"
