#!/bin/bash
# Packs a small fake ISO, takes it out again and compares. Uploads nothing.
set -euo pipefail
publish="$(cd "$(dirname "$0")/.." && pwd)/os/docker/publish.sh"
work="$(mktemp -d)"
name="wistos-packtest-$$"
trap 'docker rm "$name" >/dev/null 2>&1 || true; rm -rf "$work"' EXIT

head -c 3000000 /dev/urandom >"$work/wistos-amd64.iso"
(cd "$work" && sha256sum wistos-amd64.iso >SHA256SUMS)
PUSH=no "$publish" "$work" "$name" one two
docker create --name "$name" "$name:two" >/dev/null
docker cp "$name:/wistos-amd64.iso" "$work/copy.iso"
cmp "$work/copy.iso" "$work/wistos-amd64.iso"

echo damaged >"$work/wistos-amd64.iso"
if PUSH=no "$publish" "$work" "$name" bad; then echo "A damaged ISO was accepted" >&2; exit 1; fi
echo "Docker packing works"
