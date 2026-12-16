#!/usr/bin/env bash
#
# build-flutter-pi.sh — build a patched flutter-pi for the Pi, here: a cross
# build on a desktop, a native one on the Pi itself.
#
# flutterpi_tool downloads a prebuilt flutter-pi from upstream's releases. That
# binary corrupts every text field on the device: its JSON parser never decodes
# string escapes, so a newline arriving from the engine becomes a literal
# backslash and an 'n', the encoder escapes that backslash on the way back, and
# each round trip doubles it — until the editing-state buffer is full. The
# caret drifts by one per newline while it happens. See docs/appimage.md
# ("The text-input corruption") and patches/ for the fix.
#
# So we build our own. On a desktop that needs no root: the compiler is clang
# (already required for Flutter's Linux toolchain), the aarch64 assembler and
# linker come from a binutils package unpacked into a scratch directory, and
# the target headers and libraries come from Debian .debs unpacked into a
# sysroot. Building against Debian's own packages rather than the host's is the
# point — the binary then asks for the glibc and SONAMEs Raspberry Pi OS
# actually has.
#
#   tool/appimage/build-flutter-pi.sh            # → build/flutter-pi-patched/pi3-64/flutter-pi
#   tool/appimage/build-flutterpi-appimage.sh    # picks it up automatically
#
# The cross build downloads its sysroot once, cached under
# build/flutter-pi-patched/cache, then takes a minute of compiling. Re-running
# with everything cached rebuilds only the source. A stamp beside the binary
# records what it was built from, and --check compares it with the current
# patches and script without building anything.
#
# On an arm64 host building for arm64 there is nothing to cross: the script
# uses the system's own linker and -dev packages, and downloads only the
# flutter-pi source. The binary then needs the glibc of the machine it was
# built on, so build on the oldest OS release you mean to run it on.
# ansible/flutter-pi.yml installs what either kind of build needs.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR_DEFAULT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$SCRIPT_DIR/common.sh"

usage() {
  cat >&2 <<EOF
Usage: build-flutter-pi.sh [options]

Cross-builds a patched flutter-pi. Prints the binary's path on stdout.

Options (all also settable via the matching UPPER_CASE env var):
  --arch ARCH         arm64|arm|x64                 (default: arm64)
  --cpu CPU           generic|pi3|pi4|pi5           (default: pi3)
  --suite SUITE       Debian suite for the sysroot  (default: trixie)
  --native            Use the system's linker and -dev packages, no sysroot
                      (default when an arm64 host builds for arm64)
  --cross             Use the Debian sysroot        (default otherwise)
  --project-dir DIR   Repo root                     (default: repo of this script)
  --clean             Discard the work tree and sysroot first
  --check             Build nothing; exit 0 if the binary is up to date with
                      this script and its patches, 3 if it needs building
  -h, --help          Show this help

The target names only the output directory and the Debian architecture; the
binary itself is not CPU-tuned (flutter-pi is a thin embedder — the tuning
that matters is the engine's, which flutterpi_tool still supplies).
EOF
}

PROJECT_DIR="${PROJECT_DIR:-$PROJECT_DIR_DEFAULT}"
ARCH="${ARCH:-arm64}"
CPU="${CPU:-pi3}"
SUITE="${SUITE:-trixie}"
NATIVE="${NATIVE:-}"   # 1 or 0; empty decides from the host, below
CLEAN=0
CHECK=0
while [ $# -gt 0 ]; do
  case "$1" in
    --arch)        ARCH="$2"; shift 2 ;;
    --cpu)         CPU="$2"; shift 2 ;;
    --suite)       SUITE="$2"; shift 2 ;;
    --native)      NATIVE=1; shift ;;
    --cross)       NATIVE=0; shift ;;
    --project-dir) PROJECT_DIR="$2"; shift 2 ;;
    --clean)       CLEAN=1; shift ;;
    --check)       CHECK=1; shift ;;
    -h|--help)     usage; exit 0 ;;
    *) usage; die "unknown argument: $1" ;;
  esac
done
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"

# The upstream tag to build. flutterpi_tool pins the flutter-pi release it
# downloads, and its stamp names it: keep these together, or the binary we
# ship and the engine it runs diverge. Check with
#   cat "$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")/bin/cache/flutter-pi.stamp"
FLUTTER_PI_TAG="${FLUTTER_PI_TAG:-release/1.1.1}"
FLUTTER_PI_REPO="${FLUTTER_PI_REPO:-https://github.com/ardera/flutter-pi.git}"

case "$ARCH" in
  arm64) DEB_ARCH=arm64; TRIPLE=aarch64-linux-gnu ;;
  arm)   DEB_ARCH=armhf; TRIPLE=arm-linux-gnueabihf ;;
  x64)   DEB_ARCH=amd64; TRIPLE=x86_64-linux-gnu ;;
  *) die "unsupported arch: $ARCH (arm64, arm or x64)" ;;
esac
case "$ARCH:$CPU" in
  *:generic)                     TARGET="$(case "$ARCH" in arm64) echo aarch64-generic ;; arm) echo armv7-generic ;; *) echo x64-generic ;; esac)" ;;
  arm64:pi3|arm64:pi4|arm64:pi5) TARGET="${CPU}-64" ;;
  arm:pi3|arm:pi4)               TARGET="$CPU" ;;
  *) die "no --cpu=$CPU target for --arch=$ARCH" ;;
esac

WORK="$PROJECT_DIR/build/flutter-pi-patched"
CACHE="$WORK/cache"
SYSROOT="$WORK/sysroot-$DEB_ARCH"
XTOOL="$WORK/binutils-$DEB_ARCH"
SRC="$WORK/src"
OUT_DIR="$WORK/$TARGET"
MIRROR="${DEBIAN_MIRROR:-https://deb.debian.org/debian}"

command -v dpkg >/dev/null 2>&1 || die "this script needs a Debian-family host (no dpkg found)"
# The userland's architecture, not `uname -m`: a 32-bit Raspberry Pi OS runs
# on a 64-bit kernel.
HOST_DEB_ARCH="$(dpkg --print-architecture)"
if [ -z "$NATIVE" ]; then
  NATIVE=0
  [ "$HOST_DEB_ARCH:$DEB_ARCH" = arm64:arm64 ] && NATIVE=1
fi
[ "$NATIVE" = 0 ] || [ "$HOST_DEB_ARCH" = "$DEB_ARCH" ] \
  || die "a native build for $DEB_ARCH needs an $DEB_ARCH host; this one is $HOST_DEB_ARCH"

# Everything in the repo that decides what the binary contains.
STAMP="$OUT_DIR/flutter-pi.inputs"
INPUTS="$({
  echo "$FLUTTER_PI_REPO $FLUTTER_PI_TAG $SUITE $DEB_ARCH native=$NATIVE"
  cat "${BASH_SOURCE[0]}" "$SCRIPT_DIR"/patches/*.patch
} | sha256sum | cut -d' ' -f1)"
if [ "$CHECK" = 1 ]; then
  [ -x "$OUT_DIR/flutter-pi" ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$INPUTS" ] && exit 0
  exit 3
fi

[ "$CLEAN" = 1 ] && rm -rf "$SRC" "$SYSROOT" "$XTOOL" "$OUT_DIR"
mkdir -p "$CACHE" "$OUT_DIR"

TOOLS="clang cmake ninja git file strings pkg-config"
[ "$NATIVE" = 1 ] || TOOLS="$TOOLS curl xz dpkg-deb apt-get python3"
for cmd in $TOOLS; do
  command -v "$cmd" >/dev/null 2>&1 \
    || die "missing '$cmd' — ansible/flutter-pi.yml installs everything this script needs"
done

log "==> patched flutter-pi: $FLUTTER_PI_TAG for $TARGET ($DEB_ARCH, $([ "$NATIVE" = 1 ] && echo native || echo cross))"

if [ "$NATIVE" = 0 ]; then
# ── The assembler and linker ─────────────────────────────────────────────────
# clang is a cross-compiler already; it only lacks a target assembler and
# linker. `apt-get download` needs no root, and the package unpacks into a
# scratch directory — nothing is installed on the host.
if [ ! -x "$XTOOL/usr/bin/$TRIPLE-ld" ]; then
  log "    fetching binutils-$TRIPLE"
  ( cd "$CACHE" && apt-get download "binutils-$TRIPLE" >/dev/null 2>&1 ) \
    || die "could not download binutils-$TRIPLE — is it in your apt sources?"
  mkdir -p "$XTOOL"
  dpkg-deb -x "$CACHE/binutils-$TRIPLE"_*.deb "$XTOOL"
fi
# Its libbfd/libopcodes ship in the same package, under the host triple.
export LD_LIBRARY_PATH="$XTOOL/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# ── The sysroot ──────────────────────────────────────────────────────────────
# Headers and libraries for the target, from Debian, so the result matches
# Raspberry Pi OS rather than this machine.
SYSROOT_PKGS="
libc6 libc6-dev linux-libc-dev libgcc-s1 gcc-14-base libgcc-14-dev
libcrypt1 libcrypt-dev
libdrm2 libdrm-dev libgbm1 libgbm-dev
libsystemd0 libsystemd-dev
libinput10 libinput-dev libevdev2 libevdev-dev libmtdev1t64 libmtdev-dev
libwacom9 libwacom-dev libgudev-1.0-0 libgudev-1.0-dev
libxkbcommon0 libxkbcommon-dev libudev1 libudev-dev
libegl1 libegl-dev libgles2 libgles-dev libgl1 libgl-dev libglx0 libglx-dev
libglvnd0 libglvnd-core-dev libglvnd-dev libopengl0 mesa-common-dev
libglib2.0-0t64 libglib2.0-dev libffi8 libffi-dev
libpcre2-8-0 libpcre2-dev zlib1g zlib1g-dev
libcap2 libcap-dev liblzma5 liblzma-dev libzstd1 libzstd-dev
libgcrypt20 libgcrypt20-dev libgpg-error0 libgpg-error-dev
libselinux1 libselinux1-dev libsepol2 libsepol-dev
libmount1 libmount-dev libblkid1 libblkid-dev libuuid1 uuid-dev
libxml2 libxml2-dev libicu76
"
# Every download lands under a temporary name and the sysroot is unpacked
# beside its final path, so an interrupted run resumes instead of leaving
# something truncated that the next run takes for complete.
if [ ! -d "$SYSROOT/usr/include" ]; then
  log "    building $SUITE/$DEB_ARCH sysroot"
  IDX="$CACHE/Packages-$SUITE-$DEB_ARCH"
  if [ ! -s "$IDX" ]; then
    curl -fsSL "$MIRROR/dists/$SUITE/main/binary-$DEB_ARCH/Packages.xz" | xz -dc > "$IDX.part"
    mv "$IDX.part" "$IDX"
  fi

  python3 - "$IDX" $SYSROOT_PKGS > "$CACHE/urls-$DEB_ARCH.txt" <<'PY'
import sys
want = set(sys.argv[2:])
found, name = {}, None
with open(sys.argv[1], encoding='utf-8', errors='replace') as f:
    for line in f:
        if line.startswith('Package: '):
            name = line[9:].strip()
        elif line.startswith('Filename: ') and name in want and name not in found:
            found[name] = line[10:].strip()
missing = want - set(found)
if missing:
    print('note: not in the index (may have been renamed): '
          + ' '.join(sorted(missing)), file=sys.stderr)
for path in sorted(found.values()):
    print(path)
PY

  rm -rf "$SYSROOT" "$SYSROOT.part"
  mkdir -p "$SYSROOT.part"
  while read -r path; do
    deb="$CACHE/$(basename "$path")"
    if [ ! -s "$deb" ]; then
      curl -fsSL "$MIRROR/$path" -o "$deb.part"
      mv "$deb.part" "$deb"
    fi
    dpkg-deb -x "$deb" "$SYSROOT.part"
  done < "$CACHE/urls-$DEB_ARCH.txt"

  # Debian is merged-/usr; dpkg-deb does not create the compatibility symlinks,
  # and the linker follows absolute paths out of libc.so's linker script.
  ln -sfn usr/lib "$SYSROOT.part/lib"
  ln -sfn usr/bin "$SYSROOT.part/bin"
  mv "$SYSROOT.part" "$SYSROOT"
fi

GCC_DIR="$(echo "$SYSROOT"/usr/lib/gcc/"$TRIPLE"/* | tr ' ' '\n' | tail -1)"
[ -f "$GCC_DIR/crtbeginS.o" ] || die "no crtbeginS.o under $GCC_DIR — the sysroot is missing libgcc-*-dev"
fi   # NATIVE = 0

# ── The source, patched ──────────────────────────────────────────────────────
# A clone of another tag is replaced, so moving FLUTTER_PI_TAG takes effect.
if [ ! -d "$SRC/.git" ] \
  || [ "$(git -C "$SRC" rev-parse HEAD)" != "$(git -C "$SRC" rev-parse -q --verify "refs/tags/$FLUTTER_PI_TAG^{commit}")" ]; then
  log "    cloning flutter-pi $FLUTTER_PI_TAG"
  rm -rf "$SRC"
  git clone -q --depth 1 --branch "$FLUTTER_PI_TAG" "$FLUTTER_PI_REPO" "$SRC"
fi
log "    applying patches"
git -C "$SRC" checkout -q -- .
for patch in "$SCRIPT_DIR"/patches/*.patch; do
  [ -e "$patch" ] || continue
  git -C "$SRC" apply "$patch" || die "patch did not apply: $patch (did FLUTTER_PI_TAG move?)"
  log "      $(basename "$patch")"
done

# ── Build ────────────────────────────────────────────────────────────────────
# GStreamer, Vulkan and libseat are off: BrainFrame uses none of them, and
# every one left on is a package the Pi would have to carry.
# TRY_ENABLE_OPENGL=OFF makes missing EGL/GLES headers an error; the default
# quietly builds a binary with no GPU rendering.
if [ "$NATIVE" = 1 ]; then
  BUILD="$SRC/build-native"
  CMAKE_HOST_ARGS=(-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++)
else
  BUILD="$SRC/build"
  TOOLCHAIN="$WORK/toolchain-$DEB_ARCH.cmake"
  cat > "$TOOLCHAIN" <<EOF
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR $(case "$ARCH" in arm64) echo aarch64 ;; arm) echo arm ;; *) echo x86_64 ;; esac))
set(CMAKE_C_COMPILER clang)
set(CMAKE_C_COMPILER_TARGET $TRIPLE)
set(CMAKE_CXX_COMPILER clang++)
set(CMAKE_CXX_COMPILER_TARGET $TRIPLE)
set(CMAKE_SYSROOT "$SYSROOT")
set(CMAKE_AR "$XTOOL/usr/bin/$TRIPLE-ar" CACHE FILEPATH "" FORCE)
set(CMAKE_RANLIB "$XTOOL/usr/bin/$TRIPLE-ranlib" CACHE FILEPATH "" FORCE)
set(_XFLAGS "-B$XTOOL/usr/bin -fuse-ld=$XTOOL/usr/bin/$TRIPLE-ld --gcc-install-dir=$GCC_DIR")
set(CMAKE_C_FLAGS_INIT "\${_XFLAGS}")
set(CMAKE_CXX_FLAGS_INIT "\${_XFLAGS}")
set(CMAKE_EXE_LINKER_FLAGS_INIT "\${_XFLAGS}")
set(CMAKE_FIND_ROOT_PATH "$SYSROOT")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
EOF

  export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
  export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/$TRIPLE/pkgconfig:$SYSROOT/usr/share/pkgconfig"
  export PKG_CONFIG_PATH=""
  CMAKE_HOST_ARGS=(-DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN")
fi

log "    configuring"
cmake -S "$SRC" -B "$BUILD" -G Ninja \
  "${CMAKE_HOST_ARGS[@]}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_GSTREAMER_VIDEO_PLAYER_PLUGIN=OFF \
  -DBUILD_GSTREAMER_AUDIO_PLAYER_PLUGIN=OFF \
  -DENABLE_SESSION_SWITCHING=OFF \
  -DENABLE_VULKAN=OFF \
  -DTRY_ENABLE_OPENGL=OFF \
  -DLTO=OFF >/dev/null

log "    compiling"
# ninja reports compiler errors on stdout, which here carries only the result.
ninja -C "$BUILD" flutter-pi >"$WORK/ninja.log" 2>&1 \
  || { cat "$WORK/ninja.log" >&2; die "flutter-pi did not compile"; }

rm -f "$STAMP"
install -m 0755 "$BUILD/flutter-pi" "$OUT_DIR/flutter-pi"

# It has to be the right machine, and it must not ask for a newer glibc than
# the Pi has. Both are silent failures on the device otherwise.
case "$(file -b "$OUT_DIR/flutter-pi")" in
  *"ARM aarch64"*) BUILT=arm64 ;;
  *"ARM,"*|*"ARM EABI"*) BUILT=arm ;;
  *"x86-64"*) BUILT=x64 ;;
  *) BUILT=unknown ;;
esac
[ "$BUILT" = "$ARCH" ] || die "built a $BUILT binary but asked for $ARCH"
log "    glibc floor: $(strings "$OUT_DIR/flutter-pi" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -1)"
printf '%s\n' "$INPUTS" > "$STAMP"
log "==> done"
printf '%s\n' "$OUT_DIR/flutter-pi"
