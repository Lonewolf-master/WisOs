#!/bin/bash
# Makes Debian packages of WisOs' own parts, so an installed WisOs can update them.
# Usage: packages.sh OUTPUT_FOLDER VERSION PART...
#   system   our programs, settings, WinPodX, umu and Wistoria
#   engine   our programs in Rust and C++, for the kind of processor this runs on
#   speech   the engine that understands speech (whisper.cpp), for the same kind of processor
#   themes   icons and window looks: large, so with a number of their own
#   source   where updates come from, and the public key that proves them.
#            Needs WISOS_KEY, a file with the public key. Not in the image yet.
# Files of the installer are left out: Debian's packages own some of them, and
# an installed WisOs does not need them.
set -euo pipefail
src="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mkdir -p "$1" && cd "$1" && pwd)"
version="$2"
shift 2
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# 0.1.0-dev+abc1234 becomes 0.1.0~dev1735567890: later always counts as newer,
# and the finished 0.1.0 is newer than every trial version of it.
number="$version"
if [[ "$version" == *-dev* ]]; then number="${version%%-*}~dev${SOURCE_DATE_EPOCH:?needed for a trial version}"; fi

kind=all
pack() { # name number description [more control lines]
    local root="$work/$1"
    mkdir -p "$root/DEBIAN"
    {
        printf 'Package: %s\nVersion: %s\nArchitecture: %s\nMaintainer: WisOs <build@wisos.invalid>\n' "$1" "$2" "$kind"
        printf 'Section: misc\nPriority: optional\n'
        if [[ -n "${4:-}" ]]; then printf '%s\n' "$4"; fi
        printf 'Description: %s\n' "$3"
    } >"$root/DEBIAN/control"
    # Settings the user changed are kept when an update brings new ones.
    if [[ -d "$root/etc" ]]; then
        (cd "$root" && find etc -type f ! -path etc/wisos-release -printf '/%p\n' | sort) >"$root/DEBIAN/conffiles"
    fi
    chmod -R u=rwX,go=rX "$root"
    dpkg-deb --root-owner-group --build "$root" "$out/$1_$2_$kind.deb"
}

engine() {
    "$src/components/engine/build.sh" "$work/wisos-engine"
    "$src/components/engine/build-qt.sh" "$work/wisos-engine"
    local kind
    kind="$(dpkg --print-architecture)"
    pack wisos-engine "$number" "The compiled parts of WisOs, in Rust and C++" "Depends: libc6, libgcc-s1, libstdc++6, libqt6qml6, libqt6quick6, libqt6dbus6, libcrypt1, libwayland-client0, libkf6kiowidgets6, libkf6jobwidgets6, libkf6configcore6, libkf6coreaddons6, accountsservice"
}

system() {
    local root="$work/wisos-system" recommends
    mkdir -p "$root"
    "$src/image/assemble.sh" "$root"
    rm -r "$root/etc/calamares" "$root/usr/share/applications/calamares-install-debian.desktop" \
        "$root/etc/systemd/system/wisos-installer-features.service"
    "$src/components/windows/winpodx.sh" "$root"
    "$src/components/windows/umu.sh" "$root"
    "$src/components/browser/pack-wistoria" "$root"
    install -D -m 0755 "$src/components/hwcheck/wisos-hwcheck" "$root/usr/bin/wisos-hwcheck"
    install -D -m 0644 "$src/components/hwcheck/features.json" "$root/usr/share/wisos/features.json"
    install -D -m 0644 -t "$root/usr/share/doc/wisos" "$src"/docs/guides/*.md
    echo "WisOs $version" >"$root/etc/wisos-release"
    chmod 0755 "$root"/usr/bin/* "$root"/usr/lib/wisos/* "$root"/usr/local/bin/*
    # Recommended, not required: a program that a later WisOs needs arrives with
    # the update, and the user may still remove what they do not want.
    recommends="$(grep -hvE '^(#|$)' "$src"/platform/common/package-lists/*.list.chroot | grep -vE '^(live-|calamares)' | sort | paste -sd, | sed 's/,/, /g')"
    pack wisos-system "$number" "The parts of WisOs that are its own" "Depends: python3
Recommends: wisos-themes, wisos-engine, wisos-speech, $recommends"
}

speech() {
    "$src/components/speech/whisper.sh" "$work/wisos-speech"
    local kind
    kind="$(dpkg --print-architecture)"
    pack wisos-speech "$number" "Understands speech, without the internet (whisper.cpp)" "Depends: libc6, libgcc-s1, libstdc++6, curl, pipewire-bin"
}

themes() {
    "$src/components/desktop/themes.sh" "$work/wisos-themes"
    pack wisos-themes "$(cut -d' ' -f1 "$src/components/desktop/themes-version")" "Icons and window looks of WisOs"
}

update_source() {
    install -D -m 0644 "${WISOS_KEY:?the file with the public key}" "$work/wisos-source/usr/share/keyrings/wisos.gpg"
    mkdir -p "$work/wisos-source/etc/apt/sources.list.d"
    printf 'Types: deb\nURIs: %s\nSuites: ./\nSigned-By: /usr/share/keyrings/wisos.gpg\n' \
        "${WISOS_SOURCE:?the address of the updates}" >"$work/wisos-source/etc/apt/sources.list.d/wisos.sources"
    pack wisos-source "$number" "Where WisOs gets its updates, and the key that proves them"
}

for part in "$@"; do
    case "$part" in
        system | engine | speech | themes) "$part" ;;
        source) update_source ;;
        *) echo "Unknown part: $part" >&2; exit 2 ;;
    esac
done
