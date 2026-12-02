#!/bin/bash
# Host-side driver (WSL): run scripts/build.sh for one arch inside the sif-pkg container.
#   scripts/sbuild-docker.sh <arch> [suite]      UPSTREAM=<git dir or URL>
set -euo pipefail
arch=$1 suite=${2:-noble}
here=$(cd "$(dirname "$0")/.." && pwd)
state=${STATE:-$HOME/build/sif-deb}
upstream=${UPSTREAM:-https://github.com/Otheneus/simd-image-filters.git}
mkdir -p "$state/cache" "$state/out"
vol=()
[ -d "$upstream" ] && { vol=(-v "$upstream:/work/upstream:ro"); upstream=/work/upstream; }
docker run --rm --privileged \
  -v "$state/cache:/home/builder/.cache" -v "$here:/work/pkg:ro" -v "$state/out:/work/out" "${vol[@]}" \
  -e SBUILD_EXTRA="${SBUILD_EXTRA:-}" \
  "sif-pkg:$suite" bash /work/pkg/scripts/build.sh "$upstream" "$arch" "$suite"
