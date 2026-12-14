#!/usr/bin/env bash
# MPI variant only: build HDF5, netCDF-C and netCDF-Fortran with parallel I/O
# (MPI-IO), as static libraries, into $DEPS.
#
# The MSYS2 packages of these three libraries are serial builds, and SIESTA's
# parallel NetCDF output (SIESTA_WITH_NCDF_PARALLEL) needs nf90_create_par()
# and friends. The OpenMP variant keeps using the MSYS2 packages.
#
# Static libraries on purpose: the MSYS2 DLL of netCDF-C is also called
# libnetcdf.dll, and two different DLLs of the same name on PATH is asking for
# trouble.
#   FRESH=1   rebuild even if $DEPS is complete
set -euo pipefail
source "$(dirname "$0")/env.sh"
if [ "$SIESTA_VARIANT" != mpi ]; then
  echo "   nothing to do for the OpenMP variant"; exit 0
fi

HDF5_VERSION=${HDF5_VERSION:-2.3.0}
NETCDF_C_VERSION=${NETCDF_C_VERSION:-4.10.1}
NETCDF_F_VERSION=${NETCDF_F_VERSION:-4.6.4}
#          name            version            SHA-256 of the tarball                                            URL
TARBALLS=(
  "hdf5           $HDF5_VERSION     cd462ef0578927ae75f9e010a806b0dd28f19152db2abf6919cb94f9d5b9b8b0  https://github.com/HDFGroup/hdf5/releases/download/$HDF5_VERSION/hdf5-$HDF5_VERSION.tar.gz"
  "netcdf-c       $NETCDF_C_VERSION 33c27231c478c3b35da7c7758fbdd02da1fe407abcb16ddfe195f69d164f930d  https://github.com/Unidata/netcdf-c/archive/refs/tags/v$NETCDF_C_VERSION.tar.gz"
  "netcdf-fortran $NETCDF_F_VERSION fc8df99e78cd2aa5ea7b312bce5307b1bea73a118d4860b3b4358971ec376c54  https://github.com/Unidata/netcdf-fortran/archive/refs/tags/v$NETCDF_F_VERSION.tar.gz"
)
STAMP="$DEPS/.complete"
WANT="hdf5-$HDF5_VERSION netcdf-c-$NETCDF_C_VERSION netcdf-fortran-$NETCDF_F_VERSION"
[ -n "${FRESH:-}" ] && rm -rf "$DEPS"
if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$WANT" ]; then
  echo "   parallel NetCDF already built in $DEPS"; exit 0
fi

DSRC=$WORK/deps-src
DBLD=$WORK/deps-build
rm -rf "$DBLD"
mkdir -p "$DSRC" "$DBLD" "$DEPS"
OPT="-O2 -march=${SIESTA_MARCH:-x86-64-v2}"

# The CMake package file that the static HDF5 installs refers to the targets
# ZLIB::ZLIB, Threads::Threads and MPI::MPI_C without looking for them, and
# netCDF loads it before it has looked for them itself. Find them first, in
# every project.
cat > "$DBLD/find_first.cmake" <<'EOT'
find_package(ZLIB REQUIRED)
find_package(Threads REQUIRED)
find_package(MPI REQUIRED COMPONENTS C)
EOT

# netCDF-Fortran writes a man page with a command line that cmd.exe cannot
# run (single-quoted paths). The man page is not needed.
prep_netcdf_fortran() {
  sed -i -E 's/^IF\(HAVE_M4\)[[:space:]]*$/IF(FALSE) # no man page (SIESTA for Windows)/' "$1/docs/CMakeLists.txt"
  grep -q '^IF(FALSE) # no man page' "$1/docs/CMakeLists.txt" ||
    { echo "ERROR: could not disable the man page of netCDF-Fortran" >&2; exit 1; }
}

build() {  # build <name> <version> <sha256> <url> <cmake args...>
  local name=$1 ver=$2 sha=$3 url=$4; shift 4
  local tgz=$DSRC/$name-$ver.tar.gz src=$DBLD/$name-$ver log=$WORK/deps-$name.log
  if [ -f "$DEPS/.done-$name-$ver" ]; then
    echo "   $name $ver already built"; return 0
  fi
  if [ ! -s "$tgz" ]; then
    echo ">>> Downloading $name $ver"
    curl -fL --retry 3 -o "$tgz.part" "$url"
    mv "$tgz.part" "$tgz"
  fi
  echo "$sha  $tgz" | sha256sum -c - > /dev/null ||
    { echo "ERROR: checksum mismatch for $tgz" >&2; exit 1; }
  tar -xzf "$tgz" -C "$DBLD"
  if declare -F "prep_${name//-/_}" > /dev/null; then "prep_${name//-/_}" "$src"; fi
  echo ">>> Building $name $ver  (log: $log)"
  {
    cmake -S "$src" -B "$src/_build" -G Ninja \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX="$DEPS" \
      -DCMAKE_PREFIX_PATH="$DEPS" \
      "-DCMAKE_PROJECT_INCLUDE=$(cygpath -m "$DBLD/find_first.cmake")" \
      -DCMAKE_C_FLAGS_RELEASE="$OPT" \
      -DCMAKE_Fortran_FLAGS_RELEASE="$OPT" \
      -DBUILD_SHARED_LIBS=OFF \
      -DBUILD_TESTING=OFF \
      "$@" &&
    cmake --build "$src/_build" -j "$JOBS" &&
    cmake --install "$src/_build"
  } > "$log" 2>&1 || { tail -30 "$log"; echo "ERROR: build of $name failed, see $log" >&2; exit 1; }
  touch "$DEPS/.done-$name-$ver"
}

build ${TARBALLS[0]} \
  -DHDF5_ENABLE_PARALLEL=ON \
  -DBUILD_STATIC_LIBS=ON \
  -DHDF5_BUILD_HL_LIB=ON \
  -DHDF5_BUILD_FORTRAN=OFF \
  -DHDF5_BUILD_CPP_LIB=OFF \
  -DHDF5_BUILD_TOOLS=OFF \
  -DHDF5_BUILD_EXAMPLES=OFF \
  -DHDF5_BUILD_DOC=OFF \
  -DHDF5_ENABLE_ZLIB_SUPPORT=ON \
  -DHDF5_ENABLE_SZIP_SUPPORT=OFF \
  ${HDF5_CMAKE_ARGS:-}

build ${TARBALLS[1]} \
  -DNETCDF_ENABLE_PARALLEL4=ON \
  -DNETCDF_ENABLE_HDF5=ON \
  -DNETCDF_ENABLE_DAP=OFF \
  -DNETCDF_ENABLE_BYTERANGE=OFF \
  -DNETCDF_ENABLE_NCZARR=OFF \
  -DNETCDF_ENABLE_LIBXML2=OFF \
  -DNETCDF_ENABLE_PLUGINS=OFF \
  -DNETCDF_ENABLE_FILTER_SZIP=OFF \
  -DNETCDF_ENABLE_FILTER_BZ2=OFF \
  -DNETCDF_ENABLE_FILTER_BLOSC=OFF \
  -DNETCDF_ENABLE_FILTER_ZSTD=OFF \
  -DNETCDF_ENABLE_TESTS=OFF \
  -DNETCDF_BUILD_UTILITIES=OFF \
  -DNETCDF_ENABLE_EXAMPLES=OFF \
  ${NETCDF_C_CMAKE_ARGS:-}

build ${TARBALLS[2]} \
  -DENABLE_TESTS=OFF \
  -DBUILD_EXAMPLES=OFF \
  -DENABLE_DOXYGEN=OFF \
  -DLINK_TO_SHARED_LIBS=OFF \
  ${NETCDF_F_CMAKE_ARGS:-}

for f in lib/libhdf5.a lib/libhdf5_hl.a lib/libnetcdf.a lib/libnetcdff.a include/netcdf.mod include/netcdf_par.h; do
  [ -e "$DEPS/$f" ] || { echo "ERROR: $DEPS/$f was not installed" >&2; exit 1; }
done
grep -q 'define NC_HAS_PARALLEL4 *1' "$DEPS/include/netcdf_meta.h" ||
  { echo "ERROR: netCDF-C was built without parallel I/O" >&2; exit 1; }

# SIESTA's NetCDF finder asks nc-config / nf-config what to link and whether
# the library is parallel. The scripts installed above are Unix shell scripts
# that CMake cannot run on Windows; provide .cmd equivalents (3_build.sh
# points the finder at them). Without the complete list the static libraries
# cannot be linked in the right order.
DEPSW=$(cygpath -m "$DEPS")
LIBS="-L$DEPSW/lib -lnetcdf -lhdf5_hl -lhdf5 -lz -lmsmpi -lshlwapi -lws2_32 -lwsock32"
mkconfig() {  # mkconfig <file> <option that prints the libraries> <libraries> <version line>
  {
    printf '@echo off\r\n'
    printf 'if "%%~1"=="%s" (echo %s& exit /b 0)\r\n' "$2" "$3"
    printf 'if "%%~1"=="--includedir" (echo %s& exit /b 0)\r\n' "$DEPSW/include"
    printf 'if "%%~1"=="--has-parallel4" (echo yes& exit /b 0)\r\n'
    printf 'if "%%~1"=="--has-parallel" (echo yes& exit /b 0)\r\n'
    printf 'if "%%~1"=="--version" (echo %s& exit /b 0)\r\n' "$4"
    printf 'exit /b 1\r\n'
  } > "$1"
}
mkconfig "$DEPS/bin/nc-config.cmd" --libs  "$LIBS" "netCDF $NETCDF_C_VERSION"
mkconfig "$DEPS/bin/nf-config.cmd" --flibs "-L$DEPSW/lib -lnetcdff ${LIBS#-L$DEPSW/lib }" "netCDF-Fortran $NETCDF_F_VERSION"
[ "$("$DEPS/bin/nc-config.cmd" --has-parallel4 | tr -d '\r')" = yes ] ||
  { echo "ERROR: nc-config.cmd does not work" >&2; exit 1; }

echo "$WANT" > "$STAMP"
rm -rf "$DBLD"
echo ">>> Parallel NetCDF installed in $DEPS"
