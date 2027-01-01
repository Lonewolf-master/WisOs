#!/bin/bash
# Compiles the speech engine whisper.cpp (MIT) into TARGET, for this kind of processor.
# Usage: whisper.sh TARGET_FOLDER     Needs git, cmake, make and g++.
# Every step of the processor family gets its own part, and the engine picks the right
# one when it starts: one made for the newest would crash on older PCs, one for the
# oldest would be many times slower on all others.
set -euo pipefail
target="$(mkdir -p "$1" && cd "$1" && pwd)"
# v1.9.6, 23 November 2026. Git checks by itself that this number fits what it gets.
commit=96ec4d9823e9d0211944172da35f9f29134af990
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git init -q "$work/source"
cd "$work/source"
for try in 1 2 3; do
    if git fetch -q --depth 1 https://github.com/ggml-org/whisper.cpp "$commit"; then break; fi
    if ((try == 3)); then exit 1; fi
    sleep 10
done
git checkout -q FETCH_HEAD
if ! { cmake -B build -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DGGML_NATIVE=OFF -DGGML_BACKEND_DL=ON \
    -DGGML_CPU_ALL_VARIANTS=ON -DGGML_OPENMP=OFF -DGGML_CCACHE=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_SERVER=OFF \
    -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON -DCMAKE_INSTALL_RPATH="\$ORIGIN" &&
    cmake --build build --target whisper-cli -j "$(nproc)"; } >"$work/log" 2>&1; then
    grep -nE 'error|Error' "$work/log" | head -20
    tail -30 "$work/log"
    exit 1
fi
folder="$target/usr/lib/wisos/speech"
mkdir -p "$folder"
find build \( -name whisper-cli -o -name '*.so' -o -name '*.so.*' \) \( -type f -o -type l \) -exec cp -a {} "$folder/" \;
# The engine, and at least the plainest part for the processor.
[[ -x "$folder/whisper-cli" ]] && compgen -G "$folder/libggml-cpu-*.so" >/dev/null
find "$folder" -type f -exec strip --strip-unneeded {} +
install -D -m 0644 LICENSE "$target/usr/share/doc/wisos-speech/copyright"
