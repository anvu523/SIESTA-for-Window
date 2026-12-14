#!/usr/bin/env bash
# Download the official SIESTA tarball, verify it, unpack it and apply patches/.
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$WORK"; cd "$WORK"
TARBALL=siesta-$SIESTA_VERSION.tar.gz
if [ ! -f "$TARBALL" ]; then
  echo ">>> Downloading $TARBALL"
  curl -fL --retry 8 --retry-all-errors -C - -o "$TARBALL.part" "$SIESTA_URL"
  mv "$TARBALL.part" "$TARBALL"
fi
echo "$SIESTA_SHA256 *$TARBALL" | sha256sum -c -
if [ ! -d "$SRC" ]; then
  echo ">>> Unpacking"
  # unpack into a temporary folder first, so an interrupted run never leaves
  # a half-extracted source tree behind
  rm -rf "$WORK/.unpack"; mkdir -p "$WORK/.unpack"
  tar -xzf "$TARBALL" -C "$WORK/.unpack"
  mv "$WORK/.unpack/siesta-$SIESTA_VERSION" "$SRC"
  rmdir "$WORK/.unpack"
fi
cd "$SRC"
for p in "$REPO"/patches/*.patch; do
  if patch -p1 -R --dry-run -s -f < "$p" >/dev/null 2>&1; then
    echo "   already applied: $(basename "$p")"
  else
    echo "   applying: $(basename "$p")"
    patch -p1 -f < "$p"
  fi
done
