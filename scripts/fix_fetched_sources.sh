#!/usr/bin/env bash
# Fix sources that SIESTA's build system downloads at configure time and that
# therefore cannot be covered by patches/ (which apply to the SIESTA tarball).
# Called by 3_build.sh between the configure and the compile step.
# Safe to run more than once; works whether the files have LF or CRLF endings.
#   fix_fetched_sources.sh <CMake build dir>
set -euo pipefail
BLD=$1

# NTPoly (inside ELSI, MPI variant only) calls the MPI-1 routine
# MPI_Type_extent with a default INTEGER. Microsoft MPI declares that argument
# as INTEGER(MPI_ADDRESS_KIND), so the calls do not compile. Use
# MPI_Type_get_extent (MPI-2), whose arguments are unambiguous.
for f in "$BLD"/_deps/elsi-src/external/NTPoly/src/{TripletModule,PSMatrixModule}.f90; do
  [ -f "$f" ] || continue
  grep -q 'CALL MPI_Type_extent' "$f" || continue
  n=$(grep -c 'CALL MPI_Type_extent' "$f")
  sed -i -E \
    -e 's/^( *)INTEGER :: bytes_per_int,[^\r]*/&\n\1INTEGER(KIND = MPI_ADDRESS_KIND) :: nt_lb, nt_extent/' \
    -e 's/CALL MPI_Type_extent\(([A-Za-z_]+), ([A-Za-z_]+), ierr\)/CALL MPI_Type_get_extent(\1, nt_lb, nt_extent, ierr); \2 = INT(nt_extent)/' \
    "$f"
  if grep -q 'CALL MPI_Type_extent' "$f" ||
     [ "$(grep -c 'CALL MPI_Type_get_extent' "$f")" -ne "$n" ] ||
     ! grep -q ':: nt_lb, nt_extent' "$f"; then
    echo "ERROR: could not fix $f (NTPoly source has changed?)" >&2
    exit 1
  fi
  echo "   fixed: NTPoly $(basename "$f") ($n calls: MPI_Type_extent -> MPI_Type_get_extent)"
done

# ELSI (MPI variant only) passes 64-bit counters (nnz_g, nnz_l_sp, ...) as the
# "count" argument of MPI calls. With "include 'mpif.h'" nobody checks this;
# the Microsoft MPI module has explicit interfaces and the compiler rejects
# it. Convert the value explicitly - the result is the same number.
# (Only the counters nnz_l_sp, nnz_l_sp1 and nnz_g: a buffer must never be
# wrapped in int().)
for f in "$BLD"/_deps/elsi-src/src/{elsi_rw,elsi_pexsi}.f90; do
  [ -f "$f" ] || continue
  before=$(grep -cE ',int\(([A-Za-z0-9_]+%)*nnz_' "$f" || true)
  # count is the 3rd argument of MPI_Allreduce, and the only nnz_* argument
  # after the buffer(s) in the other routines
  sed -i -E \
    -e '/call MPI_(File_[A-Za-z_]+|Bcast|Send|Recv)\(/I s/,(([A-Za-z0-9_]+%)*nnz_(l_sp1?|g)),/,int(\1),/g' \
    -e 's/(call MPI_Allreduce\([^,()]+,[^,()]+),(([A-Za-z0-9_]+%)*nnz_(l_sp1?|g)),/\1,int(\2),/I' \
    "$f"
  after=$(grep -cE ',int\(([A-Za-z0-9_]+%)*nnz_' "$f" || true)
  [ "$after" -gt "$before" ] && echo "   fixed: ELSI $(basename "$f") ($((after-before)) MPI calls with a 64-bit count)"
done

# ELPA (inside ELSI, MPI variant only) allocates aligned memory with
# posix_memalign() and releases it with free(). Windows has neither pair;
# its equivalents are _aligned_malloc() / _aligned_free(). The module below
# keeps the two names ELPA uses and maps them to the Windows functions.
f=$(ls "$BLD"/_deps/elsi-src/external/ELPA/ELPA-2020*/src/aligned_mem.f90 2>/dev/null | head -1 || true)
if [ -n "$f" ] && grep -q 'name="posix_memalign"' "$f"; then
  cat > "$f" <<'EOT'
! SIESTA for Windows: replacement of ELPA's aligned_mem module.
! posix_memalign()/free() do not exist on Windows; use the C runtime's
! _aligned_malloc()/_aligned_free() instead. In ELPA, free() from this module
! is only ever called on memory obtained from posix_memalign().
module aligned_mem
   use, intrinsic :: iso_c_binding

   implicit none

   interface
      function win32_aligned_malloc(size, alignment) result(ptr) &
            bind(C, name="_aligned_malloc")
         import c_size_t, c_ptr
         type(c_ptr) :: ptr
         integer(kind=c_size_t), intent(in), value :: size, alignment
      end function
   end interface

   interface
      subroutine free(ptr) bind(C, name="_aligned_free")
         import c_ptr
         type(c_ptr), value :: ptr
      end subroutine
   end interface

contains

   function posix_memalign(memptr, alignment, size) result(error)
      integer(kind=c_int) :: error
      type(c_ptr), intent(inout) :: memptr
      integer(kind=c_intptr_t), intent(in), value :: alignment, size

      memptr = win32_aligned_malloc(int(size, kind=c_size_t), &
                                    int(alignment, kind=c_size_t))
      if (c_associated(memptr)) then
         error = 0_c_int
      else
         error = 12_c_int   ! ENOMEM
      end if
   end function

end module
EOT
  echo "   fixed: ELPA aligned_mem.f90 (posix_memalign/free -> _aligned_malloc/_aligned_free)"
fi
exit 0
