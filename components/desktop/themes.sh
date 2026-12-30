#!/bin/bash
# Adds free look-alike icons and window buttons to the image.
# Usage: themes.sh TARGET, where TARGET is the image's root folder.
#
# Each source is fetched by its exact commit, which Git checks by itself.
# All are GPL-3.0 works by vinceliuice. They contain no Microsoft or Apple
# files, but some drawings show company logos, so those are removed here.
set -euo pipefail
target="$(mkdir -p "$1" && cd "$1" && pwd)"
icons="$target/usr/share/icons"
windows="$target/usr/share/aurorae/themes"
panels="$target/usr/share/plasma/desktoptheme"
docs="$target/usr/share/doc/wisos-themes"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$icons" "$windows" "$panels" "$docs"

fetch() { # name commit
    local dir="$work/$1"
    git init -q "$dir"
    for try in 1 2 3; do
        if git -C "$dir" fetch -q --depth 1 "https://github.com/vinceliuice/$1" "$2"; then break; fi
        if ((try == 3)); then echo "Could not fetch $1" >&2; return 1; fi
        sleep 5
    done
    git -C "$dir" checkout -q "$2"
    mkdir -p "$docs/$1"
    find "$dir" -maxdepth 1 -type f \( -name 'COPYING*' -o -name 'LICENSE*' -o -name 'AUTHORS*' \) \
        -exec cp -t "$docs/$1" {} +
    echo "https://github.com/vinceliuice/$1 commit $2, changed by WisOs (see components/desktop/themes.sh)" >"$docs/$1/SOURCE"
}

fetch Fluent-icon-theme c8a244f571ef8fb47812bdc9dbce76546cedce69
fetch WhiteSur-icon-theme 73d8040da51a9ed74e47c7366e7e9ff437601a5c
fetch Fluent-kde 44794f29c89de994b0179aebabd2f5776c90d236
fetch WhiteSur-kde cf4df59ce91004f7ea39358b1b8ff917d5c329f7

bash "$work/Fluent-icon-theme/install.sh" --dest "$icons" yellow
bash "$work/WhiteSur-icon-theme/install.sh" --dest "$icons" --kde-plasma

sed -i 's/^Inherits=.*/Inherits=Fluent-yellow-light,breeze,hicolor/' "$icons"/WhiteSur*/index.theme

# The goal is a look people already know, so look-alike drawings stay. Drawings
# of a real Apple or Microsoft logo go, and the next icon set fills the gap.
# Names do not show what is drawn: every folder of both sets was checked by eye
# at the commits above. Check again before changing a commit.

# These two get a plain folder instead of Apple's Finder face and App Store "A".
find "$icons"/WhiteSur*/ -type f \( -name '*folder-templates.svg' -o -name 'folder-templates-symbolic.svg' \) |
    while read -r file; do
        plain="$(dirname "$file")/folder.svg"
        if [[ $file == *-symbolic.svg ]]; then plain="${plain%.svg}-symbolic.svg"; fi
        cp --remove-destination "$plain" "$file"
    done
cp --remove-destination "$icons/WhiteSur/places/scalable/folder.svg" "$icons/WhiteSur/apps/scalable/file-manager.svg"

# Logos drawn only by WhiteSur, under everyday names.
apple=(-name 'software*' -o -name 'gnome-software*' -o -name 'system-software-*' -o -name 'system-file-manager-symbolic*'
    -o -name 'web-browser.svg' -o -name 'safari*' -o -name 'icloud*' -o -name 'org.gnome.Totem*' -o -name 'video-x-generic*'
    -o -name 'preferences-desktop-icons*' -o -name 'computer.svg' -o -name 'video-television.svg')
find "$icons"/WhiteSur*/ \( -type f -o -type l \) \( "${apple[@]}" \) -delete

# Logos in both sets.
logos=(-iname '*start-here*' -o -iname '*distributor-logo*' -o -iname '*apple*' -o -iname '*finder*'
    -o -iname '*microsoft*' -o -iname '*windows*' -o -iname 'ms-*' -o -iname '*.ms-*' -o -iname '*x-ms-*'
    -o -iname '*msword*' -o -iname '*msoutlook*' -o -iname '*msonenote*' -o -iname '*msdos*' -o -iname '*msdownload*'
    -o -iname '*openxmlformats*' -o -iname 'application-table-template*' -o -iname 'application-presentation-template*'
    -o -iname '*wine*' -o -iname '*skype*' -o -iname '*teams*' -o -iname '*onedrive*' -o -iname '*exchange*'
    -o -iname '*-ews*' -o -iname '*msn*' -o -iname 'live.svg' -o -iname 'visual*studio*code*' -o -iname 'copilot*'
    -o -iname '*iexplore*')
find "$icons" \( -type f -o -type l \) \( "${logos[@]}" \) -delete
# Links can point at other links, so repeat until none are broken.
while [[ -n "$(find "$icons" -xtype l -print -quit)" ]]; do find "$icons" -xtype l -delete; done
find "$icons" -name icon-theme.cache -delete

cp -R "$work/Fluent-kde/aurorae/Fluent-light" "$work/Fluent-kde/aurorae/Fluent-round-light-solid" "$windows/"
mkdir -p "$windows/WhiteSur"
cp -R "$work/WhiteSur-kde/aurorae/main/WhiteSur/." "$work/WhiteSur-kde/aurorae/common/assets/." "$windows/WhiteSur/"
cp "$work/WhiteSur-kde/aurorae/main/WhiteSurrc" "$work/WhiteSur-kde/aurorae/metadata.json" "$windows/WhiteSur/"
cp -R "$work/WhiteSur-kde/plasma/desktoptheme/WhiteSur" "$panels/"
cp -R "$work/WhiteSur-kde/plasma/desktoptheme/icons" "$panels/WhiteSur/"

# Fail early if a logo came back or a source changed shape.
for file in WhiteSur/devices/scalable/computer.svg WhiteSur/apps/scalable/softwarecenter.svg \
    WhiteSur/places/scalable/start-here.svg .Fluent-base/scalable/apps/wine.svg; do
    [[ ! -e "$icons/$file" ]] || { echo "Company logo still present: $file" >&2; exit 1; }
done
for file in "$icons/Fluent-yellow-light/index.theme" "$icons/WhiteSur-light/index.theme" \
    "$icons/WhiteSur/apps/scalable/file-manager.svg" "$icons/WhiteSur/apps/scalable/org.kde.dolphin.svg" \
    "$windows/Fluent-light/decoration.svg" "$windows/Fluent-round-light-solid/decoration.svg" \
    "$windows/WhiteSur/decoration.svg" "$windows/WhiteSur/close.svg" "$panels/WhiteSur/metadata.json"; do
    [[ -s "$file" ]] || { echo "Missing theme file: $file" >&2; ls "$(dirname "$file")" >&2 || true; exit 1; }
done
du -sh "$icons" "$windows" "$panels"
