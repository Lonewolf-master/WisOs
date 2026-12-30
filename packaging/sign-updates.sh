#!/bin/bash
# Turns a folder of packages into a signed source of updates.
# Usage: sign-updates.sh FOLDER KEY     KEY is a fingerprint, ending in "!" to
# use exactly that key. Needs apt-utils and gpg with the secret key.
set -euo pipefail
cd "$1"
release="$(mktemp)"  # outside, or the list would list itself
trap 'rm -f "$release"' EXIT
rm -f Packages Packages.gz Release InRelease
apt-ftparchive packages . >Packages
gzip -kn9 Packages
apt-ftparchive -o APT::FTPArchive::Release::Origin=WisOs -o APT::FTPArchive::Release::Label=WisOs \
    -o APT::FTPArchive::Release::Codename=trixie release . >"$release"
install -m 0644 "$release" Release
gpg --batch --yes --local-user "$2" --clearsign --output InRelease Release
