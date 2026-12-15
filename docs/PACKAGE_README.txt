SIESTA 5.4.2 for Windows (64-bit)
=================================

Native Windows build of SIESTA. No WSL, MSYS2 or Cygwin is needed to run it.

  Compiler      gfortran / gcc (MSYS2 UCRT64)
  Parallelism   OpenMP (threads). No MPI.
  Libraries     OpenBLAS (BLAS/LAPACK), libxc, NetCDF-4, FFTW3, DFT-D3,
                flook (Lua scripting), Wannier90 wrapper
  bin\          siesta.exe, tbtrans.exe and the SIESTA utilities
                (grid2cube, rho2xsf, denchar, gnubands, eigfat2plot, fat,
                vibra, ...) together with every DLL they need

How to run (PowerShell)
-----------------------
1. Put the bin folder on PATH for the current window (adjust the path):
     $env:PATH = "C:\path\to\SIESTA-5.4.2-win64\bin;" + $env:PATH
2. Go to the folder that holds your .fdf file and pseudopotentials:
     cd C:\path\to\my_calculation
3. Choose the number of OpenMP threads (physical cores is a good value) and run:
     $env:OMP_NUM_THREADS = 6
     siesta.exe -o my_system.out my_system.fdf

The -o option makes SIESTA write the output file itself. Do not redirect with
">" in Windows PowerShell: it stores the output as UTF-16 text, which many
tools that read SIESTA output cannot handle.
In cmd.exe the classic form also works:  siesta.exe < my_system.fdf > my_system.out

Also included
-------------
The QM/MM driver siesta_qmmm (also with "QMMM.Driver.Type pipe") and the
"pipes" way of running SIESTA as a subroutine. On Windows the pipes are
emulated; siesta.exe is started directly and is looked up in the folder of the
calling program, the working folder and PATH.

Not available in this build
---------------------------
- MPI (and therefore ScaLAPACK, ELPA, ELSI, PEXSI). Use OpenMP threads, or the
  separate MPI package (SIESTA-5.4.2-win64-mpi).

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
Day la ban SIESTA chay truc tiep tren Windows, khong can WSL.
1. Them thu muc bin vao PATH:   $env:PATH = "C:\...\SIESTA-5.4.2-win64\bin;" + $env:PATH
2. Vao thu muc co tep .fdf va cac tep gia the (.psf/.psml).
3. Chay:   $env:OMP_NUM_THREADS = 6
           siesta.exe -o ten_bai.out ten_bai.fdf
   (khong dung dau ">" trong PowerShell: tep ket qua se o dang UTF-16)
Ban nay khong co MPI (dung OpenMP, hoac dung goi rieng SIESTA-5.4.2-win64-mpi).
Trinh dieu khien QM/MM siesta_qmmm chay duoc.
