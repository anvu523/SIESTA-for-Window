# SIESTA for Windows

Patches and build scripts that produce a **native 64-bit Windows build of
[SIESTA](https://siesta-project.org) 5.4.2**. The result runs directly on
Windows 10/11: no WSL, no Cygwin and no MSYS2 are needed at run time.

SIESTA officially supports Linux and macOS only. Its source does not build on
Windows as released; this repository holds the seven patches that fix that,
plus scripts that download the official tarball, patch it, build it with the
MSYS2 UCRT64 toolchain, run the SIESTA test suite and collect a standalone
package.

> Tiếng Việt: xem [HUONG_DAN.md](HUONG_DAN.md).

## What you get

Two variants can be built from the same patched source:

| | OpenMP variant (default) | MPI variant (`SIESTA_VARIANT=mpi`) |
|---|---|---|
| Parallelism | OpenMP threads | MPI processes (Microsoft MPI) + OpenMP threads |
| Parallel solvers | threaded LAPACK | ScaLAPACK, ELPA (`Diag.Algorithm elpa`) and ELSI with ELPA, OMM and NTPoly |
| Needs at run time | nothing | the free [Microsoft MPI](https://learn.microsoft.com/message-passing-interface/microsoft-mpi) runtime (`mpiexec`) |
| Package folder | `SIESTA-5.4.2-win64` | `SIESTA-5.4.2-win64-mpi` |

Both contain `siesta.exe`, `tbtrans.exe` and the SIESTA utilities (`grid2cube`,
`rho2xsf`, `denchar`, `gnubands`, `eigfat2plot`, `fat`, `vibra`, …), built with
OpenBLAS (BLAS/LAPACK), libxc, NetCDF-4, FFTW3, DFT-D3, flook (Lua scripting)
and the Wannier90 wrapper. The CPU baseline is `x86-64-v2`, so the binaries run
on any 64-bit CPU made since about 2009.

Interfaces that need POSIX named pipes (FIFOs) on Linux work as well: the
QM/MM driver `siesta_qmmm` with `QMMM.Driver.Type pipe`, running SIESTA as a
subroutine through pipes (`fsiesta_pipes`, `MD.TypeOfRun forces`) and
`libsiestaqmmm`. On Windows they use an emulation built on Windows named pipes
(see patch 0006).

For a single PC the OpenMP variant is the simple choice. The MPI variant pays
off for larger systems and many k-points, and it is the only one with ELSI/ELPA.

### Not available

- **PEXSI** (it needs SuperLU_DIST, ParMETIS and a C++ MPI tool chain that is
  not set up here) and the **GPU** code paths of ELPA.
- NetCDF **parallel** I/O in the MPI variant (the MSYS2 NetCDF is a serial build).

The pipe interfaces start `siesta.exe` directly (it is looked up in the folder
of the calling program, the working folder and `PATH`) instead of through a
Unix shell line such as `./siesta < in > out &`. A launcher string supplied by
the calling program is handed to `cmd.exe` unchanged, so it has to be a valid
Windows command.

## Using the package

OpenMP variant:

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64\bin;" + $env:PATH
cd C:\path\to\my_calculation
$env:OMP_NUM_THREADS = 6
siesta.exe my_system.fdf > my_system.out
```

MPI variant (install Microsoft MPI once: `winget install -e --id Microsoft.msmpi`):

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64-mpi\bin;" + $env:PATH
cd C:\path\to\my_calculation
$env:OMP_NUM_THREADS = 1
mpiexec -n 4 siesta.exe my_system.fdf > my_system.out
```

Pass the `.fdf` file as an argument as shown. In `cmd.exe` the classic
`siesta.exe < my_system.fdf > my_system.out` also works. With `mpiexec`, use
at most as many processes as the PC has physical cores: Microsoft MPI keeps
waiting processes busy, so oversubscribing makes a run much slower.

## Building it yourself

1. Install [MSYS2](https://www.msys2.org) and open the **UCRT64** shell.
2. Clone this repository and run:

   ```bash
   bash scripts/build_all.sh                      # OpenMP variant
   SIESTA_VARIANT=mpi bash scripts/build_all.sh   # MPI variant
   ```

   The MPI variant needs the Microsoft MPI runtime first (administrator
   rights, once): `winget install -e --id Microsoft.msmpi`.

The script runs five stages and leaves a checkpoint after each one, so running
it again resumes after the last finished stage (`CLEAN=1` starts over). Both
variants share one source tree and have separate build folders. After a
`git pull`, run it again: changed patches are re-applied and only what changed
is recompiled.

| Stage | Script | What it does |
|---|---|---|
| setup | `scripts/1_setup_msys2.sh` | installs gfortran, CMake, Ninja and the libraries with `pacman` (MPI variant: also the MS-MPI SDK and ScaLAPACK) |
| source | `scripts/2_get_source.sh` | downloads `siesta-5.4.2.tar.gz` from the SIESTA GitLab, checks its SHA-256, unpacks it and applies `patches/` |
| build | `scripts/3_build.sh` | configures with CMake and compiles. flook, Wannier90 and (MPI variant) ELSI are fetched by SIESTA's own build system; `scripts/fix_fetched_sources.sh` then fixes the few fetched files that do not compile on Windows |
| test | `scripts/4_test.sh` | runs the SIESTA test suite with per-test and whole-run time limits |
| package | `scripts/5_package.sh` | copies the executables and every DLL they need into `dist/SIESTA-5.4.2-win64` (or `-win64-mpi`) |

Everything is built in `~/siesta-build` (override with `SIESTA_WORK`). Useful
variables: `JOBS` (parallel compile jobs), `SIESTA_MARCH` (`native` to tune for
your own CPU, `x86-64-v3` to require AVX2), `SKIP_TESTS=1`.

## The patches

| Patch | Problem on Windows | Fix |
|---|---|---|
| `0001-cmake-windows-build` | CMake adds `-Wl,--enable-new-dtags`, an ELF-only linker flag, so every link check fails ("BLAS library does not link properly") | add the flag only when not on Windows |
| | the default Windows stack is 1 MB (8 MB on Linux); `siesta.exe` dies with a stack overflow (0xC00000FD) while generating the basis | reserve a 256 MB stack at link time |
| | gfortran does not predefine `_WIN32` for Fortran | define `SIESTA__WINDOWS`; link `ws2_32` |
| | Microsoft MPI has no `mpi_f08` module, and CMake then forces the "legacy" interface module, which a few MPI calls in SIESTA do not match | honour an explicit `SIESTA_WITH_MPI_INTERFACES=none` |
| `0002-sockets-winsock` | `sockets.c` (i-PI socket interface) uses POSIX sockets | use Winsock2, including `AF_UNIX` |
| `0003-win32-getrusage` | Windows has no `getrusage()` | implementation on top of `GetProcessTimes` / `GetProcessMemoryInfo` |
| `0004-kpoint-optional-procedure-pointer` | gfortran/MinGW emits an undefined external `process_k_cell_` when an internal procedure calls the host's optional dummy procedure | call it through a local procedure pointer |
| `0005-flook-lua-generic-platform` | the flook build asks for `libdl` and `libreadline` and uses Lua's `linux` platform | build Lua with the `generic` platform, skip `dl`/`readline` on Windows |
| `0006-fifo-emulation-pipes-and-qmmm` | the QM/MM driver, the "pipes" siesta-as-subroutine interface and `libsiestaqmmm` talk through FIFOs made with `mkfifo` and start SIESTA with a Unix shell line (`cd dir ; siesta < in > out &`) | `win32_fifo.c`: each FIFO becomes a Windows named pipe with two ends and a small relay thread, so both programs keep using plain Fortran `OPEN`/`READ`/`WRITE`; SIESTA is started with `CreateProcess` |
| `0007-posix-compat-header` | the ELPA sources inside ELSI use `lfind()` with the POSIX signature and `sysconf(_SC_PAGESIZE)` | a small header, force-included into C files on Windows only |

Three files that SIESTA's build system downloads (so they cannot be part of
`patches/`) are fixed by `scripts/fix_fetched_sources.sh`, MPI variant only:

| File | Problem | Fix |
|---|---|---|
| NTPoly `TripletModule.f90`, `PSMatrixModule.f90` | `MPI_Type_extent` (MPI-1) is called with a default integer; Microsoft MPI declares that argument as `INTEGER(MPI_ADDRESS_KIND)` | use `MPI_Type_get_extent` |
| ELSI `elsi_rw.f90`, `elsi_pexsi.f90` | 64-bit counters are passed as the `count` argument of MPI calls, which the explicit interfaces of the Microsoft MPI module reject | convert with `int()` |
| ELPA `aligned_mem.f90` | `posix_memalign()` + `free()` do not exist on Windows | `_aligned_malloc()` + `_aligned_free()` |

All changes are guarded so that they only take effect on Windows; patch 0004 is
equivalent to the original code on every platform.

## Verification

Both variants pass SIESTA's own test suite (OpenMP: 690 of 695 steps, MPI: 759
of 764) except for the same five verification steps, whose reference runs stop
before SCF convergence; those were cross-checked against the Linux
(conda-forge) build after full convergence and agree to about 0.0001 eV. The
suite includes the QM/MM driver tests and, for the MPI variant, the ScaLAPACK,
ELPA and ELSI solver tests. Details: [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).
`scripts/converged_check.sh` repeats the cross-check;
`tests/known_deviations.txt` lists the affected tests.

## License

SIESTA is free software under the GNU GPL v3. The patches in this repository
are modifications of SIESTA and are distributed under the same license (see
[LICENSE](LICENSE)). This project is not affiliated with or endorsed by the
SIESTA developers. If you use SIESTA in published work, cite it as described in
the SIESTA documentation.
