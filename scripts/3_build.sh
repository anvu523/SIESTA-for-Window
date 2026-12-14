#!/usr/bin/env bash
# Configure, compile and install SIESTA.
#   FRESH=1            reconfigure from scratch (drops the CMake cache)
#   BUILD_TIMEOUT=sec  kill the compile step if it runs longer (default 5400)
#   EXTRA_CMAKE_ARGS   extra arguments for the configure step
#   SIESTA_MARCH       CPU baseline for the binaries (default x86-64-v2, which
#                      runs on any 64-bit CPU since ~2009). Use "native" to tune
#                      for the build machine only, or x86-64-v3 to require AVX2.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"
OPT="-O3 -march=${SIESTA_MARCH:-x86-64-v2}"
cmake ${FRESH:+--fresh} -S . -B "$BLD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DSIESTA_WITH_HOST_OPTIMIZATION=OFF \
  -DFortran_FLAGS_RELEASE="$OPT" \
  -DC_FLAGS_RELEASE="$OPT" \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DSIESTA_WITH_MPI=OFF \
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
timeout "${BUILD_TIMEOUT:-5400}" cmake --build "$BLD" -j "$JOBS"
cmake --install "$BLD" > "$WORK/install.log"
echo ">>> Installed $(ls "$PREFIX"/bin/*.exe | wc -l) executables into $PREFIX/bin"
