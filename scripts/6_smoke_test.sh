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
# ---------------------------------------------------------------------------
# The other programs of the package.
TO=/usr/bin/timeout   # (full path: PATH below does not contain MSYS2)
# (TEMP and TMP: Windows always sets them; some programs keep scratch files there)
mkdir -p "$RUN/tmp"; TMPW=$(cygpath -w "$RUN/tmp")
clean() { env -i SYSTEMROOT="$SYSTEMROOT" PATH="$CLEAN" TEMP="$TMPW" TMP="$TMPW" OMP_NUM_THREADS=1 "$@"; }
near() { awk -v a="${1:-x}" -v b="$2" -v t="$3" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(a == a + 0 && d < t) }'; }

# 1. Every program must start. Each one is run once in an empty folder with
#    nothing on its standard input; most of them then stop with a message of
#    their own, which is fine, and one that is still running after 20 s (a
#    socket server waiting for its client) has started too and is stopped. A
#    program whose DLLs are not all in the package does not get that far:
#    Windows refuses to load it.
S=$RUN/start; mkdir -p "$S"; n=0; broken=""; waiting=""
for exe in "$DIST"/bin/*.exe; do
  name=$(basename "$exe" .exe); n=$((n+1)); mkdir -p "$S/$name"
  ( cd "$S/$name" && clean $TO -k 5 20 "$exe" < /dev/null > out.txt 2> err.txt )
  rc=$?
  if grep -q 'error while loading shared libraries' "$S/$name/err.txt"; then
    broken="$broken $name(DLL-missing)"
  elif [ $rc -eq 127 ] && [ ! -s "$S/$name/out.txt" ] && [ ! -s "$S/$name/err.txt" ]; then
    broken="$broken $name(did-not-start)"
  elif [ $rc -eq 124 ] || [ $rc -eq 137 ]; then
    waiting="$waiting $name"
  fi
done
if [ $n -gt 0 ] && [ -z "$broken" ]; then
  echo "   ok    all $n programs in bin start${waiting:+ (stopped after 20 s:$waiting)}"
else
  echo "   FAIL  of $n programs in bin, these do not start:$broken; see $S"; bad=1
fi

# 2. Converters for viewing results (VESTA, XCrySDen, ...), fed with the
#    structure (h2o.XV) and charge density (h2o.RHO) of one more water run.
#    The answers on standard input are what a user would type at the prompts.
run h2o-rho h2o.fdf -466.103391 'SaveRho T'
T=$RUN/tools; mkdir -p "$T"
cp "$RUN/h2o-rho/h2o.XV" "$RUN/h2o-rho/h2o.RHO" "$T/" ||
  { echo "   FAIL  the h2o-rho run left no h2o.XV or h2o.RHO"; bad=1; }
conv() {  # conv <program> <answers>
  printf '%b' "$2" | ( cd "$T" && clean $TO -k 5 120 "$DIST/bin/$1.exe" > "$1.log" 2>&1 )
}

#    xv2xsf: structure. The cell (8 Ang) and the first H atom must come back.
conv xv2xsf 'h2o\n'
if [ -s "$T/h2o.XSF" ] && awk '
     /PRIMVEC/   { getline; a = $1 }
     /PRIMCOORD/ { getline; n = $1; getline; getline; x = $2; y = $3 }
     END { exit !(n == 3 && a > 7.9999 && a < 8.0001 && x > 0.7569 && x < 0.7571 && y > 0.5859 && y < 0.5861) }
     ' "$T/h2o.XSF"; then
  echo "   ok    xv2xsf: cell and atom positions of h2o.XV are in the XSF file"
else
  echo "   FAIL  xv2xsf: h2o.XSF is missing or does not hold the structure; see $T/xv2xsf.log"; bad=1
fi
mv -f "$T/h2o.XSF" "$T/h2o.structure.xsf" 2>/dev/null   # (rho2xsf writes the same name)

#    grid2cube and rho2xsf: charge density. Summed over the cell it must give
#    the 8 valence electrons of the water molecule.
conv grid2cube 'h2o\nrho\n0.0 0.0 0.0\n1\nunformatted\n'
q=$(awk '
  NR == 3 { nat = $1 }  NR == 4 { v = $2 }  NR == 5 { v *= $3 }  NR == 6 { v *= $4 }
  NR > 6 + nat { for (i = 1; i <= NF; i++) s += $i }
  END { printf "%.4f", s * v }' "$T/h2o.RHO.cube" 2>/dev/null)
if near "$q" 8 0.002; then
  echo "   ok    grid2cube: density in the cube file sums to $q electrons"
else
  echo "   FAIL  grid2cube: density sums to ${q:-nothing} electrons (expected 8); see $T/grid2cube.log"; bad=1
fi

#    (box = the cell, 61 points per side: with the repeated end points left
#    out these are the 60 mesh points of the calculation)
rm -f "$T/h2o.XSF"   # (it would ask before overwriting one)
conv rho2xsf 'h2o\nA\n0 0 0\n8 0 0\n0 8 0\n0 0 8\n61 61 61\nRHO\nBYE\n'
q=$(awk -v bohr=0.529177 '
  /BEGIN_DATAGRID_3D/ { getline; n1 = $1; n2 = $2; n3 = $3; getline
                        getline; vol = $1; getline; vol *= $2; getline; vol *= $3; on = 1; k = 0; next }
  /END_DATAGRID_3D/   { on = 0 }
  on { for (i = 1; i <= NF; i++) {
         if (k % n1 < n1 - 1 && int(k / n1) % n2 < n2 - 1 && int(k / (n1 * n2)) < n3 - 1) s += $i
         k++ } }
  END { if (n1 > 1 && n2 > 1 && n3 > 1)
          printf "%.4f", s * vol / (bohr * bohr * bohr) / ((n1 - 1) * (n2 - 1) * (n3 - 1)) }' "$T/h2o.XSF" 2>/dev/null)
if near "$q" 8 0.002; then
  echo "   ok    rho2xsf: density in the XSF file sums to $q electrons"
else
  echo "   FAIL  rho2xsf: density sums to ${q:-nothing} electrons (expected 8); see $T/rho2xsf.log"; bad=1
fi

# 3. Two SIESTA processes at once. The FmixMD driver, an example of the
#    "SIESTA as a subroutine" interface over pipes that comes with SIESTA,
#    starts two instances in one folder at the same moment (a fast and a
#    converged calculation of a water molecule) and asks both for energy and
#    forces at every step of a short molecular dynamics run.
F=$RUN/fmixmd; mkdir -p "$F"
cp "$SRC"/Util/SiestaSubroutine/FmixMD/{driver.dat,h2o.fast.fdf,h2o.conv.fdf} "$SRC"/Tests/Pseudos/{H,O}.psf "$F/"
( cd "$F" && clean $TO -k 5 900 "$DIST/bin/fmixmd-driver.exe" < driver.dat > driver.out 2> driver.err )
rc=$?
set -- $(grep 'siesta_forces: energy' "$F/driver.out" 2>/dev/null | head -2 | awk '{print $NF}')
if [ $rc -eq 0 ] && near "${1:-}" -459.738131 0.002 && near "${2:-}" -466.387069 0.002 &&
   grep -q 'sample: Et' "$F/driver.out"; then
  echo "   ok    fmixmd-driver: two SIESTA instances at once, energies $1 and $2 eV"
else
  echo "   FAIL  fmixmd-driver: rc=$rc, energies ${1:-none} and ${2:-none} eV (expected -459.738131 and -466.387069); see $F"; bad=1
fi
exit $bad
