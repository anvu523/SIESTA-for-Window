# SIESTA cho Windows — hướng dẫn tiếng Việt

Repo này chứa các bản vá và script để build **SIESTA 5.4.2 chạy trực tiếp trên
Windows 10/11 64-bit**. Khi chạy không cần WSL, Cygwin hay MSYS2.

## Có gì trong bản build

Từ cùng một bộ mã nguồn đã vá có thể build hai biến thể:

| | Biến thể OpenMP (mặc định) | Biến thể MPI (`SIESTA_VARIANT=mpi`) |
|---|---|---|
| Chạy song song | nhiều luồng OpenMP | nhiều tiến trình MPI (Microsoft MPI), kèm OpenMP |
| Bộ giải song song | LAPACK đa luồng | ScaLAPACK, ELPA (`Diag.Algorithm elpa`), ELSI kèm ELPA, OMM, NTPoly, PEXSI và giao diện PEXSI riêng của SIESTA (`SolutionMethod pexsi`) |
| NetCDF | NetCDF-4 | NetCDF-4 có ghi/đọc song song (MPI-IO), bật bằng `CDF.MPI T` |
| Cần cài thêm khi chạy | không | Microsoft MPI (miễn phí, có lệnh `mpiexec`) |
| Thư mục gói | `SIESTA-5.4.2-win64` | `SIESTA-5.4.2-win64-mpi` |

Cả hai đều có `siesta.exe`, `tbtrans.exe` và các tiện ích đi kèm (`grid2cube`,
`rho2xsf`, `denchar`, `gnubands`, `eigfat2plot`, `fat`, `vibra`, …), dùng
OpenBLAS, libxc, NetCDF-4, FFTW3, DFT-D3, flook (điều khiển bằng Lua) và
Wannier90, chạy được trên mọi CPU 64-bit sản xuất từ khoảng năm 2009.

Các chức năng mà trên Linux cần named pipe (FIFO) cũng chạy được: trình điều
khiển QM/MM `siesta_qmmm` với `QMMM.Driver.Type pipe`, gọi SIESTA như chương
trình con qua pipe (`MD.TypeOfRun forces`) và thư viện `libsiestaqmmm`.

Dùng máy cá nhân thì biến thể OpenMP là đủ và đơn giản nhất. Biến thể MPI có
lợi khi hệ lớn hoặc nhiều điểm k, và là biến thể duy nhất có ELSI/ELPA/PEXSI.

Không có:

- Các nhánh **GPU** của ELPA: cần bộ CUDA, mà thư viện CUDA trên Windows làm cho trình biên dịch của Microsoft chứ không dùng được với MinGW-w64.
- Thư viện **ELPA cài ngoài** (`SIESTA_WITH_ELPA`): hệ thống build của ELPA không hỗ trợ Windows. Bản ELPA đi kèm ELSI được dùng thay, cả qua ELSI lẫn qua `Diag.Algorithm elpa`.
- **CheSS** (còn ở mức thử nghiệm trong SIESTA, cần các thư viện BigDFT vốn không có cho Windows).

## Cách chạy

Bản dựng sẵn (hai tệp zip, không cần tự build) nằm ở trang
[Releases](https://github.com/anvu523/SIESTA-for-Window/releases): tải về,
giải nén ra một thư mục bất kỳ.

Biến thể OpenMP, trong PowerShell:

```powershell
$env:PATH = "C:\duong\dan\SIESTA-5.4.2-win64\bin;" + $env:PATH
cd C:\duong\dan\toi\bai
$env:OMP_NUM_THREADS = 6
siesta.exe -o ten_bai.out ten_bai.fdf
```

Biến thể MPI (cài Microsoft MPI một lần: `winget install -e --id Microsoft.msmpi`):

```powershell
$env:PATH = "C:\duong\dan\SIESTA-5.4.2-win64-mpi\bin;" + $env:PATH
cd C:\duong\dan\toi\bai
$env:OMP_NUM_THREADS = 1
mpiexec -n 4 siesta.exe -o ten_bai.out ten_bai.fdf
```

- Thư mục bài phải có tệp `.fdf` và các tệp giả thế (`.psf` hoặc `.psml`).
- Tùy chọn `-o` bảo SIESTA tự ghi kết quả vào tệp. Đừng dùng dấu `>` trong Windows PowerShell: tệp kết quả sẽ ở dạng UTF-16, nhiều công cụ đọc kết quả của SIESTA không đọc được.
- `OMP_NUM_THREADS` (bản OpenMP) hoặc số sau `-n` (bản MPI) nên bằng số lõi thật của máy. Với MPI đừng đặt nhiều hơn số lõi thật: các tiến trình đang chờ vẫn chiếm CPU nên chạy sẽ chậm đi rất nhiều.
- Khi dòng cuối của tệp `.out` là `Job completed` thì bài đã chạy xong.
- Lần chạy đầu tiên có thể chậm do Windows Defender quét các tệp mới.

## Tự build

1. Cài [MSYS2](https://www.msys2.org), mở cửa sổ **UCRT64**.
2. Tải repo này về rồi chạy:

   ```bash
   bash scripts/build_all.sh                      # biến thể OpenMP
   SIESTA_VARIANT=mpi bash scripts/build_all.sh   # biến thể MPI
   ```

   Biến thể MPI cần cài Microsoft MPI trước (cần quyền quản trị, làm một lần):
   `winget install -e --id Microsoft.msmpi`.

Script tự tải mã nguồn chính thức, kiểm tra SHA-256, áp bản vá, biên dịch,
chạy bộ kiểm thử, đóng gói vào `dist/SIESTA-5.4.2-win64` (hoặc `-win64-mpi`)
rồi chạy thử gói vừa đóng. Với biến thể MPI, script còn tải và build HDF5,
NetCDF-C, NetCDF-Fortran có hỗ trợ ghi song song (các gói có sẵn của MSYS2
không có). Sau mỗi giai đoạn script lưu một mốc, nên nếu bị ngắt giữa
chừng thì chạy lại sẽ tiếp tục từ giai đoạn dở. Hai biến thể dùng chung mã
nguồn nhưng có thư mục build riêng. Sau khi `git pull`, chỉ cần chạy lại:
script tự áp lại các bản vá đã đổi và chỉ biên dịch lại phần thay đổi.

Mỗi lần đẩy mã lên GitHub, hai biến thể được build và kiểm thử tự động bằng
GitHub Actions (`.github/workflows/build.yml`); gói kết quả tải được ở mục
Actions của repo.

Kết quả kiểm thử: [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).

## Giấy phép

SIESTA là phần mềm tự do theo GPL v3; các bản vá ở đây dùng cùng giấy phép.
Dự án này không thuộc và không được nhóm phát triển SIESTA bảo trợ.
