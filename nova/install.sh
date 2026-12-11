#!/bin/sh
# Build the checked-out tree and install its ffmpeg and ffprobe into <repo>/_out/bin,
# the place NovaCut's environment script looks for them.
# Usage: nova/install.sh [jobs]      (run it under the machine's heavy-job queue)
set -eu
SRC="$(cd "$(dirname "$0")/.." && pwd)"
"$SRC/nova/build.sh" "$SRC/_build/release" "${1:-6}"
mkdir -p "$SRC/_out/bin"
for b in ffmpeg ffprobe; do
  cp "$SRC/_build/release/$b" "$SRC/_out/bin/$b.new"
  mv "$SRC/_out/bin/$b.new" "$SRC/_out/bin/$b"
done
git -C "$SRC" rev-parse HEAD > "$SRC/_out/COMMIT"
"$SRC/_out/bin/ffmpeg" -hide_banner -version | head -1
