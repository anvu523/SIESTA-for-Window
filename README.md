# SIESTA for Windows

Patches and build scripts that produce a **native 64-bit Windows build of
[SIESTA](https://siesta-project.org) 5.4.2**. The result runs directly on
Windows 10/11: no WSL, no Cygwin and no MSYS2 are needed at run time.

SIESTA officially supports Linux and macOS only. Its source does not build on
Windows as released; this repository holds the six small patches that fix that,
plus scripts that download the official tarball, patch it, build it with the
MSYS2 UCRT64 toolchain, run the SIESTA test suite and collect a standalone
package.

> Tiếng Việt: xem [HUONG_DAN.md](HUONG_DAN.md).

## What you get

| | |
|---|---|
| Programs | `siesta.exe`, `tbtrans.exe` and the SIESTA utilities (`grid2cube`, `rho2xsf`, `denchar`, `gnubands`, `eigfat2plot`, `fat`, `vibra`, …) |
| Parallelism | OpenMP threads |
| Libraries | OpenBLAS (BLAS/LAPACK), libxc, NetCDF-4, FFTW3, DFT-D3, flook (Lua scripting), Wannier90 wrapper |
| CPU baseline | `x86-64-v2` by default, so the binaries run on any 64-bit CPU made since about 2009 |

### Not available

- **MPI**, and with it ScaLAPACK, ELPA, ELSI and PEXSI. Use OpenMP threads instead.
- **The QM/MM driver `siesta_qmmm`** and `QMMM.Driver.Type pipe`. Both rely on
  POSIX named pipes (`mkfifo`), which Windows does not have. They stop with a
  clear error message instead of hanging.

## Using the package

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64\bin;" + $env:PATH
cd C:\path\to\my_calculation
$env:OMP_NUM_THREADS = 6
siesta.exe my_system.fdf > my_system.out
```

Pass the `.fdf` file as an argument as shown. In `cmd.exe` the classic
`siesta.exe < my_system.fdf > my_system.out` also works.

## Building it yourself

1. Install [MSYS2](https://www.msys2.org) and open the **UCRT64** shell.
2. Clone this repository and run:

   ```bash
   bash scripts/build_all.sh
   ```

The script runs five stages and leaves a checkpoint after each one, so running
it again resumes after the last finished stage (`CLEAN=1` starts over).

| Stage | Script | What it does |
|---|---|---|
| setup | `scripts/1_setup_msys2.sh` | installs gfortran, CMake, Ninja and the libraries with `pacman` |
| source | `scripts/2_get_source.sh` | downloads `siesta-5.4.2.tar.gz` from the SIESTA GitLab, checks its SHA-256, unpacks it and applies `patches/` |
| build | `scripts/3_build.sh` | configures with CMake and compiles (flook and Wannier90 sources are fetched by SIESTA's own build system) |
| test | `scripts/4_test.sh` | runs the SIESTA test suite with per-test and whole-run time limits |
| package | `scripts/5_package.sh` | copies the executables and every DLL they need into `dist/SIESTA-5.4.2-win64` |

Everything is built in `~/siesta-build` (override with `SIESTA_WORK`). Useful
variables: `JOBS` (parallel compile jobs), `SIESTA_MARCH` (`native` to tune for
your own CPU, `x86-64-v3` to require AVX2), `SKIP_TESTS=1`.

## The patches

| Patch | Problem on Windows | Fix |
|---|---|---|
| `0001-cmake-windows-linker-stack-winsock` | CMake adds `-Wl,--enable-new-dtags`, an ELF-only linker flag, so every link check fails ("BLAS library does not link properly") | add the flag only when not on Windows |
| | the default Windows stack is 1 MB (8 MB on Linux); `siesta.exe` dies with a stack overflow (0xC00000FD) while generating the basis | reserve a 256 MB stack at link time |
| | gfortran does not predefine `_WIN32` for Fortran | define `SIESTA__WINDOWS`; link `ws2_32` |
| `0002-sockets-winsock` | `sockets.c` (i-PI socket interface) uses POSIX sockets | use Winsock2, including `AF_UNIX` |
| `0003-win32-getrusage` | Windows has no `getrusage()` | implementation on top of `GetProcessTimes` / `GetProcessMemoryInfo` |
| `0004-kpoint-optional-procedure-pointer` | gfortran/MinGW emits an undefined external `process_k_cell_` when an internal procedure calls the host's optional dummy procedure | call it through a local procedure pointer |
| `0005-flook-lua-generic-platform` | the flook build asks for `libdl` and `libreadline` and uses Lua's `linux` platform | build Lua with the `generic` platform, skip `dl`/`readline` on Windows |
| `0006-qmmm-pipes-fail-fast` | the QM/MM pipe interface waits forever on a FIFO that cannot exist | stop with an error message on Windows |

All changes are guarded so that they only take effect on Windows; patch 0004 is
equivalent to the original code on every platform.

## Verification

SIESTA's own test suite passes except for five verification steps whose
reference runs stop before SCF convergence; those were cross-checked against
the Linux (conda-forge) build after full convergence and agree to about
0.0001 eV. Details: [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).
`scripts/converged_check.sh` repeats that cross-check;
`tests/known_deviations.txt` lists the affected tests.

## License

SIESTA is free software under the GNU GPL v3. The patches in this repository
are modifications of SIESTA and are distributed under the same license (see
[LICENSE](LICENSE)). This project is not affiliated with or endorsed by the
SIESTA developers. If you use SIESTA in published work, cite it as described in
the SIESTA documentation.
