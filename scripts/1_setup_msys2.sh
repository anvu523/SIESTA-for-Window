#!/usr/bin/env bash
# Install the compiler toolchain and libraries (MSYS2 UCRT64 packages).
set -euo pipefail
source "$(dirname "$0")/env.sh"
P=mingw-w64-ucrt-x86_64
pacman -S --needed --noconfirm \
  tar gzip patch diffutils make curl \
  $P-gcc $P-gcc-fortran $P-cmake $P-ninja $P-pkgconf \
  $P-openblas $P-libxc $P-netcdf-fortran $P-fftw \
  $P-python $P-python-ruamel-yaml
if [ "$SIESTA_VARIANT" = mpi ]; then
  # MS-MPI headers/import libraries and ScaLAPACK; flex and bison generate
  # the parser of PT-SCOTCH, which PEXSI needs (SIESTA asks for flex 2.6.4)
  pacman -S --needed --noconfirm $P-msmpi $P-scalapack flex bison
  if ! command -v mpiexec >/dev/null 2>&1; then
    cat >&2 <<'EOT'
ERROR: the Microsoft MPI runtime (mpiexec.exe, msmpi.dll) is not installed.
Install it once (this needs administrator rights), e.g. from PowerShell:
    winget install -e --id Microsoft.msmpi
or download msmpisetup.exe from Microsoft, then open a new UCRT64 shell
and run this script again.
EOT
    exit 1
  fi
  echo "mpiexec: $(command -v mpiexec)"
fi
gfortran --version | head -1
cmake --version | head -1
