#!/bin/bash
# Build the same source twice in sbuild with a different build path and parallelism,
# then compare the .deb checksums (diffoscope on any mismatch).
#   scripts/repro-check.sh <arch>
set -euo pipefail
arch=$1
state=${STATE:-$HOME/build/sif-deb}
here=$(cd "$(dirname "$0")" && pwd)
bash "$here/sbuild-docker.sh" "$arch" > "$state/repro-a.log" 2>&1
rm -rf "$state/repro-a" && cp -r "$state/out/$arch" "$state/repro-a"
SBUILD_EXTRA="--build-path=/build/a/much/longer/build/path --debbuildopts=-J1" \
  bash "$here/sbuild-docker.sh" "$arch" > "$state/repro-b.log" 2>&1
fail=0
for b in "$state"/out/"$arch"/*.deb; do
  a="$state/repro-a/$(basename "$b")"
  if cmp -s "$a" "$b"; then echo "identical  $(sha256sum "$b" | cut -c1-16)  $(basename "$b")"
  else echo "DIFFERENT  $(basename "$b")"; fail=1
       docker run --rm -v "$state:/s:ro" sif-pkg:noble diffoscope --text - "/s/repro-a/$(basename "$b")" "/s/out/$arch/$(basename "$b")" | head -60 || true
  fi
done
exit $fail
