# simd-image-filters-ubuntu

Ubuntu packaging for [simd-image-filters](https://github.com/Otheneus/simd-image-filters),
a C++17 / AVX2 / OpenMP image-filter library (Gaussian blur, Sobel, bilinear resize).

[![package](https://github.com/Otheneus/simd-image-filters-ubuntu/actions/workflows/package.yml/badge.svg)](https://github.com/Otheneus/simd-image-filters-ubuntu/actions/workflows/package.yml)

| Binary package | Contents |
|---|---|
| `libsif1` | `libsif.so.1` (SONAME 1, symbols file, `Multi-Arch: same`) |
| `libsif-dev` | headers, `sif::sif` CMake package config, `sif.pc` |
| `sif-bench` | command-line benchmark + man page (also shipped as a snap) |

Upstream source is the `v1.0.0` tag of the library; everything distro-specific lives in
`debian/` and in six DEP-3 quilt patches. The snap applies the **same** patches, so the
PPA and the Snap Store ship identical code.

## Results

Target: Ubuntu 24.04 LTS (noble). All builds in clean `sbuild` chroots (unshare mode,
created with `mmdebstrap`); arm64 built natively under qemu-user locally and on native
arm64 runners in CI.

| | amd64 | arm64 |
|---|---|---|
| sbuild | ✔ successful (16 s) | ✔ successful (284 s, qemu) |
| upstream tests at build time (`dh_auto_test`) | 47/47 | 47/47 |
| upstream GoogleTest cases vs installed lib | 36 pass, 11 skip (CUDA) | 17 pass, 30 skip (AVX2 + CUDA, not on this arch) |
| lintian errors / warnings | 0 / 0 | 0 / 0 |
| lintian info / pedantic / experimental | 0 / 0 / 0 (2 documented overrides) | same |
| symbols file | 40 symbols, identical on both arches | same file |
| autopkgtest | 4/4 PASS | 3/3 PASS (`baseline-cpu` is amd64-only) |
| installed size `libsif1` / `libsif-dev` / `sif-bench` | 80 / 36 / 72 KiB | 83 / 36 / 80 KiB |
| `.deb` size (all three) | 58 KB | 49 KB |
| snap (`sif-bench`, core24, strict) | built + installed + run in CI, 186 KiB artifact | 162 KiB artifact |

Reproducibility: amd64 built twice in sbuild with a different build path
(`--build-path=/build/a/much/longer/build/path`) and `-J1` vs. parallel: all three `.deb`s
are bit-identical (`results/repro-amd64.txt`). The first attempt was not — see issue 11.

### Packaging issues found and fixed (11)

| # | Issue | Found by | Fix |
|---|---|---|---|
| 1 | No `install()` rules, no multiarch libdir → all three binary packages empty | sbuild (`dh_install: missing files`) | patch 0001: GNUInstallDirs, SONAME `libsif.so.1`, `sifConfig.cmake`, `sif.pc` |
| 2 | arm64 FTBFS: `-mavx2 -mfma` passed to every compiler | sbuild arm64 | patch 0003: AVX2 TU only on x86 |
| 3 | arm64 FTBFS: `__builtin_cpu_init/_supports` are x86-only | sbuild arm64 | patch 0003: guarded runtime detection |
| 4 | Dropping `avx2.cpp` on arm64 would remove 6 exported symbols → per-arch ABI | symbols file | patch 0003: ABI-identical stub, one symbols file for all arches |
| 5 | 4 internal symbols exported (`thread_local` buffers in `sif::detail::workspace` + guards) | `nm -D` while writing the symbols file | patch 0002: hidden visibility for `sif::detail` (44 → 40 exports) |
| 6 | Exported CMake target required `OpenMP::OpenMP_CXX` → `find_package(sif)` broke downstream | autopkgtest `cmake-consumer` | patch 0006: OpenMP linked `PRIVATE` |
| 7 | `sif-bench` wrote into the CWD and on failure still printed "wrote …" and exited 0 (breaks under strict snap confinement) | manual test in read-only dir | patch 0004 |
| 8 | `no-symbols-control-file` (lintian I) | lintian | `debian/libsif1.symbols` |
| 9 | `upstream-metadata-file-is-missing` (lintian X) | lintian | `debian/upstream/metadata` |
| 10 | `maintainer-manual-page` (lintian P) | lintian | patch 0005: man page installed by upstream CMake |
| 11 | `sif-bench` not reproducible: CMake strips the build-tree RPATH at install but leaves it as NUL padding in `.dynstr`, so the binary depended on the build path | double sbuild + diffoscope | `-DCMAKE_BUILD_RPATH_USE_ORIGIN=ON` in `debian/rules` |

Issues 2–6 are the dependency/symbol problems. Two experimental watch-file tags are
overridden with a reason (`debian/source/lintian-overrides`): GitHub tag archives need
`filenamemangle`, and upstream does not sign its tags.

One risk checked and ruled out: noble builds with `-flto=auto`, and mixing an `-mavx2`
translation unit into a baseline library can leak AVX2 instructions into code that runs
on every CPU. The `baseline-cpu` autopkgtest runs `sif-bench` on an emulated Nehalem
(`qemu-x86_64 -cpu Nehalem`, which does trap AVX2: a raw `vfmadd` test gets SIGILL): it
falls back to plain C++ and runs cleanly; on an emulated Haswell it picks AVX2.

## autopkgtest suite (`debian/tests`)

| Test | What it checks |
|---|---|
| `unit-tests` | upstream's GoogleTest suite rebuilt against the **installed** headers + `libsif.so.1` via `pkg-config` |
| `cmake-consumer` | a fresh CMake project does `find_package(sif 1.0 CONFIG REQUIRED)` and links `sif::sif` |
| `bench-smoke` | CLI runs, writes reports only when asked, fails on an unwritable path |
| `baseline-cpu` (amd64) | no SIGILL on a pre-AVX2 CPU, AVX2 picked on Haswell |

## Reproduce

Everything runs in Docker (WSL2 works); no root on the host.

```sh
docker build -t sif-pkg:noble tools/
# one-time: arm64 emulation (Ubuntu's own qemu-user-static, registered with the F flag)
docker run --rm --privileged --user root sif-pkg:noble sh -c \
  'mount -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc; cat /usr/lib/binfmt.d/qemu-aarch64.conf > /proc/sys/fs/binfmt_misc/register'
for a in amd64 arm64; do
  docker run --rm --privileged -v ~/build/sif-deb/cache:/home/builder/.cache -v $PWD/scripts:/s:ro \
    sif-pkg:noble sh /s/mkchroot.sh noble $a       # mmdebstrap chroot tarball
  scripts/sbuild-docker.sh $a                      # source package + sbuild
  scripts/lintian-docker.sh $a
  scripts/autopkgtest-docker.sh $a                 # fresh ubuntu:24.04 container as testbed
done
```

CI (`.github/workflows/package.yml`) does the same on `ubuntu-24.04` and
`ubuntu-24.04-arm`, fails on any lintian E/W, and builds + installs the snap on both.

## Published

| Where | Install | Status |
|---|---|---|
| Launchpad PPA [`ppa:otheneus/sif`](https://launchpad.net/~otheneus/+archive/ubuntu/sif) | `sudo add-apt-repository ppa:otheneus/sif && sudo apt install sif-bench libsif-dev` | noble: **amd64 + arm64 built by Launchpad** (47/47 upstream tests pass on both builders; [amd64](https://launchpad.net/~otheneus/+archive/ubuntu/sif/+build/34061608) 2 min 48 s, [arm64](https://launchpad.net/~otheneus/+archive/ubuntu/sif/+build/34061609) 6 min 10 s). Install with `add-apt-repository` + `apt install` tested in clean ubuntu:24.04 containers on amd64 and arm64 |
| Snap Store [`sif-bench`](https://snapcraft.io/sif-bench) | `sudo snap install sif-bench` | rev 1 (amd64) + rev 2 (arm64) on `stable`; public once the Store's manual name review is done |

How it was published (reusable for the next version):

```sh
# signed source upload (debsign asks for the GPG passphrase), Launchpad builds the binaries
scripts/upload-ppa.sh <gpg-fingerprint> ppa:otheneus/sif
# snapcraft login (Ubuntu One) inside a throw-away container, then upload the CI-built snaps
scripts/upload-snap.sh <dir-with-.snap-files>
```

The GPG key used for the PPA is sign-only; Launchpad validates such keys by asking for a
clear-signed challenge instead of an encrypted email.

## Layout

```
debian/            control, rules, symbols, patches/ (DEP-3), tests/ (autopkgtest), watch, upstream/
snap/              snapcraft.yaml (core24, strict, amd64 + arm64)
scripts/           mkchroot.sh, build.sh, sbuild-docker.sh, lintian-docker.sh, autopkgtest-docker.sh
tools/Dockerfile   build host: sbuild, mmdebstrap, lintian, autopkgtest, qemu-user-static
results/           logs and measurements from the runs above
```
