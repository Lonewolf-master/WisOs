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

scripts=(check.sh preview.sh os/themes.sh os/winpodx.sh os/umu.sh os/freerdp.sh tests/winpodx/slice.sh tests/winpodx/image_parts.sh tests/proton/slice.sh tests/distros/foundation.sh tests/distros/bridge.sh tests/distros/wis.sh tests/distros/steam.sh os/docker/publish.sh tests/docker_pack_test.sh tests/packages_test.sh tests/windows_firewall_test.sh os/build.sh os/build-in-container.sh
    os/config/hooks/normal/0500-wisos.hook.chroot tests/boot/guest/install.sh
    os/config/includes.chroot/usr/lib/wisos/selftest os/config/includes.chroot/usr/lib/wisos/android-setup
    os/config/includes.chroot/usr/lib/wisos/android-share
    os/config/includes.chroot/usr/bin/wisos-android
    os/config/includes.chroot/usr/bin/wisos-pc
    os/config/includes.chroot/usr/bin/wisos-windows os/config/includes.chroot/usr/lib/wisos/windows-setup os/config/includes.chroot/usr/lib/wisos/snapshot
    os/config/includes.chroot/usr/bin/wisos-style)
shellcheck=koalaman/shellcheck:v0.9.0  # the version GitHub's computers have
if command -v shellcheck >/dev/null; then
    start shellcheck shellcheck "${scripts[@]}"
elif docker image inspect "$shellcheck" >/dev/null 2>&1; then
    start shellcheck docker run --rm --network none -v "$PWD:/mnt:ro" "$shellcheck" "${scripts[@]}"
else
    echo "note: shellcheck is not installed; it will still run on GitHub"
fi
# Catches typing mistakes in widgets, which otherwise show up only after a full build.
if [[ -x /usr/lib/qt6/bin/qmlformat ]]; then
    while read -r file; do
        start "qml.$(basename "$(dirname "${file%/contents/*}/x")").$(basename "$file")" /usr/lib/qt6/bin/qmlformat "$file"
    done < <(find os/config -name '*.qml' \( -path '*/plasmoids/*' -o -path '*/kwin/*' -o -path '*/windows-mode/*' \))
else
    echo "note: qmlformat is not installed; it will still run on GitHub"
fi
if command -v cargo >/dev/null; then
    start rust bash -c 'cd components/windows-service && cargo fmt --check && cargo clippy -q --offline --all-targets -- -D warnings && cargo test -q --offline'
fi
for test in tests/test_*.py; do
    name="$(basename "$test" .py)"
    if [[ $name == test_boot_harness ]]; then
        # Each case starts its own small virtual PC, so run them side by side.
        while read -r case; do
            start "$name.$case" python3 "$test" -k "*.$case"
        done < <(grep -oP '^    def \Ktest_\w+' "$test")
    else
        start "$name" python3 "$test"
    fi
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
