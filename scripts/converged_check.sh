#!/usr/bin/env bash
# Converged cross-check for the SIESTA tests whose reference runs stop before
# SCF convergence (15-20 iterations with SCF.MustConverge F). Their final
# numbers depend on rounding, so they differ between compilers and BLAS
# libraries. Here the same inputs are run until the SCF cycle converges with
# SIESTA's default criteria (dDmax < 1e-4 and dHmax < 1e-3 eV), which gives a
# number that can be compared between builds.
#
#   converged_check.sh <siesta command> <SIESTA Tests dir> <work dir>
# Works in MSYS2 (Windows build) and in Linux/WSL (reference build). For the
# MPI variant give the whole command, e.g. "mpiexec -n 2 /path/to/siesta.exe",
# and limit how many tests run at once with PARALLEL (processes x PARALLEL
# should not exceed the number of physical cores).
#
# The tests run side by side (one thread each). Guards against endless runs:
# at most MAXSCF iterations (default 3000) and TEST_TIMEOUT seconds (default
# 900) per test. A test that hits a limit is not an error of this script: it is
# reported as NOT_CONVERGED / TIMEOUT together with the energy of its last SCF
# step and the spread of the energy over the last 50 steps, so that it can
# still be judged.
#
# Output, one line per test:
#   name   E_KS (eV)   SCF steps   status   spread of E_KS over last 50 steps
# A name ending in ":H" is the same input with SCF.Mix forced to Hamiltonian.
set -uo pipefail
SIESTA_CMD=$1; T=$(cd "$2" && pwd); W=$3
export SIESTA_PS_PATH=$T/Pseudos OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
TESTS=${TESTS:-"02.SpinPolarization/fe_spin 02.SpinPolarization/fe_spin_directphi 02.SpinPolarization/fe_noncol_gga 02.SpinPolarization/fe_noncol_kp 02.SpinPolarization/fe_noncol_sp 03.SpinOrbit/FePt-X-X 04.SCFMixing/chargemix 04.SCFMixing/chargemix:H"}
rm -rf "$W"; mkdir -p "$W"

run_one() {
  local item=$1 g n v d out rc e steps st spread
  g=${item%/*}; n=${item#*/}; v=""
  case $n in *:H) n=${n%:H}; v=_H;; esac
  d=$W/$g/$n$v; mkdir -p "$d/run"; cp "$T/$g"/*.fdf "$d/"
  # In fdf the first definition wins, so the overrides go before the include.
  {
    echo "MaxSCFIterations   ${MAXSCF:-3000}"
    echo "SCF.MustConverge   F"
    echo "DM.MixingWeight    0.05"
    echo "SCF.Mixer.Weight   0.05"
    echo "SCF.Mixer.History  8"
    [ -n "$v" ] && echo "SCF.Mix            Hamiltonian"
    echo "%include ../$n.fdf"
  } > "$d/conv.fdf"
  ( cd "$d/run" && timeout "${TEST_TIMEOUT:-900}" $SIESTA_CMD -out "$n.out" ../conv.fdf >/dev/null 2>&1 )
  rc=$?
  out=$d/run/$n.out
  e=$(grep -E '^ +scf: +[0-9]+' "$out" 2>/dev/null | tail -1 | awk '{print $4}')
  steps=$(grep -cE '^ +scf: +[0-9]+' "$out" 2>/dev/null)
  spread=$(grep -E '^ +scf: +[0-9]+' "$out" 2>/dev/null | tail -50 | awk 'NR==1{lo=hi=$4} {if($4<lo)lo=$4; if($4>hi)hi=$4} END{printf "%.6f", hi-lo}')
  if   [ $rc -eq 124 ]; then st=TIMEOUT
  elif grep -q 'SCF cycle converged' "$out" 2>/dev/null; then st=converged
  elif [ $rc -ne 0 ]; then st="FAILED(rc=$rc)"
  else st=NOT_CONVERGED; fi
  printf "%-22s %16s %6s  %-14s %s\n" "$n${v:+:H}" "${e:-n/a}" "$steps" "$st" "$spread" > "$d/result.txt"
}

running=0
for item in $TESTS; do
  run_one "$item" &
  running=$((running+1))
  if [ "${PARALLEL:-0}" -gt 0 ] && [ "$running" -ge "$PARALLEL" ]; then
    wait -n; running=$((running-1))
  fi
done
wait
for item in $TESTS; do
  g=${item%/*}; n=${item#*/}; v=""; case $n in *:H) n=${n%:H}; v=_H;; esac
  cat "$W/$g/$n$v/result.txt"
done
echo "[converged_check finished]"
