#!/usr/bin/env bash
# Run every stage in order. A finished stage leaves a checkpoint flag in
# $WORK/.stages, so running this again resumes after the last finished stage.
#   SIESTA_VARIANT=mpi   build the MPI variant instead of the OpenMP one
#   CLEAN=1     forget the checkpoints and start over
# After updating this repository (git pull) just run it again: the source
# stage notices changed patches, re-applies them and the later stages are
# redone (the compile step only rebuilds what changed).
#   SKIP_TESTS=1  do not run the test suite
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
[ -n "${CLEAN:-}" ] && rm -rf "$STAGES"

run() {  # run <stage name> <script>
  # one checkpoint per stage and variant
  set -- "$1$VSUFFIX" "$2"
  if stage_done "$1"; then echo ">>> [checkpoint] $1 already done, skipping"; return; fi
  echo ">>> $1 started $(date +%H:%M:%S)"
  bash "$HERE/$2"
  stage_mark "$1"
}
run setup   1_setup_msys2.sh
# The source stage has no checkpoint: it is quick when nothing changed, and
# it is what detects a new patch set. The source tree is shared by both variants.
echo ">>> source started $(date +%H:%M:%S)"
bash "$HERE/2_get_source.sh"
if [ "$SIESTA_VARIANT" = mpi ]; then
  run deps  2b_netcdf_parallel.sh
fi
run build   3_build.sh
if [ -z "${SKIP_TESTS:-}" ]; then
  run test  4_test.sh
fi
run package 5_package.sh
run smoke   6_smoke_test.sh
echo ">>> ALL DONE: $DIST"
