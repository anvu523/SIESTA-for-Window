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
# Apply patches/. The first line of the stamp file identifies the patch set
# that is applied, the other lines list the files it touches. When the patch
# set changes (e.g. after "git pull"), those files are first restored from
# the tarball, so the existing build folders can be kept and only what
# changed is recompiled.
STAMP=$SRC/.windows-patchset
want=$(cat "$REPO"/patches/*.patch | sha256sum | cut -d' ' -f1)
if [ "$(head -1 "$STAMP" 2>/dev/null)" = "$want" ]; then
  echo "   patches already applied"
  exit 0
fi
grep -hE '^\+\+\+ b/' "$REPO"/patches/*.patch | sed 's#^+++ b/##' | sort -u > "$WORK/.touched.txt"
{ cat "$WORK/.touched.txt"; tail -n +2 "$STAMP" 2>/dev/null || true; } | sort -u > "$WORK/.restore.txt"
echo ">>> Restoring $(wc -l < "$WORK/.restore.txt") files to their original state"
while read -r f; do rm -f "$f" "$f.orig" "$f.rej"; done < "$WORK/.restore.txt"
tar -tzf "$WORK/$TARBALL" | sort > "$WORK/.members.txt"
sed "s#^#siesta-$SIESTA_VERSION/#" "$WORK/.restore.txt" | comm -12 - "$WORK/.members.txt" > "$WORK/.extract.txt"
tar -xzf "$WORK/$TARBALL" -C "$WORK" -T "$WORK/.extract.txt"
for p in "$REPO"/patches/*.patch; do
  echo "   applying: $(basename "$p")"
  patch -p1 -f -s < "$p"
done
{ echo "$want"; cat "$WORK/.touched.txt"; } > "$STAMP"
# The source changed: whatever build_all.sh built, tested or packaged before
# is out of date (both variants).
rm -f "$STAGES"/build* "$STAGES"/test* "$STAGES"/package* "$STAGES"/smoke* 2>/dev/null || true
rm -f "$WORK/.touched.txt" "$WORK/.restore.txt" "$WORK/.members.txt" "$WORK/.extract.txt"
