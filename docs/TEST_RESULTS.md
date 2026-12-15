# Test results

Builds under test: SIESTA 5.4.2 + the patches in this repository, built with
`scripts/build_all.sh` on Windows 11 (MSYS2 UCRT64, gfortran 16.2.0, OpenBLAS
0.3.34, `-O3 -march=x86-64-v2`), 14 December 2026. The MPI variant
additionally uses Microsoft MPI 10.1.12498.52 (MSYS2 `msmpi` 10.1.1 SDK), ScaLAPACK
2.2.3, the ELSI version that SIESTA 5.4.2 downloads (2.12.0, with its internal
ELPA 2020.05.001, PEXSI, SuperLU_DIST and PT-SCOTCH), and HDF5 2.3.0,
NetCDF-C 4.10.1 and NetCDF-Fortran 4.6.4 built with parallel I/O by
`scripts/2b_netcdf_parallel.sh`.

Patches 0010 to 0013 and the socket-file part of patch 0002 were added on 15
December 2026. Sections 3 and 4 describe the packages built that day (patch
0013 came last: the driver cases of section 4 were repeated with it); the
numbers of section 1 are from the build of the day before. GitHub Actions
runs the suite again on every push (see the badge in the README).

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
| every program of `bin` started once in an empty folder with nothing on its standard input | all 88 start (most then stop with a message of their own) | all 94 start |
| `xv2xsf`, `grid2cube`, `rho2xsf` on the water run | cell and positions correct; the density of both files sums to 8.0000 electrons | the same |
| `fmixmd-driver`: two SIESTA instances started at the same moment in one folder and driven through pipes (needs patch 0010) | first energies -459.738131 and -466.387069 eV, as in the Linux build | the same |

All checks of this table except the first are repeated by
`scripts/6_smoke_test.sh` after every packaging; the DLL check is part of
`scripts/5_package.sh`.

In the build tree the same silicon input gives -862.543621 eV with 1, 2, 4 and
6 MPI processes. Checks made on the previous OpenMP package (same compiler and
libraries, built before the pipe emulation was added): graphene (48 atoms,
3x3x1 k-points, 6 threads) Total = -7454.965900 eV, identical to the Linux
build; a Lua script driving a run (flook); NetCDF output (`write_ncdf` test
input, 10 `.nc` files).

## 4. Helper programs

SIESTA's test suite runs only a few of the programs in `bin` besides
`siesta.exe`: seven utilities, TBtrans and the QM/MM driver. All the others
were therefore run one by one from both packages and, with the same input
files, from the Linux build of SIESTA 5.4.2 (conda-forge, gfortran 14, under
WSL). The output files of the two platforms were then compared: byte by byte,
and where the bytes differ, number by number with a relative tolerance of
1e-6 (2e-6 to 1e-4 in the nine cases in which each platform runs its own
SIESTA calculation and prints energies and forces with six decimals). Inputs
are the examples and test inputs that ship with SIESTA where they exist, and
otherwise small calculations made with the Windows `siesta.exe` (water, O2,
bulk Si, FeN, bcc Fe with spin-orbit, Mg slabs, benzene). 116 cases cover
every program of the packages except `siesta_qmmm`, which has eight tests in
the suite.

"same" means: every output file of every case of that row agrees with the
Linux build. The other entries are explained below the tables.


**Structure and real-space grids**

| Program | What was run | OpenMP package | MPI package |
|---|---|---|---|
| `xv2xsf` | water molecule `.XV` to XSF | same | same |
| `grid2cube` | charge density of water to a Gaussian cube file | same | same |
| `rho2xsf` | the same density on a 61x61x61 box, XSF | same | same |
| `g2c_ng` | cube files for a non-orthogonal cell (bulk Si, with atom translation) and for a spin-polarized grid (O2: up, down, sum, difference) | same | same |
| `v_info` | plane average of the electrostatic potential (Mg slab, bulk Si) | same | same |
| `grid2val` | interpolated values at given points (orthorhombic, monoclinic and fcc cells) | same | same |
| `grid_rotate` | cyclic permutation of the grid axes; values cross-checked with grid2val | same | same |
| `grid_supercell` | factors 1 1 1 and real supercells (2x1x3, 1x2x1) | factors 1 1 1: same; real supercells: wrong on both platforms (see below) | factors 1 1 1: same; real supercells: wrong on both platforms (see below) |
| `grid2cdf`, `cdf2grid` | binary grid to NetCDF and back, three cells, one spin-polarized | same | same |
| `cdf2xsf` | NetCDF grid to XSF | same | same |
| `cdf_diff` | density difference of three NetCDF grids (molecule on a slab) | same | same |
| `cdf_get_cell` | cell and mesh stored in a NetCDF grid | same | same |
| `cdf_laplacian` | Laplacian through FFT, with and without sign filter | same | same |
| `cdf_fft` | Fourier coefficients of a density; F(G=0) gives the number of electrons | same | same |
| `grid1d`, `grid2d` | values along a segment and on a rectangle, both input styles | same | same |
| `macroave`, `permute` | planar and macroscopic average of density and potential of a Mg slab; ABINIT-format input (synthetic file); slab normal along x after `permute` | same | same |

**Bands, densities of states, wave functions**

| Program | What was run | OpenMP package | MPI package |
|---|---|---|---|
| `gnubands` | band files without spin, spin-polarized and with spin-orbit; all options | same | same |
| `Eig2DOS` | DOS from `.EIG`/`.KP`: one spin, two spins, spin-orbit; Gaussian and Lorentzian broadening | same | same |
| `fat` | fat-band projections: bulk Si, spin-polarized FeN, bcc Fe with spin-orbit | same | same |
| `eigfat2plot` | `.EIGFAT` files to plot data | same | same |
| `mprop` | projected DOS and COOP/COHP: bulk Si, spin-polarized FeN, water (job files of `Util/COOP/Tests`) | same | same |
| `spin_texture`, `read_spin_texture` | spin texture of bcc Fe with spin-orbit, and its conversion to XSF/XYZ | same | same |
| `dm_creator` | density matrix from wave functions: spin-orbit input; inputs without spin and with collinear spin | spin-orbit input: same; the other inputs stop on both platforms (see below) | spin-orbit input: same; the other inputs stop on both platforms (see below) |
| `pdosxml` | PDOS of the oxygen orbitals: shipped sample, water, O2 (spin-polarized) | same | same |
| `readwfx` | text dump of `.WFSX` files: k-points, Gamma only, two spins, spinors, selected k-points | same | same |
| `wfsx2wfs`, `readwf`, `wfs2wfsx` | round trip WFSX to WFS to WFSX with text dumps of both | same | same |
| `wfsnc2wfsx` | NetCDF wave-function file to WFSX | same | same |
| `orbmol_proj` | projection on molecular orbitals, the example of `Util/Projections` (Na atom on a Na slab) | same | same |
| `eig2bxsf` | Fermi-surface files: the upstream test input, FeN, Fe with spin-orbit, Si | same | same |
| `fmpdos` | PDOS selections by atom, species and n/l/m: upstream test input, Si, FeN, Fe with spin-orbit | same | same |

**Density matrices, Hamiltonians, basis sets, pseudopotentials**

| Program | What was run | OpenMP package | MPI package |
|---|---|---|---|
| `dmfilter` | filtering of density matrices (water, bulk Si, non-collinear) | same | same |
| `dmbs2dm`, `dmUnblock` | conversion of blocked density-matrix files; a file written by SIESTA 5 for a periodic system | same; the file of a periodic system is refused on both platforms (see below) | same; the file of a periodic system is refused on both platforms (see below) |
| `dm_noncol_sign_flip4` | sign flip of the fourth spin component | same | same |
| `hsx2hs`, `hs2hsx` | both directions: molecule, bulk, non-collinear, spin-polarized chain | same | same |
| `gen-basis` | basis generation for six inputs: `.psf` and `.psml` pseudopotentials, charge confinement, Bessel orbitals, soft confinement | five inputs: same; one ends in a crash on both platforms (see below) | five inputs: same; one ends in a crash on both platforms (see below) |
| `ioncat` | contents of `.ion` files | same | same |
| `mixps`, `fractional` | mixed and fractional-charge pseudopotentials | same | same |
| `psml2psf` | PSML to `.psf` | same | same |
| `psop` | Kleinman-Bylander operator, non-relativistic and relativistic pseudopotentials | same | same |
| `get_chem_labels` | species labels of fdf files | same | same |
| `fdf2grimme` | Grimme dispersion blocks for fdf files | same | same |
| `s-dftd3` | DFT-D3 energies, gradients and stress: validation set of the library, periodic Si, parameter files | same | same |
| `mctc-convert` | structure file conversions between ten formats | same | same |
| `sies2arc` | SIESTA output to `.arc` | same | same |
| `pvtsp` | sparsity pattern and pivoting of an `.HSX` file | same | same |
| `cdf2dm`, `dm2cdf`, `lwf2cdf` | started without input | same | same |

**Vibrations, optics, STM, unfolding**

| Program | What was run | OpenMP package | MPI package |
|---|---|---|---|
| `fcbuild` | the five examples of `Util/Vibra` | same | same |
| `vibra` | phonons from the shipped force constants, from force constants computed by the Windows `siesta.exe` for water, and the full chain fcbuild, siesta, vibra for Si | same | same |
| `vib2xsf`, `vib2vesta` | mode arrows and animations for water and Si | same | same |
| `xv2vesta` | the upstream test input and a 54-atom cell | same | same |
| `md2axsf` | `.ANI`, binary `.MD` and `.MD_CAR` input, fixed and variable cell, with and without output box | same | same |
| `optical_input`, `optical` | dielectric function of Si and of spin-polarized Fe (with Drude term) | same | same |
| `denchar` | charge density and wave functions in 2D and 3D, bulk Si and spin-polarized Fe | same | same |
| `ol-stm` | STM and STS of benzene (shipped example) | agrees with the LDOS that `siesta.exe` writes (the Linux build has no `ol-stm`, see below) | agrees with the LDOS that `siesta.exe` writes (the Linux build has no `ol-stm`, see below) |
| `plstm`, `plsts` | STM images (constant height and constant current) and STS spectra | same | same |
| `unfold` | band unfolding of an 8-atom Si cell and of Fe, with and without refolding | same | same |
| `lindhard` | the test of `Util/Lindhard` and a second mesh | same | same |

**Transport, job tools, drivers**

| Program | What was run | OpenMP package | MPI package |
|---|---|---|---|
| `tbtrans` | carbon chain of the TranSiesta test: transmission, DOS, contour | same | same |
| `phtrans` | the same matrices on a positive energy window (no phonon input can be made without the Python package sisl, so this only exercises the program) | same | same |
| `tscontour`, `ts2ts` | contour points; conversion of an old TranSiesta input | same | same |
| `countJobs`, `runJobs`, `getResults`, `horizontal` | four water jobs: counted, run, results collected | same | same |
| `simplex`, `swarm` | minimisation of an analytic function through the job script (swarm uses random numbers, so only convergence to the known minimum is compared) | same | same |
| `f2fmaster`, `f2fslave` | the pair exchanges data over a UNIX-domain socket | same | same |
| `pipes_serial`, `sockets_serial` | SIESTA as a subroutine: forces for two water geometries | same | same |
| `fmixmd-driver` | two SIESTA instances at once, 10 molecular dynamics steps | same | same |
| `pipes_parallel`, `sockets_parallel` | the same drivers starting SIESTA on 2 MPI processes | not in this package | same |
| `mpi_driver` | SIESTA linked in as a subroutine, 2 MPI processes | not in this package | same |
| `phonons` | 9 MPI processes, one SIESTA instance each: force constants of water | not in this package | same |
| `protoNEB` | 3 MPI processes, three images of NH3 | not in this package | same |
| `intdos2eig` | eigenvalues from an integrated DOS (small synthetic file) | not in this package | agrees with a result worked out by hand (the Linux build has no `intdos2eig`) |

Rows that are not "same":

- `grid_supercell` with a real supercell: wrong on both platforms. The copy
  loop of `Util/Grid/grid_supercell.F90` shifts by the supercell factor
  instead of the mesh size (`jx = ix + i1*n1`), so most of the output grid is
  never assigned. Factors 1 1 1 give the same file on both platforms. Not
  patched here.
- `dm_creator` works for wave functions from a spin-orbit run (the same
  density matrix on both platforms). For inputs without spin or with
  collinear spin it stops on both platforms at the same statement with "I/O
  past end of record": the logical `non_coll` in `Util/COOP/dm_creator.F90`
  is only ever set to true and is otherwise used without a value. Not patched
  here.
- `dmbs2dm` and `dmUnblock` on a density matrix that SIESTA 5 wrote for a
  periodic system: both platforms stop with the same message (the third
  integer of the header, a supercell size, is read as a block size).
- `gen-basis` with the input `si-tzp.fdf` and a PSML pseudopotential ends
  with a segmentation fault on both platforms after writing the same
  potential files; the same input with the `.psf` pseudopotential and the
  four other inputs give the same results.
- `ol-stm` is not part of the Linux build. Its LDOS on a plane was compared
  with the LDOS that `siesta.exe` writes for the same energy window: largest
  difference 5e-6 of the maximum.
- `intdos2eig` exists only in the MPI package and not in the Linux build; its
  output was compared with a result worked out by hand.
- `cdf2dm`, `dm2cdf`, `lwf2cdf`: SIESTA 5.4.2 builds these three without its
  `CDF` definition, so on both platforms they only print "No netCDF support
  at compile time".
- `pipes_parallel`, `sockets_parallel`: the Linux reference is the serial
  flavour of the same driver (same geometries and output). With Open MPI 5
  under WSL the parallel flavour, which starts `mpirun -np 2 siesta` itself,
  did not get past reading its input.
- `phonons`: the force constants agree (largest difference 3e-12), and so
  does every energy that was printed; see the limitation on `MAIN_OUTPUT` in
  the next section.

Four defects of the Windows build were found by these comparisons and are
fixed by patches 0002 (left-over socket file), 0010 (two SIESTA processes
starting in one folder), 0011 (`fat` and `mprop` stopped on any input) and
0012 (`md2axsf` lost the cell history of a `.MD_CAR` file). The tables show
the state after these fixes.

A fifth defect does not show in the compared files, and the Linux build has
it as well: after `sockets_parallel` had finished, its `mpiexec -n 2 siesta`
was still there. When the driver of a socket run asks SIESTA to stop, only
the first MPI process ended the run and the others waited for ever (checked
on Linux with `mpirun -np 2`, too). Patch 0013 fixes it: with 1, 2 and 4
processes the job now ends at once.

`simplex`, `swarm` and the job tools start their job script with `sh`, so a
POSIX shell (for example the one of Git for Windows) has to be on the `PATH`
for them.

## 5. Known limitations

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
- A program that links SIESTA as a subroutine over MPI (`fsiesta_mpi`; the
  examples `mpi_driver`, `phonons`, `protoNEB`): what the program itself
  prints to standard output after `siesta_launch` is written to a file
  `MAIN_OUTPUT` in the working folder. SIESTA's source documents this for a
  program that did not open unit 6 on a file of its own; on Linux it depends
  on the MPI launcher (Open MPI gives each process a terminal, and the output
  then stays on standard output), with Microsoft MPI it is always the case.
  When several processes print there at the same time, as the nine processes
  of `phonons` do, some lines get lost (1 to 7 of 18 in six runs). Results
  that are computed are not affected, and each SIESTA instance writes its own
  output file completely.
- The i-PI socket protocol was exercised only through SIESTA's own
  `fsiesta_sockets` driver (inet sockets on localhost), not with i-PI itself.
- The test suite was run with one OpenMP thread per test, as SIESTA's suite
  does by default. Multi-threaded runs were checked only on the cases in
  section 3.
