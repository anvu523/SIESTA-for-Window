Native 64-bit Windows builds of [SIESTA](https://siesta-project.org) 5.4.2.
They run directly on Windows 10/11; WSL, Cygwin or MSYS2 are not needed.

## Changes since v5.4.2-1

- An MPI run driven through a socket (`MD.TypeOfRun master` with
  `Master.interface socket`, for example with i-PI or the `sockets_parallel`
  example) now ends on all its processes when the driver asks it to stop.
  Before, only the first process ended and `mpiexec` stayed behind (patch 0013;
  the Linux build of SIESTA 5.4.2 has the same problem).
- The search for a free `INPUT_TMP` file name at start-up gives up with an
  error message after 1000 failed attempts instead of trying for ever
  (patch 0010).

## Downloads

| File | What it is | Needs at run time |
|---|---|---|
| `SIESTA-5.4.2-win64.zip` | OpenMP variant: `siesta.exe`, `tbtrans.exe` and the SIESTA utilities, parallel through threads | nothing |
| `SIESTA-5.4.2-win64-mpi.zip` | MPI variant: the same programs built with MPI, ScaLAPACK, ELPA, ELSI (ELPA, OMM, NTPoly, PEXSI) and NetCDF with parallel I/O | the free [Microsoft MPI](https://learn.microsoft.com/message-passing-interface/microsoft-mpi) runtime (`winget install -e --id Microsoft.msmpi`) |
| `SHA256SUMS.txt` | SHA-256 checksums of the two zip files | |

For a single PC the OpenMP variant is the simple choice. The MPI variant pays
off for larger systems and many k-points.

## How to use

Unzip, then in PowerShell:

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64\bin;" + $env:PATH
cd C:\path\to\my_calculation
$env:OMP_NUM_THREADS = 6
siesta.exe -o my_system.out my_system.fdf
```

MPI variant:

```powershell
$env:PATH = "C:\path\to\SIESTA-5.4.2-win64-mpi\bin;" + $env:PATH
$env:OMP_NUM_THREADS = 1
mpiexec -n 4 siesta.exe -o my_system.out my_system.fdf
```

Name the output file with `-o` instead of redirecting with `>`: Windows
PowerShell stores redirected output as UTF-16 text, which most tools that read
SIESTA output cannot handle. Each package has a `README.txt` with more detail;
Vietnamese instructions are in
[HUONG_DAN.md](https://github.com/anvu523/SIESTA-for-Window/blob/main/HUONG_DAN.md).

Windows may show a SmartScreen warning the first time a program is started,
because the files are not code-signed.

## How these files were made and checked

The packages attached here were built by GitHub Actions from the sources of
this tag: the official `siesta-5.4.2.tar.gz` (SHA-256 checked) plus the
patches in
[`patches/`](https://github.com/anvu523/SIESTA-for-Window/tree/main/patches),
compiled with the MSYS2 UCRT64 toolchain (gfortran). The workflow run that
built them (linked at the end of this page) also

- ran SIESTA's own test suite on both variants,
- ran the packages without MSYS2 on the `PATH`: total energies of small
  calculations, a NetCDF file written in parallel, every program of the `bin`
  folder started once, three file converters and a driver that runs two SIESTA
  instances at once,

and published the files only after all of that passed. In addition the helper
programs of the package were compared one by one with the Linux (conda-forge)
build of SIESTA 5.4.2 on identical input files; the results, and the few
programs that could not be checked, are listed in
[docs/TEST_RESULTS.md](https://github.com/anvu523/SIESTA-for-Window/blob/main/docs/TEST_RESULTS.md).

## Not included

- the GPU code paths of ELPA and an external ELPA library,
- CheSS,
- see the "Known limitations" section of
  [docs/TEST_RESULTS.md](https://github.com/anvu523/SIESTA-for-Window/blob/main/docs/TEST_RESULTS.md)
  for the rest.

## License

SIESTA is free software under the GNU GPL v3; the patches are distributed
under the same license. The licenses of SIESTA and of every bundled library
are in the `licenses` folder of each package. The source corresponding to the
binaries is the SIESTA 5.4.2 release tarball with the patches and build
scripts of this repository at this tag. This project is not affiliated with or
endorsed by the SIESTA developers.
