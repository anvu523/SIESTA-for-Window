#!/usr/bin/env bash
# Developer helper: regenerate patches/ from a patched source tree.
#   make_patches.sh <pristine siesta-5.4.2 dir> <patched siesta-5.4.2 dir> <output patches dir>
set -euo pipefail
A=$(cd "$1" && pwd); B=$(cd "$2" && pwd); OUT=$3
mkdir -p "$OUT"; rm -f "$OUT"/*.patch
COVERED=$(mktemp)
gen() {  # gen <patch name> <files...>
  local name=$1; shift
  : > "$OUT/$name"
  for f in "$@"; do
    echo "$f" >> "$COVERED"
    if [ -f "$A/$f" ]; then
      diff -u --label "a/$f" --label "b/$f" "$A/$f" "$B/$f" >> "$OUT/$name" || true
    else
      diff -u --label /dev/null --label "b/$f" /dev/null "$B/$f" >> "$OUT/$name" || true
    fi
  done
  echo "$name: $(grep -c '^[+-][^+-]' "$OUT/$name") changed lines"
}
# All CMake changes: linker flags, stack size, Winsock, SIESTA__WINDOWS,
# the extra Windows sources, the force-included compatibility header and
# SIESTA_WITH_MPI_INTERFACES=none
gen 0001-cmake-windows-build.patch CMakeLists.txt Src/CMakeLists.txt \
    Util/QMMM-driver/Src/CMakeLists.txt Util/libsiestaqmmm/CMakeLists.txt \
    Util/SiestaSubroutine/SimpleTest/Src/CMakeLists.txt \
    Util/SiestaSubroutine/FmixMD/Src/CMakeLists.txt
gen 0002-sockets-winsock.patch Src/sockets.c
gen 0003-win32-getrusage.patch Src/win32_getrusage.c
gen 0004-kpoint-optional-procedure-pointer.patch Src/kpoint_t.F90
gen 0005-flook-lua-generic-platform.patch External/Lua-Engine/CMakeLists.txt
# POSIX FIFOs emulated with Windows named pipes, and SIESTA started with
# CreateProcess instead of a Unix shell line: the QM/MM driver, the
# siesta-as-subroutine interfaces (pipes and sockets) and libsiestaqmmm
gen 0006-fifo-emulation-pipes-and-qmmm.patch Src/win32_fifo.c Src/win32_fifo.F90 \
    Src/iopipes.F90 Src/fsiesta_pipes.F90 Src/fsiesta_sockets.F90 Src/qmmm/qmmm_interface.F90 \
    Util/QMMM-driver/Src/qmmm_fsiesta.F90 \
    Util/libsiestaqmmm/siestaqmmm_m.F90
# lfind()/sysconf() differences, needed by the ELPA sources inside ELSI
gen 0007-posix-compat-header.patch Src/win32_posix_compat.h
# "mkdir -p", "cp", "cat >>", "rm -f" and "echo >>" shell lines replaced by
# procedures of the posix_calls module that also work with cmd.exe
gen 0008-portable-shell-commands.patch Src/posix_calls.f90 Util/JobList/Src/posix_calls.f90 \
    Src/fsiesta_mpi.F90 Util/TS/TBtrans/m_tbt_save.F90 Util/JobList/Src/jobList.f90 \
    Util/QMMM-driver/Src/siesta_qmmm.F90
# Not specific to Windows: the NetCDF wrapper took a negative communicator
# handle for "no communicator", which switched off NetCDF parallel I/O
# (CDF.MPI) with MPICH-type MPI libraries, MS-MPI included
gen 0009-ncdf-negative-mpi-communicator.patch Src/easy-ncdf/netcdf_ncdf.F90
# Two SIESTA runs started at the same moment in one directory (a driver that
# launches several instances, e.g. Util/SiestaSubroutine/FmixMD):
# - Windows cannot delete a file that another process has open, and one run
#   stopped with "File cannot be deleted" on the 0_NORMAL_EXIT sentinel;
# - both picked the same clock-derived name INPUT_TMP.nnnnn for the copy of
#   their standard input, and one stopped with "Cannot open file"
gen 0010-concurrent-start-in-one-folder.patch Src/siesta_init.F Src/reinit_m.F90
# Not specific to Windows: fat and mprop passed one variable both as the
# maximum number of curves and as the number of curves read, which the reading
# routine sets to zero first. With gfortran 16 both programs then stop with
# "DOS or COOP curves limit exceeded"
gen 0011-coop-curve-limit-aliasing.patch Util/COOP/fat.f90 Util/COOP/mprop.f90
# Not specific to Windows: md2axsf used the "variable cell" flag undefined
# when it read a .MD_CAR file. In the MinGW build it came out false, so the
# animation got a single cell instead of the cell of every step
gen 0012-md2axsf-undefined-variable-cell-flag.patch Util/Contrib/APostnikov/md2axsf.f
# Not specific to Windows: when the driver of a socket run ("MD.TypeOfRun
# master" with "Master.interface socket") asks SIESTA to stop, only the first
# MPI process ended; the others waited for a broadcast that never came, and
# "mpiexec -n 2 siesta" stayed behind after every such run
gen 0013-socket-stop-all-mpi-processes.patch Src/iosockets.F90

# Every file that differs between the two trees must be in one of the patches
missing=$({ diff -rq --exclude='_build*' --exclude='*.orig' --exclude='*.rej' --exclude=.windows-patchset "$A" "$B" || true; } |
  sed -E -e "s#^Files $A/(.*) and .* differ\$#\1#" -e "s#^Only in $B/?(.*): (.*)\$#\1/\2#" -e 's#^/##' |
  sort | comm -23 - <(sort -u "$COVERED"))
rm -f "$COVERED"
if [ -n "$missing" ]; then
  echo "ERROR: changed files that are in no patch:" >&2; echo "$missing" >&2; exit 1
fi
echo "all changed files are covered"
