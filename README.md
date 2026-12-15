# SIESTA for Windows

[![build](https://github.com/anvu523/SIESTA-for-Window/actions/workflows/build.yml/badge.svg)](https://github.com/anvu523/SIESTA-for-Window/actions/workflows/build.yml)

Patches and build scripts that produce a **native 64-bit Windows build of
[SIESTA](https://siesta-project.org) 5.4.2**. The result runs directly on
Windows 10/11: no WSL, no Cygwin and no MSYS2 are needed at run time.

SIESTA officially supports Linux and macOS only. Its source does not build on
Windows as released; this repository holds the thirteen patches that fix that,
plus scripts that download the official tarball, patch it, build it with the
MSYS2 UCRT64 toolchain, run the SIESTA test suite and collect a standalone
package.

> Tiếng Việt: xem [HUONG_DAN.md](HUONG_DAN.md).

## What you get

Two variants can be built from the same patched source:

| | OpenMP variant (default) | MPI variant (`SIESTA_VARIANT=mpi`) |
|---|---|---|
| Parallelism | OpenMP threads | MPI processes (Microsoft MPI) + OpenMP threads |
| Parallel solvers | threaded LAPACK | ScaLAPACK, ELPA (`Diag.Algorithm elpa`), ELSI with ELPA, OMM, NTPoly and PEXSI, and SIESTA's own PEXSI interface (`SolutionMethod pexsi`) |
| NetCDF | NetCDF-4 | NetCDF-4 with parallel (MPI-IO) access, `CDF.MPI T` |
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
off for larger systems and many k-points, and it is the only one with
ELSI/ELPA/PEXSI.

### Not available

- The **GPU** code paths of ELPA. They need the CUDA toolkit, whose Windows
  libraries are made for the Microsoft compiler and tool chain, not for the
  MinGW-w64 one used here.
- An **external ELPA** library (`SIESTA_WITH_ELPA`; ELPA's own build system
  does not support Windows). The ELPA that comes with ELSI is used instead,
  both through ELSI and through SIESTA's native `Diag.Algorithm elpa`.
- **CheSS** (experimental in SIESTA; it needs the BigDFT libraries, which are
  not available for Windows).

The pipe interfaces start `siesta.exe` directly (it is looked up in the folder
of the calling program, the working folder and `PATH`) instead of through a
Unix shell line such as `./siesta < in > out &`. A launcher string supplied by
the calling program is handed to `cmd.exe` unchanged, so it has to be a valid
Windows command.

## Using the package

Ready-made packages (two zip files, nothing to build) are on the
[Releases](https://github.com/anvu523/SIESTA-for-Window/releases) page:
download one and unzip it anywhere.

OpenMP variant:

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64\bin;" + $env:PATH
cd C:\path\to\my_calculation
$env:OMP_NUM_THREADS = 6
siesta.exe -o my_system.out my_system.fdf
```

MPI variant (install Microsoft MPI once: `winget install -e --id Microsoft.msmpi`):

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64-mpi\bin;" + $env:PATH
cd C:\path\to\my_calculation
$env:OMP_NUM_THREADS = 1
mpiexec -n 4 siesta.exe -o my_system.out my_system.fdf
```

Pass the `.fdf` file as an argument and name the output file with `-o`, as
shown: SIESTA then writes the file itself. Do not redirect with `>` in Windows
PowerShell, which stores the output as UTF-16 text that many tools reading
SIESTA output cannot handle. In `cmd.exe` the classic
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

The script runs up to seven stages and leaves a checkpoint after each one, so running
it again resumes after the last finished stage (`CLEAN=1` starts over). Both
variants share one source tree and have separate build folders. After a
`git pull`, run it again: changed patches are re-applied and only what changed
is recompiled.

| Stage | Script | What it does |
|---|---|---|
| setup | `scripts/1_setup_msys2.sh` | installs gfortran, CMake, Ninja and the libraries with `pacman` (MPI variant: also the MS-MPI SDK, ScaLAPACK, flex and bison) |
| source | `scripts/2_get_source.sh` | downloads `siesta-5.4.2.tar.gz` from the SIESTA GitLab, checks its SHA-256, unpacks it and applies `patches/` |
| deps | `scripts/2b_netcdf_parallel.sh` | MPI variant only: downloads HDF5, NetCDF-C and NetCDF-Fortran (SHA-256 checked) and builds them with parallel I/O as static libraries, because the MSYS2 packages are serial builds |
| build | `scripts/3_build.sh` | configures with CMake and compiles. flook, Wannier90 and (MPI variant) ELSI with its copies of ELPA, PEXSI, SuperLU_DIST and PT-SCOTCH are fetched by SIESTA's own build system; `scripts/fix_fetched_sources.sh` then fixes the few fetched files that do not compile on Windows |
| test | `scripts/4_test.sh` | runs the SIESTA test suite with per-test and whole-run time limits |
| package | `scripts/5_package.sh` | copies the executables and every DLL they need into `dist/SIESTA-5.4.2-win64` (or `-win64-mpi`) |
| smoke | `scripts/6_smoke_test.sh` | runs the finished package without MSYS2 on the `PATH` and compares a few total energies (and, for the MPI variant, a NetCDF file written in parallel) with known values; starts every program in `bin` once to catch missing DLLs, checks the output of `xv2xsf`, `grid2cube` and `rho2xsf`, and runs `fmixmd-driver`, which drives two SIESTA instances at once through pipes |

Everything is built in `~/siesta-build` (override with `SIESTA_WORK`). Useful
variables: `JOBS` (parallel compile jobs), `SIESTA_MARCH` (`native` to tune for
your own CPU, `x86-64-v3` to require AVX2), `SKIP_TESTS=1`, `SIESTA_SRC` (use
an existing SIESTA source tree, e.g. a git checkout, instead of the tarball).

The same stages run on GitHub Actions for both variants on every push
(`.github/workflows/build.yml`); the packages are kept as workflow artifacts.
Pushing a tag `v...` publishes the two packages as a release. The packages of
a run that already built and tested the same sources are used (a commit that
differs from the tag in documentation only counts as the same); if there is
none, the stages run first and the release is made only if everything passes.

## The patches

| Patch | Problem on Windows | Fix |
|---|---|---|
| `0001-cmake-windows-build` | CMake adds `-Wl,--enable-new-dtags`, an ELF-only linker flag, so every link check fails ("BLAS library does not link properly") | add the flag only when not on Windows |
| | the default Windows stack is 1 MB (8 MB on Linux); `siesta.exe` dies with a stack overflow (0xC00000FD) while generating the basis | reserve a 256 MB stack at link time |
| | gfortran does not predefine `_WIN32` for Fortran | define `SIESTA__WINDOWS`; link `ws2_32` |
| | Microsoft MPI has no `mpi_f08` module, and CMake then forces the "legacy" interface module, which a few MPI calls in SIESTA do not match | honour an explicit `SIESTA_WITH_MPI_INTERFACES=none` |
| `0002-sockets-winsock` | `sockets.c` (i-PI socket interface) uses POSIX sockets | use Winsock2, including `AF_UNIX` |
| | the file of a UNIX-domain socket stays behind in the temporary folder, which Windows does not empty at start-up, so every later run with the same socket name failed | on Windows the server removes a left-over socket file before it binds |
| `0003-win32-getrusage` | Windows has no `getrusage()` | implementation on top of `GetProcessTimes` / `GetProcessMemoryInfo` |
| `0004-kpoint-optional-procedure-pointer` | gfortran/MinGW emits an undefined external `process_k_cell_` when an internal procedure calls the host's optional dummy procedure | call it through a local procedure pointer |
| `0005-flook-lua-generic-platform` | the flook build asks for `libdl` and `libreadline` and uses Lua's `linux` platform | build Lua with the `generic` platform, skip `dl`/`readline` on Windows |
| `0006-fifo-emulation-pipes-and-qmmm` | the QM/MM driver, the "pipes" siesta-as-subroutine interface and `libsiestaqmmm` talk through FIFOs made with `mkfifo` and start SIESTA with a Unix shell line (`cd dir ; siesta < in > out &`) | `win32_fifo.c`: each FIFO becomes a Windows named pipe with two ends and a small relay thread, so both programs keep using plain Fortran `OPEN`/`READ`/`WRITE`; SIESTA is started with `CreateProcess` |
| `0007-posix-compat-header` | the ELPA sources inside ELSI use `lfind()` with the POSIX signature and `sysconf(_SC_PAGESIZE)` | a small header, force-included into C files on Windows only |
| `0008-portable-shell-commands` | `mkdir -p`, `cp`, `cat >>`, `rm -f` and `echo >>` are run through `system()`, which is `cmd.exe` on Windows (TBtrans `TBT.Directory`, siesta-as-subroutine over MPI, the QM/MM driver, `Util/JobList`); `ifconfig \| awk` is used to find the local IP address | procedures `mkdir_p`, `copy_files`, `append_file` and `remove_file` in module `posix_calls`, which pick the right command at run time; the IP address comes from Winsock |
| `0009-ncdf-negative-mpi-communicator` | not specific to Windows: SIESTA's NetCDF wrapper treats a negative MPI communicator handle as "no communicator". MPICH-type libraries, Microsoft MPI included, give negative handles to duplicated communicators, so with `CDF.MPI T` only the first process wrote its part of the real-space grids, without any error | compare with the "no communicator" value instead of testing the sign |
| `0010-concurrent-start-in-one-folder` | two SIESTA processes that start in one folder at the same moment (a driver with several instances, such as `fmixmd-driver` or the MPI `phonons` example) got in each other's way: at start-up SIESTA opens and deletes the file `0_NORMAL_EXIT`, and Windows cannot delete a file that another process has open, so one process stopped with "File cannot be deleted"; and both took the same clock-derived name `INPUT_TMP.nnnnn` for the copy of their standard input (the Windows clock ticks every 16 ms), so one stopped with "Cannot open file" | a failed deletion of that file is no longer an error (the other process removes it); a process that cannot create its temporary file tries the next name |
| `0011-coop-curve-limit-aliasing` | not specific to Windows: `fat` and `mprop` pass one variable both as the maximum number of curves and as the number of curves read, and the reading routine sets it to zero first. With the gfortran 16 used here both programs stopped with "DOS or COOP curves limit exceeded" on any input (the Linux build, made with gfortran 14, happens to work) | pass the limit by value |
| `0012-md2axsf-undefined-variable-cell-flag` | not specific to Windows: `md2axsf` uses its "variable cell" flag without setting it when the input is a `.MD_CAR` file. In this build the flag came out false, so the animation was written with one cell (that of the `.XV` file) instead of the cell of every step; the Linux build happens to get true | set the flag: every step of a `.MD_CAR` file carries its cell |
| `0013-socket-stop-all-mpi-processes` | not specific to Windows: in a run driven through a socket (`MD.TypeOfRun master`, `Master.interface socket`), only the first MPI process ended when the driver asked SIESTA to stop. The others waited for a broadcast that never came, so `mpiexec -n 2 siesta` stayed behind after every such run (the Linux build does the same) | the request to stop is broadcast and every process ends the run |

A few files that SIESTA's build system downloads (so they cannot be part of
`patches/`) are fixed by `scripts/fix_fetched_sources.sh`, MPI variant only:

| File | Problem | Fix |
|---|---|---|
| NTPoly `TripletModule.f90`, `PSMatrixModule.f90` | `MPI_Type_extent` (MPI-1) is called with a default integer; Microsoft MPI declares that argument as `INTEGER(MPI_ADDRESS_KIND)` | use `MPI_Type_get_extent` |
| ELSI `elsi_rw.f90`, `elsi_pexsi.f90` | 64-bit counters are passed as the `count` argument of MPI calls, which the explicit interfaces of the Microsoft MPI module reject | convert with `int()` |
| ELPA `aligned_mem.f90` | `posix_memalign()` + `free()` do not exist on Windows | `_aligned_malloc()` + `_aligned_free()` |
| PEXSI `environment.hpp` | includes `execinfo.h` (glibc stack traces) and uses `srand48()` / `drand48()` | no stack trace on Windows; the two functions are supplied (same generator, same numbers as glibc) |
| PT-SCOTCH `common_file_compress.c`, `common_file_decompress.c` | `sys/wait.h`, `pipe()`, `fork()`, `waitpid()` for reading and writing compressed graph files | `_pipe()`; compressed files, which PEXSI does not use, are refused |

All changes are guarded so that they only take effect on Windows, with these
exceptions: patch 0004 is equivalent to the original code on every platform,
patch 0008 keeps the original shell commands when not on Windows, patch 0010
only makes two start-up steps tolerant of a second process, and patches 0009,
0011, 0012 and 0013 fix problems that other platforms have too.

## Verification

Both variants pass SIESTA's own test suite (OpenMP: 690 of 695 steps, MPI: 775
of 781) except for the same five verification steps, whose reference runs stop
before SCF convergence; those were cross-checked against the Linux
(conda-forge) build after full convergence and agree to about 0.0001 eV. The
sixth step of the MPI variant is the native PEXSI test, whose input stops after
one SCF step while its reference file holds three; with three steps the run
reproduces the reference. The suite includes the QM/MM driver tests and, for
the MPI variant, the ScaLAPACK, ELPA, ELSI and PEXSI solver tests. Details:
[docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).
`scripts/converged_check.sh` repeats the cross-check;
`tests/known_deviations.txt` lists the affected tests.

The helper programs, which the test suite hardly covers, were run one by one
from both packages and compared with the Linux build on identical input files
(116 cases; every program except `siesta_qmmm`, which the suite tests): section 4 of
[docs/TEST_RESULTS.md](docs/TEST_RESULTS.md) lists them, together with the
few cases that are wrong or fail in the same way on Linux. Five defects found
that way are fixed by patches 0002, 0010, 0011, 0012 and 0013.

## License

SIESTA is free software under the GNU GPL v3. The patches in this repository
are modifications of SIESTA and are distributed under the same license (see
[LICENSE](LICENSE)). This project is not affiliated with or endorsed by the
SIESTA developers. If you use SIESTA in published work, cite it as described in
the SIESTA documentation.
