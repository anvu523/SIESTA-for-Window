# Common settings, sourced by the other scripts.
# Override any of these from the environment before running a script.
SIESTA_VERSION=${SIESTA_VERSION:-5.4.2}
# Official release tarball (GitLab package registry) and its SHA-256
SIESTA_URL=${SIESTA_URL:-https://gitlab.com/siesta-project/siesta/-/package_files/254694010/download}
SIESTA_SHA256=${SIESTA_SHA256:-9cd855bd2702b69785588931aa06e4c1b1036f11b5ef7b01ecc29a7218a38d3f}

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${SIESTA_WORK:-$HOME/siesta-build}          # everything is built here
SRC=$WORK/siesta-$SIESTA_VERSION                 # patched source tree
BLD=$SRC/_build                                  # CMake build directory
PREFIX=$WORK/install                             # cmake --install target
DIST=${SIESTA_DIST:-$REPO/dist/SIESTA-$SIESTA_VERSION-win64}   # standalone package
JOBS=${JOBS:-$(nproc)}

if [ "${MSYSTEM:-}" != "UCRT64" ]; then
  echo "ERROR: run this from the MSYS2 UCRT64 shell (MSYSTEM=UCRT64)." >&2
  exit 1
fi

# Checkpoints: a stage that finished leaves a flag file, so a re-run of
# build_all.sh resumes after the last completed stage.
STAGES=$WORK/.stages
stage_done() { [ -f "$STAGES/$1" ]; }
stage_mark() { mkdir -p "$STAGES"; date > "$STAGES/$1"; echo ">>> [checkpoint] $1 done"; }
