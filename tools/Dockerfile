# Build host for the packaging work: sbuild (unshare mode, no schroot/root needed),
# mmdebstrap for the chroot tarballs, lintian, autopkgtest and qemu-user-static for arm64.
ARG RELEASE=24.04
FROM ubuntu:${RELEASE}
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      sbuild mmdebstrap uidmap devscripts debhelper dpkg-dev lintian autopkgtest \
      qemu-user-static binfmt-support arch-test zstd git ca-certificates curl \
      quilt diffoscope-minimal python3-debian gnupg dput \
 && rm -rf /var/lib/apt/lists/*
RUN userdel -r ubuntu 2>/dev/null || true; useradd -m -u 1000 -s /bin/bash builder \
 && echo 'builder:100000:65536' > /etc/subuid && echo 'builder:100000:65536' > /etc/subgid
USER builder
WORKDIR /work
