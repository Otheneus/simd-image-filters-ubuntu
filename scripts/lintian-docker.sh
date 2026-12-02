#!/bin/bash
# lintian (all tags incl. pedantic/experimental) on the source and binary packages of one arch.
set -euo pipefail
arch=$1 suite=${2:-noble}
state=${STATE:-$HOME/build/sif-deb}
docker run --rm -v "$state/out/$arch:/w:ro" "sif-pkg:$suite" bash -c \
  'cd /w && lintian --display-info --display-experimental --pedantic --show-overrides --tag-display-limit 0 *.dsc *.deb'
