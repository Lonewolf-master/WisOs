#!/bin/bash
# Compiles the parts of WisOs that are written in C++ for Qt into TARGET, for this kind of processor.
# Usage: build-qt.sh TARGET_FOLDER     Needs g++, pkg-config, qt6-base-dev and qt6-declarative-dev.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
target="$(mkdir -p "$1" && cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
read -ra headers <<<"$(pkg-config --cflags-only-I Qt6Quick Qt6DBus)"
read -ra flags <<<"$(pkg-config --cflags --libs Qt6Quick Qt6DBus)"
"$(pkg-config --variable=libexecdir Qt6Core)/moc" "$here/qt/engine.cpp" "${headers[@]}" -o "$work/engine.moc"
g++ -std=c++17 -O2 -fPIC -shared -Wall -Wextra -Werror -D_FORTIFY_SOURCE=2 -fstack-protector-strong -Wl,-z,relro,-z,now \
    -I"$work" "$here/qt/engine.cpp" -o "$work/libwisosengine.so" "${flags[@]}"
strip "$work/libwisosengine.so"
folder="$target/usr/lib/$(gcc -print-multiarch)/qt6/qml/org/wisos/engine"
install -D -m 0644 -t "$folder" "$work/libwisosengine.so" "$here/qt/qmldir"
