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
docs="$target/usr/share/doc/wistos-themes"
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
    echo "https://github.com/vinceliuice/$1 commit $2, changed by WistOS (see os/themes.sh)" >"$docs/$1/SOURCE"
}

fetch Fluent-icon-theme c8a244f571ef8fb47812bdc9dbce76546cedce69
fetch WhiteSur-icon-theme 73d8040da51a9ed74e47c7366e7e9ff437601a5c
fetch Fluent-kde 44794f29c89de994b0179aebabd2f5776c90d236
fetch WhiteSur-kde cf4df59ce91004f7ea39358b1b8ff917d5c329f7

bash "$work/Fluent-icon-theme/install.sh" --dest "$icons" yellow
bash "$work/WhiteSur-icon-theme/install.sh" --dest "$icons" --kde-plasma

# WhiteSur's app icons imitate Apple's own apps closely, so use Fluent's.
rm -rf "$icons/WhiteSur/apps/scalable"
sed -i 's/^Inherits=.*/Inherits=Fluent-yellow-light,breeze,hicolor/' "$icons"/WhiteSur*/index.theme
logos=(-iname '*start-here*' -o -iname '*distributor-logo*' -o -iname '*apple*' -o -iname '*microsoft*'
    -o -iname '*windows*' -o -iname '*finder*')
find "$icons" \( -type f -o -type l \) \( "${logos[@]}" \) -not -path '*/mimetypes/*' -not -path '*/mimes/*' -delete
# Links can point at other links, so repeat until none are broken.
while [[ -n "$(find "$icons" -xtype l -print -quit)" ]]; do find "$icons" -xtype l -delete; done
find "$icons" -name icon-theme.cache -delete

cp -r "$work/Fluent-kde/aurorae/Fluent-light" "$work/Fluent-kde/aurorae/Fluent-round-light-solid" "$windows/"
mkdir -p "$windows/WhiteSur"
cp -r "$work/WhiteSur-kde/aurorae/main/WhiteSur/." "$work/WhiteSur-kde/aurorae/common/assets/." "$windows/WhiteSur/"
cp "$work/WhiteSur-kde/aurorae/main/WhiteSurrc" "$work/WhiteSur-kde/aurorae/metadata.json" "$windows/WhiteSur/"
cp -r "$work/WhiteSur-kde/plasma/desktoptheme/WhiteSur" "$panels/"
cp -r "$work/WhiteSur-kde/plasma/desktoptheme/icons" "$panels/WhiteSur/"

# Fail early if a source changed shape.
for file in "$icons/Fluent-yellow-light/index.theme" "$icons/WhiteSur-light/index.theme" \
    "$windows/Fluent-light/decoration.svg" "$windows/Fluent-round-light-solid/decoration.svg" \
    "$windows/WhiteSur/decoration.svg" "$windows/WhiteSur/close.svg" "$panels/WhiteSur/metadata.json"; do
    [[ -s "$file" ]] || { echo "Missing theme file: $file" >&2; ls "$(dirname "$file")" >&2 || true; exit 1; }
done
du -sh "$icons" "$windows" "$panels"
