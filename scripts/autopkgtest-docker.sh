#!/bin/bash
# Run the autopkgtest suite against the built .debs in a fresh Ubuntu container of the
# target architecture (arm64 runs under qemu-user binfmt). The container is the testbed.
#   scripts/autopkgtest-docker.sh <arch> [suite-version]
set -euo pipefail
arch=$1 ver=${2:-24.04}
state=${STATE:-$HOME/build/sif-deb}
out=$state/out/$arch
docker run --rm --platform "linux/$arch" -v "$out:/out:ro" -v "$state/aptcache-$arch:/var/cache/apt/archives" \
  "ubuntu:$ver" bash -c '
    set -e
    apt-get -qq update && apt-get -qq install -y --no-install-recommends autopkgtest dpkg-dev >/dev/null
    cp -r /out /tmp/pkg && cd /tmp/pkg
    autopkgtest --summary-file=/tmp/summary ./*.dsc ./*.deb -- null || rc=$?
    echo "=== autopkgtest summary ($(dpkg --print-architecture))"; cat /tmp/summary
    # 2 = at least one test skipped (baseline-cpu is amd64-only); that is not a failure
    [ "${rc:-0}" = 2 ] && rc=0
    exit ${rc:-0}'
