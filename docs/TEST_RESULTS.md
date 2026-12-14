# Test results

Builds under test: SIESTA 5.4.2 + the patches in this repository, built with
`scripts/build_all.sh` on Windows 11 (MSYS2 UCRT64, gfortran 16.2.0, OpenBLAS
0.3.34, `-O3 -march=x86-64-v2`), 14 December 2026. The MPI variant
additionally uses Microsoft MPI 10.1.12498.52 (MSYS2 `msmpi` 10.1.1 SDK), ScaLAPACK
2.2.3, the ELSI version that SIESTA 5.4.2 downloads (2.12.0, with its internal
ELPA 2020.05.001, PEXSI, SuperLU_DIST and PT-SCOTCH), and HDF5 2.3.0,
NetCDF-C 4.10.1 and NetCDF-Fortran 4.6.4 built with parallel I/O by
`scripts/2b_netcdf_parallel.sh`.

## 1. SIESTA test suite (`scripts/4_test.sh`)

The script runs SIESTA's own ctest suite and compares the results with the
reference outputs shipped in the SIESTA tarball, using SIESTA's own comparison
script and tolerances.

| | OpenMP variant | MPI variant (4 processes per run) |
|---|---|---|
| ctest steps executed | 695 | 781 |
| passed | 690 | 775 |
| failed, explained below | 5 | 6 (the same five, and one PEXSI test) |
| failed, unexplained | **0** | **0** |

What the steps are:

| | OpenMP | MPI |
|---|---|---|
| `siesta` runs (basis sets, pseudopotentials, spin polarisation, spin-orbit, SCF mixing, bands, DOS, force constants, geometry optimisation, molecular dynamics, functionals incl. libxc and DFT-D3, electronic properties, solvers, file I/O incl. NetCDF, TDDFT, TranSiesta, Wannier90, Lua) | 132 | 139 |
| `tbtrans` runs | 2 | 2 |
| QM/MM driver runs (`siesta_qmmm` + `siesta` talking through emulated FIFOs) | 8 | 8 |
| ELSI's own solver tests (ELPA, OMM, NTPoly, PEXSI, LAPACK) | – | 44 |
| MPI / BLACS / PBLAS probes | – | 5 |
| utility programs and unit tests of the bundled libraries (libfdf, xmlf90, libpsml, libgridxc, the DFT-D3 stack, the Wannier90 driver) | 69 | 75 |
| verification steps that compare energies, forces, stresses and charges with the reference files | 149 (144 pass) | 156 (150 pass) |
| setup and cleanup steps (creating folders, copying inputs) | 335 | 352 |

The seven additional `siesta` runs of the MPI variant are the solver tests
that need MPI: `sih-elsi`, `si-qdot-elsi-elpa`, `si-qdot-elsi-elpa-1stage`
(ELSI with ELPA), `si-qdot-elsi-pexsi` (ELSI with PEXSI), `si-qdot-elpa-native`,
`si-qdot-elpa-native-1stage` (SIESTA's own `diag-algorithm elpa-*` interface,
using the ELPA inside ELSI) and `si-qdot-pexsi-native` (SIESTA's own PEXSI
interface, using the PEXSI inside ELSI). All of them except the last one pass
their verification step (see below), as do the other solver tests, which here
run on 4 processes (`si_default`, `si_mrrr`, `si_procy`, `si_omm1`, `si_omm2`,
`si_on`). The two PEXSI runs are 1359-atom calculations and take about two and
three minutes on 4 processes.

In the MPI suite the QM/MM driver itself is a serial program; the `siesta`
process it talks to is the MPI build.

### The 5 verification steps that do not pass

`fe_spin`, `fe_spin_directphi`, `fe_noncol_gga`, `fe_noncol_sp` (bulk and
cluster iron, collinear and non-collinear spin) and `FePt-X-X` (spin-orbit),
in both variants. With a build tuned for the build machine
(`SIESTA_MARCH=native`) `fe_noncol_kp` and `chargemix` join them, which already
shows how fragile these seven are.

These inputs set `MaxSCFIterations` to 15 or 20 with `SCF.MustConverge F`: the
runs are **stopped long before the SCF cycle converges**. The energy is still
changing by several eV per iteration when they stop, so the last digits depend
on floating-point rounding, i.e. on the compiler, the BLAS library and the
number of processes. The official Linux build (conda-forge SIESTA 5.4.2, GNU
14.3) misses the same reference values by a similar amount:

| Test | Etot in reference file | Windows build | Linux build |
|---|---|---|---|
| fe_spin | -1762.158665 | -1762.168591 | -1762.176257 |
| fe_spin_directphi | -1761.037823 | -1761.054611 | -1761.069022 |
| fe_noncol_gga | -2347.344271 | -2347.334588 | -2347.327008 |
| fe_noncol_sp | -2326.626274 | -2326.631669 | -2326.631908 |
| FePt-X-X (Ebs) | -125.261762 | -125.247857 | -125.146995 |

(eV; Windows numbers in this table are from an OpenMP `native` build.)

### The PEXSI verification step that does not pass (MPI variant)

`si-qdot-pexsi-native` runs and finishes normally, but its verification step
cannot succeed with the files that ship with SIESTA 5.4.2: the input sets
`MaxSCFIterations 1`, while the reference output holds three SCF steps, so the
energies that are compared belong to different steps. The numbers themselves
agree. The first SCF step of the test run, and a run of the same input with
three steps, compared with the reference file:

| SCF step | E_KS in reference file (eV) | Windows build, 4 processes (eV) |
|---|---|---|
| 1 | -110998.983964 | -110998.983941 |
| 2 | -111073.078403 | -111073.078380 |
| 3 | -111088.420575 | -111088.420552 |

The companion test `si-qdot-elsi-pexsi` (the same system through ELSI) passes
its verification step.

### Converged cross-check (`scripts/converged_check.sh`)

To compare these seven inputs properly, the script runs them **until the SCF
cycle converges** (SIESTA's default criteria). The energies of the two Windows
variants and of the Linux build then agree to about 0.0001 eV, which is the
level of the convergence criterion itself:

| Test | Windows, OpenMP (eV) | Windows, MPI, 2 processes (eV) | Linux (eV) | Largest difference (eV) |
|---|---|---|---|---|
| fe_spin | -2327.875542 | -2327.875671 | -2327.875706 | 0.00016 |
| fe_spin_directphi | -2327.875675 | -2327.875627 | -2327.875645 | 0.00005 |
| fe_noncol_gga | -2348.553000 | -2348.552983 | -2348.552935 | 0.00007 |
| fe_noncol_kp | -2328.684241 | -2328.684222 | -2328.684237 | 0.00002 |
| fe_noncol_sp | -2328.934140 | -2328.934125 | -2328.934129 | 0.00002 |
| FePt-X-X | -2233.371772 | -2233.371746 | -2233.371731 | 0.00004 |
| chargemix (charge mixing, as in the test) | -2247.327570 | -2247.327561 | -2247.327633 | 0.00007 |
| chargemix (Hamiltonian mixing) | -2327.744624 | -2327.744624 | -2327.744623 | 0.00000 |

All eight runs converged with all three builds. (Compare with the reference
values above: the `fe_spin` reference run, for example, stops more than 500 eV
above its converged energy.)

## 2. Interfaces that are not covered by the ctest suite

Checked by hand with the example programs that ship with SIESTA:

| Interface | Check | Result |
|---|---|---|
| SIESTA as a subroutine through pipes (`fsiesta_pipes`, `Util/SiestaSubroutine/SimpleTest`, `pipes_serial`) | the driver starts `siesta.exe`, sends two geometries, receives energy, forces and stress, stops SIESTA | completes; no process left behind |
| SIESTA as a subroutine through sockets (`fsiesta_sockets`, `sockets_serial`; this exercises the Winsock port of `sockets.c`) | same two geometries | completes; forces identical to the pipes run |
| `libsiestaqmmm` (`Util/libsiestaqmmm/sample_driver`) | one single-step call, then a second run of five steps that creates the pipes again under the same names | completes, energies decrease step by step |
| QM/MM driver starting SIESTA itself (`LaunchSiesta T`) | WaterDimer input | same energies as the suite's WaterDimer run, in which the two programs are started separately |
| Portable replacements of the shell commands (`mkdir_p`, `copy_files`, `append_file`, `remove_file` in `posix_calls`, patch 0008) | small test program, both copies of the module: nested folder, folder that exists already, folder name with a space; copies with wildcards and with names that match nothing; copy without and with overwriting; append; delete | all as expected (on Windows; elsewhere the procedures run the original Unix commands) |
| Local IP address for socket connections from other machines (`win32_local_ip`, replaces `ifconfig \| awk`) | called from a test program | returns the IPv4 address of the PC |
| NetCDF library with parallel I/O (MPI variant) | test program in which 1 and 4 processes write one variable together, also on a file that one process created beforehand, as SIESTA does | every process's part is in the file |
| SIESTA writing its NetCDF file in parallel (`CDF.Save T`, `SaveRho T`, `CDF.MPI T`, 4 processes; needs patch 0009) | full dump of the file (matrices, grids, settings; 29565 lines) compared with the file that the first process writes alone (`CDF.MPI F`) | identical apart from the time stamp. Without patch 0009 only a quarter of each grid was written |
| PEXSI on a small system (H2O, `SolutionMethod elsi`, `ELSI.Solver pexsi`, 4 processes) | total energy | -466.103312 eV; diagonalisation gives -466.103391 eV (PEXSI is an approximation whose default settings target large systems) |

## 3. Standalone packages

Run with `PATH` reduced to the package's `bin` folder and the Windows system
folders (plus the Microsoft MPI folder for the MPI package); no MSYS2 on the
path:

| Check | OpenMP package | MPI package |
|---|---|---|
| every `.exe` resolves all DLLs from the package or Windows (the MPI package also from Microsoft MPI) | 88 of 88 | 94 of 94 |
| H2O molecule, LDA | Total = -466.103391 eV (4 threads) | -466.103391 eV (4 processes) |
| the same with `SolutionMethod elsi`, `ELSI.Solver elpa` | – | -466.103391 eV (4 processes) |
| the same with `SolutionMethod elsi`, `ELSI.Solver pexsi` | – | -466.103312 eV (4 processes) |
| the same with `CDF.Save T`, `SaveRho T` | -466.103391 eV, `h2o.nc` written | -466.103391 eV, `h2o.nc` written |
| the same with `CDF.MPI T` in addition | – | -466.103391 eV; `h2o.nc` has the same contents as the file of the row above |
| bulk Si, 8 atoms, 3x3x3 k-points | Total = -862.543621 eV (4 threads, 11 s) | -862.543621 eV (4 processes, 8 s) |

The energy and NetCDF checks of this table are repeated by
`scripts/6_smoke_test.sh` after every packaging; the DLL check is part of
`scripts/5_package.sh`.

In the build tree the same silicon input gives -862.543621 eV with 1, 2, 4 and
6 MPI processes. Checks made on the previous OpenMP package (same compiler and
libraries, built before the pipe emulation was added): graphene (48 atoms,
3x3x1 k-points, 6 threads) Total = -7454.965900 eV, identical to the Linux
build; a Lua script driving a run (flook); NetCDF output (`write_ncdf` test
input, 10 `.nc` files).

## 4. Known limitations

- No GPU code paths of ELPA, no external ELPA library, no CheSS (see the
  README for the reasons).
- SIESTA's native PEXSI interface (`SolutionMethod pexsi`) stops with "Bad DM
  normalization" for the H2O molecule used in the smoke test with default
  PEXSI settings (Tr[D*S] = 8.00016 instead of 8); the 1359-atom test of the
  suite runs correctly. This was not compared with a Linux PEXSI build.
- With ELSI and k-points SIESTA requires the number of MPI processes to be a
  multiple of (number of k-points x spin components); this is a SIESTA rule,
  not a Windows one.
- Microsoft MPI keeps waiting processes busy. When the PC is oversubscribed
  (more busy processes than physical cores) MPI runs can become slower by
  orders of magnitude: during the first MPI test run three tests exceeded
  their time limit while other heavy jobs were running on the machine, and
  each passed in 5-13 s when repeated on the idle machine. `scripts/4_test.sh`
  therefore runs only two MPI tests side by side by default (`TEST_JOBS`).
- In the pipe and socket interfaces `siesta.exe` is started directly instead
  of through a Unix shell line; a launcher command given by the calling
  program is passed to `cmd.exe` unchanged.
- The i-PI socket protocol was exercised only through SIESTA's own
  `fsiesta_sockets` driver (inet sockets on localhost), not with i-PI itself.
- The test suite was run with one OpenMP thread per test, as SIESTA's suite
  does by default. Multi-threaded runs were checked only on the cases in
  section 3.
