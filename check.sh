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

scripts=(check.sh components/speech/whisper.sh components/speech/tests/real.sh components/shell/files/usr/lib/wisos/desktop components/shell/files/usr/lib/wisos/desktop-open components/shell/files/usr/bin/wisos-settings components/shell/files/usr/bin/wisos-files components/shell/files/usr/bin/wisos-program components/shell/tests/load.sh components/engine/build.sh components/engine/build-qt.sh components/desktop/files/usr/bin/wisos-terminal components/desktop/files/usr/share/wisos/terminal/bashrc components/shell/files/usr/bin/wisos-activity components/shell/files/usr/lib/wisos/shell-light components/shell/quickshell.sh components/wayfire/tests/probe.sh components/updates/files/usr/lib/wisos/starter-disk components/updates/tests/next_debian.sh tests/data_cost.sh components/board/install.sh components/board/tests/arm64.sh image/both.sh components/portable/files/usr/lib/wisos/starter-choice components/repair/files/usr/lib/wisos/fit-kernels components/repair/tests/repair.sh components/disk-password/files/etc/initramfs-tools/hooks/wisos-owner components/data/files/usr/lib/wisos/metered tests/reconnect/probe.sh components/installer/files/usr/lib/wisos/stick components/installer/files/usr/bin/wisos-install image/preview.sh components/desktop/themes.sh packaging/packages.sh packaging/sign-updates.sh packaging/tests/signed_source.sh components/windows/winpodx.sh components/windows/umu.sh components/windows/freerdp.sh components/windows/tests/winpodx/slice.sh components/windows/tests/winpodx/image_parts.sh components/windows/tests/proton/slice.sh components/linux-programs/tests/distros/foundation.sh components/linux-programs/tests/distros/bridge.sh components/linux-programs/tests/distros/wis.sh components/linux-programs/tests/distros/steam.sh image/docker/publish.sh image/docker/pack_test.sh tests/packages_test.sh image/build.sh image/assemble.sh image/build-in-container.sh
    image/hooks/normal/0500-wisos.hook.chroot tests/boot/guest/install.sh tests/boot/guest/portable.sh
    components/system/files/usr/lib/wisos/selftest components/android/files/usr/lib/wisos/android-setup
    components/android/files/usr/lib/wisos/android-share
    components/android/files/usr/bin/wisos-android
    components/system/files/usr/bin/wisos-pc
    components/updates/files/usr/lib/wisos/snapshot
    components/files-history/files/usr/lib/wisos/earlier-versions components/files-history/tests/real_disk.sh components/browser/tests/start_page.sh components/portable/tests/layout.sh components/desktop/tests/start_screen.sh components/android/tests/share_mounts.sh
    components/desktop/files/usr/bin/wisos-style)
# Without this, a moved script would only be noticed on GitHub.
for script in "${scripts[@]}"; do
    if [[ ! -f $script ]]; then echo "FAIL  no such script: $script"; exit 1; fi
done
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
    done < <(find components -name '*.qml' \( -path '*/plasmoids/*' -o -path '*/kwin/*' -o -path '*/windows-mode/*' \))
else
    echo "note: qmlformat is not installed; it will still run on GitHub"
fi
# Qt reads less of JavaScript than a browser. One such sign once kept the whole desktop
# from starting, and only the long test on GitHub noticed.
# shellcheck disable=SC2016 # The shell that runs it fills these in.
read_all='status=0; for one in components/shell/files/usr/share/wisos/shell/*.{qml,js}; do "$0" --only-bytecode -o /tmp/wisos-read "$one" || { echo "in $one"; status=1; }; done; exit $status'
if [[ -x /usr/lib/qt6/libexec/qmlcachegen ]]; then
    start qt-reads-it bash -c "$read_all" /usr/lib/qt6/libexec/qmlcachegen
elif flatpak info org.kde.Platform//6.9 >/dev/null 2>&1; then
    start qt-reads-it flatpak run --filesystem="$PWD:ro" --cwd="$PWD" --command=bash org.kde.Platform//6.9 -c "$read_all" /usr/lib/libexec/qmlcachegen
else
    echo "note: qmlcachegen is not installed; it will still run on GitHub"
fi
if command -v cargo >/dev/null; then
    export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/wisos-engine}"
    # The same code without the last step that makes it small: seconds instead of a minute.
    # The image and the tests on a real desktop get the small one.
    export CARGO_PROFILE_RELEASE_LTO=off CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
    start engine bash -c 'cd components/engine && cargo test --quiet --offline --locked && if cargo clippy --version >/dev/null 2>&1; then cargo clippy --quiet --offline --locked -- -D warnings; fi'
fi
for test in tests/test_*.py components/*/tests/test_*.py packaging/tests/test_*.py; do
    name="$(basename "$test" .py)"
    if [[ $name == test_boot_harness || $name == test_windows_app ]]; then
        # Slow cases that share nothing (own virtual PC, own folder): side by side.
        while read -r case; do
            start "$name.$case" python3 "$test" -k "*.$case"
        done < <(grep -oP '^    def \Ktest_\w+' "$test")
    else
        start "$name" python3 "$test"
    fi
done

# A program without this mark works in the image, but not in the quick tests.
plain="$(find components/*/files/usr/bin components/*/files/usr/lib/wisos -maxdepth 1 -type f ! -perm -u+x)"

status=0
if [[ -n "$plain" ]]; then echo "FAIL  not marked as a program: $plain"; status=1; fi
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
