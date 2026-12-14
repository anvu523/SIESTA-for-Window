#!/usr/bin/env bash
# Run every stage in order. A finished stage leaves a checkpoint flag in
# $WORK/.stages, so running this again resumes after the last finished stage.
#   CLEAN=1     forget the checkpoints and start over
#   SKIP_TESTS=1  do not run the test suite
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/env.sh"
[ -n "${CLEAN:-}" ] && rm -rf "$STAGES"

run() {  # run <stage name> <script>
  if stage_done "$1"; then echo ">>> [checkpoint] $1 already done, skipping"; return; fi
  echo ">>> $1 started $(date +%H:%M:%S)"
  bash "$HERE/$2"
  stage_mark "$1"
}
run setup   1_setup_msys2.sh
run source  2_get_source.sh
run build   3_build.sh
if [ -z "${SKIP_TESTS:-}" ]; then
  run test  4_test.sh
fi
run package 5_package.sh
echo ">>> ALL DONE: $DIST"
