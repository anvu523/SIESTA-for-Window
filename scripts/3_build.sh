#!/usr/bin/env bash
# Configure, compile and install SIESTA.
#   FRESH=1            reconfigure from scratch (drops the CMake cache)
#   BUILD_TIMEOUT=sec  kill the compile step if it runs longer (default 5400)
#   EXTRA_CMAKE_ARGS   extra arguments for the configure step
#   MPI_TEST_PROCS     MPI variant: processes per test run (default 4, which is
#                      also the most that the SIESTA tests use)
#   SIESTA_MARCH       CPU baseline for the binaries (default x86-64-v2, which
#                      runs on any 64-bit CPU since ~2009). Use "native" to tune
#                      for the build machine only, or x86-64-v3 to require AVX2.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"
OPT="-O3 -march=${SIESTA_MARCH:-x86-64-v2}"
if [ "$SIESTA_VARIANT" = mpi ]; then
  # - MS-MPI has no mpi_f08 module and a few SIESTA calls do not match the
  #   "legacy" interface module, hence SIESTA_WITH_MPI_INTERFACES=none.
  # - USE_MPI_MODULE is an option of ELSI: with MS-MPI the MPI constants are
  #   only usable through "use mpi", not through "include 'mpif.h'".
  # - ELSI (with its own copies of ELPA, PEXSI, SuperLU_DIST and PT-SCOTCH) is
  #   downloaded by SIESTA's build system. SIESTA_WITH_ELSI_PEXSI builds PEXSI
  #   inside ELSI; SIESTA_WITH_PEXSI adds SIESTA's own (native) PEXSI
  #   interface on top of that library.
  # - NetCDF with parallel I/O comes from 2b_netcdf_parallel.sh ($DEPS). These
  #   are static libraries; SIESTA's NetCDF finder learns what they depend on
  #   from the nc-config.cmd / nf-config.cmd written by that script.
  [ -f "$DEPS/.complete" ] ||
    { echo "ERROR: run 2b_netcdf_parallel.sh first (parallel NetCDF not found in $DEPS)" >&2; exit 1; }
  DEPSW=$(cygpath -m "$DEPS")
  NP=${MPI_TEST_PROCS:-4}   # MPI processes per test run
  VARIANT_ARGS=(
    -DSIESTA_WITH_MPI=ON
    -DSIESTA_WITH_MPI_INTERFACES=none
    -DSIESTA_WITH_ELSI=ON
    -DSIESTA_WITH_ELSI_PEXSI=ON
    -DSIESTA_WITH_PEXSI=ON
    -DUSE_MPI_MODULE=ON
    "-DNetCDF_ROOT=$DEPSW"
    "-DNetCDF_C_CONFIG_EXECUTABLE=$DEPSW/bin/nc-config.cmd"
    "-DNetCDF_Fortran_CONFIG_EXECUTABLE=$DEPSW/bin/nf-config.cmd"
    -DSIESTA_WITH_NCDF_PARALLEL=ON
    "-DSCALAPACK_LIBRARY=$(cygpath -m /ucrt64/lib/libscalapack.dll.a)"
    # The tests start mpiexec through "sh -c" without quoting, and its real
    # location (C:/Program Files/...) has a space: refer to it by name, it is
    # on PATH (env.sh). ELSI's own tests default to "mpirun".
    -DMPIEXEC_EXECUTABLE:STRING=mpiexec
    "-DMPIEXEC_NP:STRING=mpiexec -n $NP"
    "-DMPIEXEC_1P:STRING=mpiexec -n 1"
    # Without this the number of processes of the SIESTA tests follows the
    # number of cores of the build machine (2 on a GitHub runner), and the
    # reference results of the PEXSI tests are only matched with 4.
    # (SIESTA itself never uses more than 4, whatever this limit is.)
    "-DSIESTA_TESTS_MPI_MAX_NUMPROCS=$NP"
  )
else
  VARIANT_ARGS=(-DSIESTA_WITH_MPI=OFF)
fi
# A configure from scratch must not pick up libfdf, xmlf90, libpsml, ... from
# the install folder of an earlier build (CMake searches the install prefix
# by default): they are built from source together with SIESTA.
[ -n "${FRESH:-}" ] && rm -rf "$PREFIX"
cmake ${FRESH:+--fresh} -S . -B "$BLD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_FIND_USE_INSTALL_PREFIX=OFF \
  -DSIESTA_WITH_HOST_OPTIMIZATION=OFF \
  -DFortran_FLAGS_RELEASE="$OPT" \
  -DC_FLAGS_RELEASE="$OPT" \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  "${VARIANT_ARGS[@]}" \
  -DSIESTA_WITH_OPENMP=ON \
  -DSIESTA_WITH_LIBXC=ON \
  -DSIESTA_WITH_NETCDF=ON \
  -DSIESTA_WITH_NCDF=ON \
  -DSIESTA_WITH_FLOOK=ON \
  -DSIESTA_WITH_FFTW=ON \
  -DSIESTA_WITH_DFTD3=ON \
  -DSIESTA_WITH_WANNIER90=ON \
  -DSIESTA_TESTS=ON \
  -DPython3_EXECUTABLE=/ucrt64/bin/python.exe \
  -DBLAS_LIBRARY=openblas \
  -DLAPACK_LIBRARY=openblas \
  -DBLAS_LIBRARY_DIR=/ucrt64/lib \
  -DLAPACK_LIBRARY_DIR=/ucrt64/lib \
  ${EXTRA_CMAKE_ARGS:-}
# Sources downloaded by the configure step that need a fix on Windows
bash "$REPO/scripts/fix_fetched_sources.sh" "$BLD"
timeout "${BUILD_TIMEOUT:-5400}" cmake --build "$BLD" -j "$JOBS"
cmake --install "$BLD" > "$WORK/install$VSUFFIX.log"
echo ">>> Installed $(ls "$PREFIX"/bin/*.exe | wc -l) executables into $PREFIX/bin"
