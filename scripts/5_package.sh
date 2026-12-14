#!/usr/bin/env bash
# Collect the installed executables and every DLL they need into a standalone
# folder that runs on Windows without MSYS2.
set -euo pipefail
source "$(dirname "$0")/env.sh"

rm -rf "$DIST"
mkdir -p "$DIST/bin" "$DIST/licenses"
cp "$PREFIX"/bin/*.exe "$DIST/bin/"
cp "$SRC/COPYING" "$DIST/licenses/SIESTA-COPYING.txt"
cp "$REPO/docs/PACKAGE_README.txt" "$DIST/README.txt"

echo ">>> Collecting DLL dependencies"
for exe in "$DIST"/bin/*.exe; do
  ldd "$exe" | awk '$3 ~ /^\/ucrt64\/bin\// {print $3}'
done | sort -u > "$WORK/dlls.txt"
while read -r dll; do
  cp -n "$dll" "$DIST/bin/"
  pkg=$(pacman -Qoq "$dll" 2>/dev/null || true)
  if [ -n "$pkg" ]; then
    short=${pkg#mingw-w64-ucrt-x86_64-}
    [ -d "/ucrt64/share/licenses/$short" ] && cp -rn "/ucrt64/share/licenses/$short" "$DIST/licenses/" || true
    echo "$(basename "$dll")  <-  $pkg $(pacman -Q "$pkg" | awk '{print $2}')"
  else
    echo "$(basename "$dll")"
  fi
done < "$WORK/dlls.txt" | tee "$DIST/licenses/BUNDLED_DLLS.txt"

echo ">>> Checking that nothing still resolves to MSYS2"
bad=0
for exe in "$DIST"/bin/*.exe; do
  if ! deps=$(PATH="$DIST/bin:/c/Windows/System32:/c/Windows" /usr/bin/ldd "$exe" 2>&1); then
    echo "   ldd failed: $(basename "$exe")"; bad=1
  elif echo "$deps" | grep -qiE 'not found|/ucrt64/|\?\?\?'; then
    echo "   missing DLL: $(basename "$exe")"; bad=1
  fi
done
[ $bad -eq 0 ] && echo "   all executables are self-contained"

echo ">>> $(ls "$DIST"/bin/*.exe | wc -l) executables, $(ls "$DIST"/bin/*.dll | wc -l) DLLs, $(du -sh "$DIST" | cut -f1)"
exit $bad
