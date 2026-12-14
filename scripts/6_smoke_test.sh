#!/usr/bin/env bash
# Run the standalone package the way a user would: with PATH reduced to the
# package's bin folder and the Windows system folders (plus Microsoft MPI for
# the MPI variant), i.e. without MSYS2. Two small calculations are compared
# with the energies of the Linux build.
set -uo pipefail
source "$(dirname "$0")/env.sh"
[ -x "$DIST/bin/siesta.exe" ] || { echo "ERROR: no package in $DIST (run 5_package.sh)" >&2; exit 1; }
RUN=$WORK/smoke$VSUFFIX
rm -rf "$RUN"; mkdir -p "$RUN"
SYS="$(cygpath -u "$SYSTEMROOT")/System32:$(cygpath -u "$SYSTEMROOT")"
CLEAN="$(cygpath -u "$DIST")/bin:$SYS"
NP=${MPI_TEST_PROCS:-4}
if [ "$SIESTA_VARIANT" = mpi ]; then
  CLEAN="$CLEAN:$MSMPI_DIR"; LAUNCH="mpiexec -n $NP"; THREADS=1
else
  LAUNCH=""; THREADS=4
fi
bad=0
run() {  # run <tag> <input> <expected total energy (eV)> [extra fdf lines]
  local tag=$1 fdf=$2 want=$3 extra=${4:-} d=$RUN/$1 got rc
  mkdir -p "$d"
  cp "$SRC"/Tests/Pseudos/{H,O,Si}.psf "$d/"
  { printf '%b\n' "$extra"; cat "$REPO/tests/smoke/$fdf"; } > "$d/in.fdf"
  ( cd "$d" && env -i SYSTEMROOT="$SYSTEMROOT" PATH="$CLEAN" OMP_NUM_THREADS=$THREADS \
      $LAUNCH siesta.exe in.fdf > out.txt 2> err.txt )
  rc=$?
  got=$(grep -E '^siesta: +Total =' "$d/out.txt" | tail -1 | awk '{print $4}')
  if [ $rc -eq 0 ] && grep -q 'Job completed' "$d/out.txt" &&
     awk -v a="${got:-0}" -v b="$want" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d < 0.002) }'; then
    echo "   ok    $tag: Total = $got eV"
  else
    echo "   FAIL  $tag: rc=$rc Total = ${got:-none} eV (expected $want); see $d"; bad=1
  fi
}
echo ">>> Smoke test of $DIST"
run h2o h2o.fdf -466.103391
run si8 si8.fdf -862.543621
if [ "$SIESTA_VARIANT" = mpi ]; then
  run h2o-elsi-elpa h2o.fdf -466.103391 'SolutionMethod elsi\nELSI.Solver elpa'
  # (PEXSI is a pole expansion: its energy is close to, not equal to, the
  # diagonalisation result)
  run h2o-elsi-pexsi h2o.fdf -466.103391 'SolutionMethod elsi\nELSI.Solver pexsi'
fi
run h2o-cdf h2o.fdf -466.103391 'CDF.Save T\nSaveRho T'
if [ -s "$RUN/h2o-cdf/h2o.nc" ]; then
  echo "   ok    h2o.nc written ($(stat -c %s "$RUN/h2o-cdf/h2o.nc") bytes)"
else
  echo "   FAIL  no h2o.nc"; bad=1
fi
if [ "$SIESTA_VARIANT" = mpi ]; then
  # The same file, written by all processes together (NetCDF parallel I/O):
  # apart from the time stamp its contents must equal the file above, which
  # the first process wrote alone. (ncdump comes from MSYS2; it is only used
  # for this comparison.)
  run h2o-cdf-mpi h2o.fdf -466.103391 'CDF.Save T\nSaveRho T\nCDF.MPI T'
  dump() { ncdump -p 7,12 "$RUN/$1/h2o.nc" | grep -v ':time = '; }
  if [ -s "$RUN/h2o-cdf-mpi/h2o.nc" ] && dump h2o-cdf > "$RUN/cdf.cdl" && dump h2o-cdf-mpi > "$RUN/cdf-mpi.cdl" &&
     cmp -s "$RUN/cdf.cdl" "$RUN/cdf-mpi.cdl"; then
    echo "   ok    h2o.nc written in parallel (CDF.MPI) has the same contents ($(wc -l < "$RUN/cdf.cdl") lines compared)"
  else
    echo "   FAIL  h2o.nc written in parallel differs from the serially written file"; bad=1
  fi
fi
exit $bad
