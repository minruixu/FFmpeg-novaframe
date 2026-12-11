#!/bin/sh
# Build this tree out-of-tree. Usage: nova/build.sh <build_dir> [jobs]
# Produces <build_dir>/ffmpeg and <build_dir>/ffprobe. Reconfigures only when
# nova/build.conf or ./configure changed.
set -eu
SRC="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="${1:?usage: nova/build.sh <build_dir> [jobs]}"
JOBS="${2:-6}"
# The default SDK on the build machine cannot be read by its linker; pin a working one.
if [ -z "${SDKROOT:-}" ] && [ -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]; then
  export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
mkdir -p "$BUILD"
cd "$BUILD"
FLAGS="$(grep -v '^#' "$SRC/nova/build.conf" | tr '\n' ' ')"
SIG="$(printf '%s' "$FLAGS" | shasum -a 256 | cut -c1-16)-$(shasum -a 256 "$SRC/configure" | cut -c1-16)"
if [ ! -f .nova-configured ] || [ "$(cat .nova-configured)" != "$SIG" ]; then
  # shellcheck disable=SC2086
  "$SRC/configure" $FLAGS
  printf '%s\n' "$SIG" > .nova-configured
fi
make -j"$JOBS" ffmpeg ffprobe
