#!/bin/bash
# Build the source package and the binary packages in a clean sbuild (unshare-mode) chroot.
# Runs inside the sif-pkg container (see tools/Dockerfile); output goes to /work/out/<arch>.
#   scripts/build.sh <upstream-git-dir-or-url> <arch> [suite]
set -euo pipefail
upstream=$1 arch=$2 suite=${3:-noble}
pkg=simd-image-filters
ver=$(dpkg-parsechangelog -l /work/pkg/debian/changelog -S Version)
upver=${ver%-*}
out=/work/out/$arch
rm -rf "$out" && mkdir -p "$out" && cd "$out"

# Upstream tarball: a deterministic `git archive` of the release tag.
git -c safe.directory="*" clone -q --bare "$upstream" upstream.git
git -C upstream.git archive --prefix="$pkg-$upver/" "v$upver" | gzip -n -9 > "${pkg}_$upver.orig.tar.gz"
rm -rf upstream.git

tar xzf "${pkg}_$upver.orig.tar.gz"
cp -r /work/pkg/debian "$pkg-$upver/"
find "$pkg-$upver/debian" -type f -exec chmod 644 {} +
chmod 755 "$pkg-$upver/debian/rules" "$pkg-$upver"/debian/tests/[a-z]*-*
(cd "$pkg-$upver" && dpkg-source -b .)

sbuild --chroot-mode=unshare --dist="$suite" --arch="$arch" --no-run-lintian \
       --no-run-autopkgtest --nolog --build-dir="$out" \
       ${SBUILD_EXTRA:-} "${pkg}_$ver.dsc" 2>&1 | tee build.log
