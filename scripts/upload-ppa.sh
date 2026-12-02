#!/bin/bash
# Build the signed source upload and send it to the Launchpad PPA (Launchpad then builds
# amd64 + arm64 itself). Run from a terminal: gpg asks for the key passphrase.
#   scripts/upload-ppa.sh <gpg-fingerprint> [ppa:otheneus/sif]
set -euo pipefail
key=$1 ppa=${2:-ppa:otheneus/sif}
here=$(cd "$(dirname "$0")/.." && pwd)
work=${STATE:-$HOME/build/sif-deb}/ppa
rm -rf "$work" && mkdir -p "$work"
docker run --rm -it -e KEY="$key" -e PPA="$ppa" \
  -v "$here:/work/pkg:ro" -v "$work:/work/ppa" -v "$HOME/.gnupg:/home/builder/.gnupg" \
  sif-pkg:noble bash -euc '
    pkg=simd-image-filters
    ver=$(dpkg-parsechangelog -l /work/pkg/debian/changelog -S Version); upver=${ver%-*}
    cd /work/ppa
    git clone -q --bare https://github.com/Otheneus/simd-image-filters.git up.git
    git -C up.git archive --prefix="$pkg-$upver/" "v$upver" | gzip -n -9 > "${pkg}_$upver.orig.tar.gz"
    tar xzf "${pkg}_$upver.orig.tar.gz" && cp -r /work/pkg/debian "$pkg-$upver/"
    find "$pkg-$upver/debian" -type f -exec chmod 644 {} + && chmod 755 "$pkg-$upver/debian/rules"
    (cd "$pkg-$upver" && dpkg-buildpackage -S -sa -d -us -uc)
    export GPG_TTY=$(tty)
    debsign -k"$KEY" -p"gpg --pinentry-mode loopback" "${pkg}_${ver}_source.changes"
    dput "$PPA" "${pkg}_${ver}_source.changes"'
