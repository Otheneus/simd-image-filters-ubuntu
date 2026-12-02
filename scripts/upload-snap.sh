#!/bin/bash
# Register the snap name and upload the CI-built snaps to the Snap Store (stable).
# Interactive: snapcraft asks for your Ubuntu One login. Credentials live only inside the
# throw-away container (/tmp), never on disk.
#   scripts/upload-snap.sh <dir-with-.snap-files> [channel]
set -euo pipefail
dir=$(cd "$1" && pwd) channel=${2:-stable}
docker run --rm -it -v "$dir:/snaps:ro" -e CHANNEL="$channel" --entrypoint bash \
  ghcr.io/canonical/snapcraft:8_core24 -euc '
    snapcraft export-login --snaps=sif-bench --acls=package_access,package_push,package_update,package_release,package_register /tmp/creds
    export SNAPCRAFT_STORE_CREDENTIALS=$(cat /tmp/creds)
    snapcraft register --yes sif-bench || true   # already registered on a re-run
    for s in /snaps/*.snap; do snapcraft upload --release="$CHANNEL" "$s"; done
    snapcraft status sif-bench'
