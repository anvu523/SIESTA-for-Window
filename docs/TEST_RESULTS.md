# Test results

Build under test: SIESTA 5.4.2 + the patches in this repository, built from
scratch with `scripts/build_all.sh` on Windows 11 (MSYS2 UCRT64, gfortran
16.2.0, OpenBLAS 0.3.34, `-O3 -march=x86-64-v2`), 14 December 2026.

## 1. SIESTA test suite (`scripts/4_test.sh`)

The script runs SIESTA's own ctest suite and compares the results with the
reference outputs shipped in the SIESTA tarball, using SIESTA's own comparison
script and tolerances.

| | |
|---|---|
| ctest steps executed | 679 |
| passed | 674 |
| failed, explained below | 5 |
| failed, unexplained | **0** |

What the 679 steps are:

- 203 program runs: 132 `siesta` runs (basis sets, pseudopotentials, spin
  polarisation, spin-orbit, SCF mixing, bands, DOS, force constants, geometry
  optimisation, molecular dynamics, functionals incl. libxc and DFT-D3,
  electronic properties, solvers, file I/O incl. NetCDF, TDDFT, TranSiesta,
  Wannier90, Lua), 2 `tbtrans` runs, 7 utility programs and 62 unit tests of
  the bundled libraries (libfdf, xmlf90, libpsml, libgridxc, the DFT-D3 stack,
  the Wannier90 driver);
- 141 verification steps that compare energies, forces, stresses and charges
  with the reference files: **136 pass**, 5 do not (next section);
- 335 setup and cleanup steps (creating folders, copying inputs).

Not run: the 8 QM/MM driver tests (`siesta_qmmm`), because the driver cannot
work on Windows (see "Not available" in the README).

### The 5 verification steps that do not pass

`fe_spin`, `fe_spin_directphi`, `fe_noncol_gga`, `fe_noncol_sp` (bulk and
cluster iron, collinear and non-collinear spin) and `FePt-X-X` (spin-orbit).
With a build tuned for the build machine (`SIESTA_MARCH=native`) `fe_noncol_kp`
and `chargemix` join them, which already shows how fragile these seven are.

These inputs set `MaxSCFIterations` to 15 or 20 with `SCF.MustConverge F`: the
runs are **stopped long before the SCF cycle converges**. The energy is still
changing by several eV per iteration when they stop, so the last digits depend
on floating-point rounding, i.e. on the compiler and the BLAS library. The
official Linux build (conda-forge SIESTA 5.4.2, GNU 14.3) misses the same
reference values by a similar amount:

| Test | Etot in reference file | Windows build | Linux build |
|---|---|---|---|
| fe_spin | -1762.158665 | -1762.168591 | -1762.176257 |
| fe_spin_directphi | -1761.037823 | -1761.054611 | -1761.069022 |
| fe_noncol_gga | -2347.344271 | -2347.334588 | -2347.327008 |
| fe_noncol_sp | -2326.626274 | -2326.631669 | -2326.631908 |
| FePt-X-X (Ebs) | -125.261762 | -125.247857 | -125.146995 |

(eV; Windows numbers in this table are from the `native` build.)

### Converged cross-check (`scripts/converged_check.sh`)

To compare these seven inputs properly, the script runs them **until the SCF
cycle converges** (SIESTA's default criteria) with both builds. The energies
then agree to about 0.0001 eV, which is the level of the convergence criterion
itself:

| Test | Windows build (eV) | Linux build (eV) | Difference (eV) |
|---|---|---|---|
| fe_spin | -2327.875542 | -2327.875706 | 0.00016 |
| fe_spin_directphi | -2327.875675 | -2327.875645 | 0.00003 |
| fe_noncol_gga | -2348.553000 | -2348.552935 | 0.00007 |
| fe_noncol_kp | -2328.684241 | -2328.684237 | 0.00000 |
| fe_noncol_sp | -2328.934140 | -2328.934129 | 0.00001 |
| FePt-X-X | -2233.371772 | -2233.371731 | 0.00004 |
| chargemix (charge mixing, as in the test) | -2247.327570 | -2247.327633 | 0.00006 |
| chargemix (Hamiltonian mixing) | -2327.744624 | -2327.744623 | 0.00000 |

All eight runs converged on both platforms. (Compare with the reference values
above: the `fe_spin` reference run, for example, stops more than 500 eV above
its converged energy.)

## 2. Standalone package

Run with `PATH` reduced to the package's `bin` folder and the Windows system
folders (no MSYS2 on the machine's path):

| Check | Result |
|---|---|
| every `.exe` resolves all DLLs from the package or Windows | 88 of 88 |
| H2O molecule, LDA | Total = -466.100834 eV (Linux build: -466.1008 eV) |
| Graphene 48 atoms, 3x3x1 k-points, 6 threads | Total = -7454.965900 eV (Linux build: -7454.965900 eV) |
| Lua script driving a run (flook) | completes, "Lua support" active |
| NetCDF output (`write_ncdf` test input) | completes, writes 10 `.nc` files |
| `tbtrans.exe --help` | runs |

## 3. Known limitations

- No MPI, hence no ScaLAPACK / ELPA / ELSI / PEXSI solvers.
- `siesta_qmmm` and `QMMM.Driver.Type pipe` stop with an error on Windows.
- The i-PI socket interface was ported to Winsock and compiles and links, but
  no test in the suite exercises it; treat it as untested.
- The test suite was run with one OpenMP thread per test, as SIESTA's suite
  does by default. Multi-threaded runs were checked only on the H2O and
  graphene cases above.
