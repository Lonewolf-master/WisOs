#!/bin/bash
# Packs a tested ISO into a Docker image and pushes it.
# Usage: publish.sh FOLDER IMAGE TAG...     FOLDER holds the ISO and SHA256SUMS.
# Set PUSH=no to pack without uploading. Log in to Docker before pushing.
set -euo pipefail
if (($# < 3)); then echo "Use: publish.sh FOLDER IMAGE TAG..." >&2; exit 2; fi
here="$(cd "$(dirname "$0")" && pwd)"
folder="$1" image="$2"
shift 2
(cd "$folder" && sha256sum -c SHA256SUMS)

names=()
for tag in "$@"; do names+=(-t "$image:$tag"); done
# What the image says about itself ("docker inspect").
about=(--label "org.opencontainers.image.title=WisOs" --label "org.opencontainers.image.version=${VERSION:-trial}"
    --label "org.opencontainers.image.description=${ABOUT:-A trial of WisOs}" --label "org.opencontainers.image.revision=${GITHUB_SHA:-unknown}")
docker build -f "$here/Dockerfile" "${about[@]}" "${names[@]}" "$folder"
if [[ "${PUSH:-yes}" == no ]]; then exit 0; fi
for tag in "$@"; do docker push "$image:$tag"; done
