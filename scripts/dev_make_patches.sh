#!/usr/bin/env bash
# Developer helper: regenerate patches/ from a patched source tree.
#   make_patches.sh <pristine siesta-5.4.2 dir> <patched siesta-5.4.2 dir> <output patches dir>
set -euo pipefail
A=$(cd "$1" && pwd); B=$(cd "$2" && pwd); OUT=$3
mkdir -p "$OUT"; rm -f "$OUT"/*.patch
gen() {  # gen <patch name> <files...>
  local name=$1; shift
  : > "$OUT/$name"
  for f in "$@"; do
    if [ -f "$A/$f" ]; then
      diff -u --label "a/$f" --label "b/$f" "$A/$f" "$B/$f" >> "$OUT/$name" || true
    else
      diff -u --label /dev/null --label "b/$f" /dev/null "$B/$f" >> "$OUT/$name" || true
    fi
  done
  echo "$name: $(grep -c '^[+-][^+-]' "$OUT/$name") changed lines"
}
gen 0001-cmake-windows-linker-stack-winsock.patch CMakeLists.txt Src/CMakeLists.txt Util/QMMM-driver/Src/CMakeLists.txt
gen 0002-sockets-winsock.patch Src/sockets.c
gen 0003-win32-getrusage.patch Src/win32_getrusage.c
gen 0004-kpoint-optional-procedure-pointer.patch Src/kpoint_t.F90
gen 0005-flook-lua-generic-platform.patch External/Lua-Engine/CMakeLists.txt
gen 0006-qmmm-pipes-fail-fast.patch Src/qmmm/qmmm_interface.F90 Util/QMMM-driver/Src/qmmm_fsiesta.F90
