#!/bin/sh
# Create the sbuild unshare-mode chroot tarball for one Ubuntu suite/arch.
#   scripts/mkchroot.sh noble amd64|arm64
set -eu
suite=$1 arch=$2
case $arch in
  amd64|i386) mirror=http://archive.ubuntu.com/ubuntu ;;
  *)          mirror=http://ports.ubuntu.com/ubuntu-ports ;;
esac
mkdir -p ~/.cache/sbuild
mmdebstrap --variant=buildd --arch="$arch" --include=ca-certificates \
  "$suite" ~/.cache/sbuild/"$suite-$arch".tar.zst \
  "deb $mirror $suite main universe" \
  "deb $mirror $suite-updates main universe" \
  "deb $mirror $suite-security main universe"
