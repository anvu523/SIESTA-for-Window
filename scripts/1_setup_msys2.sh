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
gfortran --version | head -1
cmake --version | head -1
