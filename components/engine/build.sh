#!/bin/bash
# Compiles the parts of WisOs that are written in Rust into TARGET, for this kind of processor.
# Usage: build.sh TARGET_FOLDER     Needs rustc and cargo (Debian's own are enough); no network.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
target="$(mkdir -p "$1" && cd "$1" && pwd)"
work="${CARGO_TARGET_DIR:-$(mktemp -d)}"
if [[ -z "${CARGO_TARGET_DIR:-}" ]]; then trap 'rm -rf "$work"' EXIT; fi
CARGO_TARGET_DIR="$work" cargo build --quiet --release --locked --offline --manifest-path "$here/Cargo.toml"
install -D -m 0755 -t "$target/usr/lib/wisos" "$work"/release/shell-{alarm,tasks,choices,desk,files,keys,language,media,notes,programs,quick,text,wall,print,drives,rights,links,updates,speech,dates,news,pack,devices}
