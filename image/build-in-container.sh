#!/bin/bash
# Builds the ISO in a throwaway Debian 13 container. Output goes to out/.
# Needs Docker, about 15 GB of free disk and a fast connection.
# --privileged is required because the build mounts filesystems.
set -euo pipefail
SRC="$(cd "$(dirname "$0")/.." && pwd)"
# "main" builds the release itself; every other branch a trial of it, which counts as older.
VERSION="$("$SRC/image/release.py" version)"
if [[ "${GITHUB_REF:-}" != refs/heads/main ]]; then VERSION+="-dev+$(git -C "$SRC" rev-parse --short HEAD)"; fi
VERSION="${WISOS_VERSION:-$VERSION}"
EPOCH="$(git -C "$SRC" log -1 --format=%ct)"
MIN_FREE_GB="${MIN_FREE_GB:-15}"

free_gb=$(($(df --output=avail -k "$SRC" | tail -1) / 1024 / 1024))
if ((free_gb < MIN_FREE_GB)); then
    echo "Only ${free_gb} GB free; the build needs about ${MIN_FREE_GB} GB." >&2
    exit 1
fi

mkdir -p "$SRC/out"
docker run --rm --privileged \
    -e WISOS_VERSION="$VERSION" -e SOURCE_DATE_EPOCH="$EPOCH" -e OUT=/out \
    -v "$SRC:/src:ro" -v "$SRC/out:/out" -v /build \
    debian:trixie /src/image/build.sh
