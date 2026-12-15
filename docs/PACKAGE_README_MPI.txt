SIESTA 5.4.2 for Windows (64-bit), MPI variant
==============================================

Native Windows build of SIESTA. No WSL, MSYS2 or Cygwin is needed to run it.

  Compiler      gfortran / gcc (MSYS2 UCRT64)
  Parallelism   MPI (Microsoft MPI) + OpenMP
  Solvers       LAPACK/ScaLAPACK, ELPA, ELSI (ELPA, OMM, NTPoly, PEXSI),
                PEXSI (SIESTA's own interface)
  Libraries     OpenBLAS (BLAS/LAPACK), ScaLAPACK, libxc, NetCDF-4 with
                parallel I/O, FFTW3, DFT-D3, flook (Lua scripting),
                Wannier90 wrapper
  bin\          siesta.exe, tbtrans.exe and the SIESTA utilities together with
                every DLL they need, except Microsoft MPI

Before the first run: install Microsoft MPI
-------------------------------------------
This package needs the Microsoft MPI runtime (mpiexec.exe, msmpi.dll). It is
free; install it once, with administrator rights:
     winget install -e --id Microsoft.msmpi
or download "msmpisetup.exe" from Microsoft. Open a new PowerShell window
afterwards, so that mpiexec is on PATH.

How to run (PowerShell)
-----------------------
1. Put the bin folder on PATH for the current window (adjust the path):
     $env:PATH = "C:\path\to\SIESTA-5.4.2-win64-mpi\bin;" + $env:PATH
2. Go to the folder that holds your .fdf file and pseudopotentials:
     cd C:\path\to\my_calculation
3. Run with N processes (at most the number of physical cores):
     $env:OMP_NUM_THREADS = 1
     mpiexec -n 4 siesta.exe -o my_system.out my_system.fdf

The -o option makes SIESTA write the output file itself. Do not redirect with
">" in Windows PowerShell: it stores the output as UTF-16 text, which many
tools that read SIESTA output cannot handle.

Microsoft MPI keeps waiting processes busy. Do not start more processes than
the PC has physical cores, or the run becomes much slower.

ELSI solvers are selected in the .fdf file, for example:
     SolutionMethod  elsi
     ELSI.Solver     elpa          (or omm, ntpoly, pexsi)
PEXSI is meant for large systems; for a small molecule its default settings
give an energy that differs slightly from diagonalisation.

NetCDF output (CDF.Save T) is written by the first process. With CDF.MPI T all
processes write their part of the file together.

Not available in this build
---------------------------
- The GPU code paths of ELPA, an external ELPA library, CheSS.

The first run after unpacking can be slow while Windows Defender scans the
new .exe and .dll files.

Licenses
--------
SIESTA is free software under the GPL-3.0 (licenses\SIESTA-COPYING.txt).
This package was built from the official siesta-5.4.2.tar.gz plus the patches
at https://github.com/anvu523/SIESTA-for-Window . The licenses of the bundled
runtime libraries are in the licenses\ folder (see BUNDLED_DLLS.txt).


Tieng Viet (tom tat)
--------------------
Day la ban SIESTA co MPI chay truc tiep tren Windows, khong can WSL.
0. Cai Microsoft MPI mot lan (can quyen quan tri):  winget install -e --id Microsoft.msmpi
1. Them thu muc bin vao PATH:   $env:PATH = "C:\...\SIESTA-5.4.2-win64-mpi\bin;" + $env:PATH
2. Vao thu muc co tep .fdf va cac tep gia the (.psf/.psml).
3. Chay:   $env:OMP_NUM_THREADS = 1
           mpiexec -n 4 siesta.exe -o ten_bai.out ten_bai.fdf
   (khong dung dau ">" trong PowerShell: tep ket qua se o dang UTF-16)
So tien trinh (-n) khong nen vuot qua so loi that cua may.
