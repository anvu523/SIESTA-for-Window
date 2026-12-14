# SIESTA cho Windows — hướng dẫn tiếng Việt

Repo này chứa các bản vá và script để build **SIESTA 5.4.2 chạy trực tiếp trên
Windows 10/11 64-bit**. Khi chạy không cần WSL, Cygwin hay MSYS2.

## Có gì trong bản build

- `siesta.exe`, `tbtrans.exe` và các tiện ích đi kèm (`grid2cube`, `rho2xsf`, `denchar`, `gnubands`, `eigfat2plot`, `fat`, `vibra`, …).
- Chạy nhiều lõi bằng OpenMP.
- Thư viện: OpenBLAS, libxc, NetCDF-4, FFTW3, DFT-D3, flook (điều khiển bằng Lua), Wannier90.
- Chạy được trên mọi CPU 64-bit sản xuất từ khoảng năm 2009.

Không có:

- **MPI** (kéo theo ScaLAPACK, ELPA, ELSI, PEXSI). Dùng OpenMP thay thế.
- **Trình điều khiển QM/MM `siesta_qmmm`** và `QMMM.Driver.Type pipe`, vì chúng cần named pipe kiểu POSIX mà Windows không có. Khi gọi, chương trình báo lỗi rõ ràng chứ không treo.

## Cách chạy

Mở PowerShell:

```powershell
$env:PATH = "C:\duong\dan\SIESTA-5.4.2-win64\bin;" + $env:PATH
cd C:\duong\dan\toi\bai
$env:OMP_NUM_THREADS = 6
siesta.exe ten_bai.fdf > ten_bai.out
```

- Thư mục bài phải có tệp `.fdf` và các tệp giả thế (`.psf` hoặc `.psml`).
- `OMP_NUM_THREADS` nên đặt bằng số lõi thật của máy.
- Khi dòng cuối của tệp `.out` là `Job completed` thì bài đã chạy xong.
- Lần chạy đầu tiên có thể chậm do Windows Defender quét các tệp mới.

## Tự build

1. Cài [MSYS2](https://www.msys2.org), mở cửa sổ **UCRT64**.
2. Tải repo này về rồi chạy:

   ```bash
   bash scripts/build_all.sh
   ```

Script tự tải mã nguồn chính thức, kiểm tra SHA-256, áp bản vá, biên dịch,
chạy bộ kiểm thử và đóng gói vào `dist/SIESTA-5.4.2-win64`. Sau mỗi giai đoạn
script lưu một mốc, nên nếu bị ngắt giữa chừng thì chạy lại sẽ tiếp tục từ
giai đoạn dở. Build mất khoảng 10–15 phút.

Kết quả kiểm thử: [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md).

## Giấy phép

SIESTA là phần mềm tự do theo GPL v3; các bản vá ở đây dùng cùng giấy phép.
Dự án này không thuộc và không được nhóm phát triển SIESTA bảo trợ.
