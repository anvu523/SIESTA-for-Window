#!/usr/bin/env bash
# Run the official SIESTA test suite (ctest) on the Windows build.
#
# Every SIESTA test consists of several ctest steps: "-mkdir", "-fdf-setup",
# sometimes "-files-setup", the run itself, "[verify]" and sometimes
# "-files-cleanup". Two kinds of steps are not safe to run in parallel on
# Windows, so the suite is run in passes:
#   A   serial    the setup steps: several of them copy the same files into
#                 the same folder and collide ("Permission denied")
#   B   parallel  the actual siesta / tbtrans / utility / library runs
#   R1, R2        serial re-run of whatever failed so far. This is needed for
#                 the tests that take their input from the output of another
#                 test (e.g. TranSiesta after its electrodes): their
#                 "-files-setup" step cannot succeed in pass A
#   C   serial    the "[verify]" steps (they all write REF.yaml / OUT.yaml into
#                 a folder shared by the tests of one group) and the cleanups
# The result of a step is the result of the last pass that executed it.
#
# Guards against hangs:
#   - every test is killed after TEST_TIMEOUT seconds (default 180; 900 for
#     the MPI variant)
#   - every pass is killed after RUN_TIMEOUT seconds (default 2400; 5400 for
#     the MPI variant)
#   - a one-line checkpoint is written to $BLD/ctest_checkpoint.txt before and
#     after each pass, and full logs to $BLD/ctest_pass_<pass>.log
#
# Tests listed in tests/known_deviations.txt may fail verification without
# failing this script (see docs/TEST_RESULTS.md for why).
#   TEST_JOBS=6   parallel runs in pass B (default 6; 2 for the MPI variant,
#                 where every run already uses several MPI processes)
#   SIESTA_VARIANT=mpi   test the MPI build (runs go through mpiexec)
set -uo pipefail
source "$(dirname "$0")/env.sh"
cd "$BLD"
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
# (the two PEXSI tests of the MPI variant are 1359-atom runs that take a few
# minutes each)
if [ "$SIESTA_VARIANT" = mpi ]; then DEFJ=2; DEFT=900; DEFRT=5400; else DEFJ=6; DEFT=180; DEFRT=2400; fi
T=${TEST_TIMEOUT:-$DEFT}; RT=${RUN_TIMEOUT:-$DEFRT}; TJ=${TEST_JOBS:-$DEFJ}
# (a regex must not start with "-": ctest would take it for an option)
SETUP='[-](mkdir|fdf-setup|files-setup)$'
LATE='(\[verify\]|_verify|[-]files-cleanup)$'
ck() { echo "$(date +%H:%M:%S) $*" | tee -a "$BLD/ctest_checkpoint.txt"; }
: > "$BLD/ctest_checkpoint.txt"
rm -f "$BLD"/ctest_pass_*.log
LOGS=""

# Always start from empty run folders: several tests stop before SCF
# convergence, and a leftover .DM file would change their result.
find "$BLD/Tests" "$BLD/Util" -type d -name '*_omp1' -prune -exec rm -rf {} + 2>/dev/null

pass() {  # pass <id> <description> <ctest args...>
  local id=$1 what=$2 rc; shift 2
  ck "pass $id ($what) started"
  timeout "$RT" ctest --timeout "$T" -FA '.*' "$@" > "$BLD/ctest_pass_$id.log" 2>&1
  rc=$?
  LOGS="$LOGS $BLD/ctest_pass_$id.log"
  [ $rc -eq 124 ] && ck "pass $id KILLED by RUN_TIMEOUT=${RT}s"
  if ! grep -qE 'tests passed' "$BLD/ctest_pass_$id.log"; then
    ck "pass $id did not run: $(head -1 "$BLD/ctest_pass_$id.log")"
    exit 2
  fi
  ck "pass $id done rc=$rc: $(grep -E 'tests passed' "$BLD/ctest_pass_$id.log")"
}

# Last known status of every step executed so far: "<status> <name>" lines
status() {
  cat $LOGS | awk '
    /^ *[0-9]+\/[0-9]+ Test +#[0-9]+: / {
      name=$4; st=($0 ~ / Passed +[0-9.]+ sec/) ? "ok" : "bad"; last[name]=st }
    END { for (n in last) print last[n], n }'
}
# ctest -R regex that matches exactly the steps that are currently failed
failed_regex() {
  status | awk '$1=="bad"{print $2}' | sed -E 's/[][()+*?^$|\\.]/\\&/g' | paste -sd'|' | sed -E 's/^(.+)$/^(\1)$/'
}

pass A "serial setup"  -j 1     -R "$SETUP"
pass B "parallel runs" -j "$TJ" -E "$SETUP|$LATE"
for r in R1 R2; do
  rx=$(failed_regex)
  [ -z "$rx" ] && break
  pass $r "serial re-run of failed steps" -j 1 -R "$rx"
done
pass C "serial verify" -j 1     -R "$LATE"

status | awk '$1=="bad"{print $2}' | sort -u > ctest_failed.txt
grep -vE '^\s*(#|$)' "$REPO/tests/known_deviations.txt" 2>/dev/null | tr -d '\r' | sort -u > ctest_known.txt
# The list holds the names of the OpenMP variant ("..._omp1[verify]"); in the
# MPI variant the same test is called "..._mpi<N>_omp1[verify]".
: > ctest_unexpected.txt; : > ctest_expected.txt
while read -r t; do
  if grep -qxF "$(echo "$t" | sed -E 's/_mpi[0-9]+(_omp[0-9]+)/\1/')" ctest_known.txt; then
    echo "$t" >> ctest_expected.txt
  else
    echo "$t" >> ctest_unexpected.txt
  fi
done < ctest_failed.txt
{
  echo "SIESTA test suite summary ($(date +%Y-%m-%d))"
  echo "  steps executed        : $(status | wc -l)"
  echo "  passed                : $(status | grep -c '^ok ')"
  echo "  known deviations      : $(wc -l < ctest_expected.txt)"
  echo "  unexpected failures   : $(wc -l < ctest_unexpected.txt)"
  sed 's/^/    known:      /' ctest_expected.txt
  sed 's/^/    UNEXPECTED: /' ctest_unexpected.txt
} | tee ctest_summary.txt
[ -s ctest_unexpected.txt ] && exit 1
exit 0
