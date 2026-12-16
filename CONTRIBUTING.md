# Góp ý & sửa code

Cảm ơn bạn muốn giúp Kéo Thả Ebook! 🙏 *(English below)*

Khi gửi bản sửa (Pull Request), bạn đồng ý để phần sửa đó được dùng theo [`LICENSE.txt`](LICENSE.txt).

## Báo lỗi
Mở **Issue** mới, chọn mẫu "Báo lỗi" và điền đủ thông tin: đời Kindle, bản Windows, định dạng file, nội dung `KeoThaEbook.log`.

## Sửa code
1. Fork repo, tạo nhánh mới.
2. Sửa `KeoThaEbook.ps1`. Lưu ý:
   - Phải chạy được trên **Windows PowerShell 5.1** (có sẵn trong Windows), không chỉ PowerShell 7.
   - Giữ file ở dạng **UTF-8 có BOM**, xuống dòng **CRLF** (file `.gitattributes` đã lo phần xuống dòng). Thiếu BOM thì PowerShell 5.1 hiện tiếng Việt thành ký tự lỗi.
   - Thông báo cho người dùng viết bằng tiếng Việt, ngắn, dễ hiểu với người không rành máy tính.
3. Chạy thử: `powershell -ExecutionPolicy Bypass -File tests\Test-KeoThaEbook.ps1`
   (cần cài Calibre; bài test tạo một "Kindle giả" trong thư mục tạm, không đụng tới Kindle thật).
4. Đổi bản mới: sửa `$Version` trong script, tiêu đề `README.md`, `README.en.md` và thêm mục trong `CHANGELOG.md`.
5. Mở Pull Request. GitHub sẽ tự chạy test trên máy Windows.

## Phát hành bản mới (dành cho tác giả)
Tạo tag dạng `v1.6` (Releases → Draft a new release → Choose a tag → gõ `v1.6` → Publish). GitHub tự đóng gói file zip và đính kèm vào Release.

---

## English
By sending a pull request you agree your contribution is used under [`LICENSE.txt`](LICENSE.txt).

- **Bugs:** open an issue using the bug template; attach `KeoThaEbook.log`.
- **Code:** must run on Windows PowerShell 5.1; keep `KeoThaEbook.ps1` as UTF-8 **with BOM** and CRLF. User-facing text is Vietnamese.
- **Test:** `powershell -ExecutionPolicy Bypass -File tests\Test-KeoThaEbook.ps1` (needs Calibre; uses a fake Kindle folder in %TEMP%).
- **Release:** push a `vX.Y` tag; the release workflow builds and attaches the zip.
