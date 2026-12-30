#!/bin/bash
# Puts the files of all features together, as they lie in an installed WisOs.
# Usage: assemble.sh TARGET_FOLDER
# Two features must never bring the same file: which one wins would be chance.
set -euo pipefail
src="$(cd "$(dirname "$0")/.." && pwd)"
target="$(mkdir -p "$1" && cd "$1" && pwd)"
twice="$(cd "$src/components" && for one in */files; do (cd "$one" && find . -type f); done | sort | uniq -d)"
if [[ -n "$twice" ]]; then echo "In more than one feature: $twice" >&2; exit 1; fi
for one in "$src"/components/*/files; do cp -a "$one/." "$target/"; done
