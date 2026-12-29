#!/bin/bash
# Quick checks, run in parallel. Takes seconds and needs no download.
# Building and booting the full ISO happens on GitHub (.github/workflows/image.yml).
set -uo pipefail
cd "$(dirname "$0")" || exit 1
logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT
declare -A jobs

start() {
    local name="$1"; shift
    "$@" >"$logs/$name" 2>&1 &
    jobs[$name]=$!
}

scripts=(check.sh os/build.sh os/build-in-container.sh
    os/config/hooks/normal/0500-wistos.hook.chroot
    os/config/includes.chroot/usr/lib/wistos/selftest)
if command -v shellcheck >/dev/null; then
    start shellcheck shellcheck "${scripts[@]}"
else
    echo "note: shellcheck is not installed; it will still run on GitHub"
fi
for test in tests/test_*.py; do
    start "$(basename "$test" .py)" python3 "$test"
done

status=0
for name in "${!jobs[@]}"; do
    if wait "${jobs[$name]}"; then
        echo "ok    $name ($(grep -hE '^(Ran|OK)' "$logs/$name" | tr '\n' ' '))"
    else
        echo "FAIL  $name"
        cat "$logs/$name"
        status=1
    fi
done
exit $status
