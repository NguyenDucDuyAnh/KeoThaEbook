---
name: keothaebook
description: Phát triển, sửa lỗi và phát hành Kéo Thả Ebook (tool PowerShell chuyển sách sang AZW3 bằng Calibre rồi chép vào Kindle). Dùng khi tác giả báo lỗi của khách (ảnh chụp, KeoThaEbook.log), muốn thêm tính năng, ra bản mới (v1.6...), viết bài đăng Facebook/Threads/X/nhóm, hoặc hỏi về repo GitHub, Release, link tải.
---

# Kéo Thả Ebook

Tool miễn phí cho Windows: kéo thả sách (EPUB, Word, PDF, truyện tranh...) → Calibre chuyển sang AZW3 → chép vào `<Kindle>\documents` qua USB.

- Repo: https://github.com/NguyenDucDuyAnh/KeoThaEbook (nhánh `main`)
- Link tải để đăng bài: **https://tinyurl.com/keothaebook** → `releases/latest` (tự theo bản mới, không cần tạo link mới)
- Link cũ trỏ Drive (bản v1.5, không còn cập nhật): `tinyurl.com/2499okdc` (thư mục), `tinyurl.com/249rqrge` (file)

## Người dùng là ai

- **Tác giả** không phải dân dev, hay dùng điện thoại Android, nhắn tiếng Việt thân mật ("bro", "ae"). Trả lời tiếng Việt, ngắn, từng bước cụ thể; việc nào tác giả phải tự bấm thì chỉ rõ nút nào, ở đâu.
- **Khách** dùng tool là người không rành máy tính. Mọi thông báo trong tool phải tiếng Việt, dễ hiểu, nói cách sửa chứ không chỉ báo lỗi. Cửa sổ không được tự tắt khi lỗi (đã có `trap` + `Exit-Tool` chờ Enter khi `-Pause`).

## Cấu trúc

| File | Vai trò |
|---|---|
| `KeoThaEbook.ps1` | Toàn bộ logic. **UTF-8 có BOM + CRLF**, chạy trên **Windows PowerShell 5.1** |
| `KeoThaEbook.bat` | Gọi ps1 với `-ExecutionPolicy Bypass -Pause`, `chcp 65001`. CRLF, ASCII |
| `KeoThaEbook.sh` | Bản Linux/macOS, cùng tính năng. LF, phải chạy trên **bash 3.2** (macOS). Sửa tính năng thì sửa cả hai bản |
| `KeoThaEbook-sach.py` | Dùng chung cho cả ba hệ, chạy bằng `calibre-debug -e`. Lệnh `xep` (cuốn nào đi đâu, chép hay chuyển) và `pdf` (ghép lại câu văn thành HTML). Python 3.8+, chỉ thư viện chuẩn. Thiếu file này thì tool vẫn chuyển như v1.6 |
| `KeoThaEbook.command` | macOS: bấm đúp để mở `KeoThaEbook.sh` |
| `README-Linux-macOS.md` | Hướng dẫn riêng, nằm trong zip Linux/macOS |
| `tests/test_unix.py` | Test bản Linux/macOS (Kindle giả, terminal giả lập) |
| `.github/release-notes.md` | Mô tả Release, sửa lại cho mỗi bản mới |
| `README.md` / `README.en.md` | Hướng dẫn (VI là chính). Nằm cả trong zip cho người dùng |
| `CHANGELOG.md` | Lịch sử phiên bản, bản mới trên cùng, dạng `## [1.6] - YYYY-MM-DD` |
| `LICENSE.txt` | Điều khoản riêng: miễn phí, được sửa code, **cấm bán lại**. Không phải open source; đừng gọi là "open source" |
| `tests/Test-KeoThaEbook.ps1` | Test tự động (ASCII-only). Tạo Kindle giả trong %TEMP% |
| `.github/workflows/test.yml` | Mỗi lần push `main`/PR: PSScriptAnalyzer + cài Calibre (choco) + chạy test trên windows-latest |
| `.github/workflows/release.yml` | Khi Release được Publish: kiểm tag khớp `$Version`, đóng 2 zip (Windows, Linux-macOS), đính vào Release. Đẩy tag `vX.Y` thì tự tạo Release |

Luồng chính trong ps1: tìm Calibre (`-Calibre` → `calibre-path.txt` → vị trí quen thuộc/registry → quét ổ đĩa → hỏi người dùng) → tìm Kindle (ổ có `documents` + `system`) → `Invoke-Batch` (gom file, lọc trùng/đã có, `Get-BookPlan` hỏi `KeoThaEbook-sach.py`, `Invoke-Background` chạy Calibre, chép qua `.stktmp` rồi đổi tên) → vòng lặp kéo thả khi `-Pause`.

## Quy tắc khi sửa code

1. Giữ **BOM + CRLF** cho `.ps1`. Sau khi sửa bằng công cụ trên Linux, kiểm tra lại: `file KeoThaEbook.ps1` phải ra "UTF-8 (with BOM) ... CRLF". Thiếu BOM là PowerShell 5.1 hiện tiếng Việt thành ký tự lỗi.
2. Chỉ dùng tính năng có trong **PowerShell 5.1** (không `??`, `?.`, ternary, `-Parallel`, `&&`).
3. Trong `switch`, không dùng `continue`/`break` với ý định điều khiển vòng lặp ngoài; dùng `if/elseif`.
4. Đường dẫn tiếng Việt có dấu, có dấu cách là chuyện thường: luôn `-LiteralPath`, luôn bọc ngoặc kép khi truyền cho tiến trình khác.
5. Không bao giờ làm Kindle dính file dở: chép ra tên tạm rồi `Move-Item`.
6. Lỗi của khách → thêm một case vào `tests/Test-KeoThaEbook.ps1` nếu tái hiện được bằng Kindle giả.

## Kiểm tra trước khi push

- Trên Linux (không có Calibre/Windows): tải PowerShell cho Linux từ GitHub Releases của PowerShell vào scratchpad, chạy `pwsh -NoProfile -File tests/Test-KeoThaEbook.ps1`. Phần 1–3 (BOM, CRLF, cú pháp, số phiên bản) phải PASS; phần 4 sẽ SKIP.
- Phần chuyển sách thật chỉ chạy trên GitHub Actions. Sau khi push, chờ run xong rồi xem log:
  `gh run list -R NguyenDucDuyAnh/KeoThaEbook -L 3` và `gh run view <id> -R NguyenDucDuyAnh/KeoThaEbook --log | grep -E "\[(PASS|FAIL|SKIP)\]"`.
  Đừng báo "đã test trên Windows" nếu chưa thấy các dòng PASS của phần 4.
- `gh` trong phiên Claude Code không dùng GraphQL: dùng `gh api repos/NguyenDucDuyAnh/KeoThaEbook/...` (REST) thay cho `gh release view`.

## Ra bản mới (ví dụ v1.6)

1. Sửa code + thêm test.
2. Đổi số phiên bản ở **4 chỗ** (test sẽ báo nếu quên): `$Version` và dòng `.SYNOPSIS` trong ps1; dòng đầu `README.md`; dòng đầu `README.en.md`; mục mới trên cùng `CHANGELOG.md`. Nếu cần, cập nhật mục "Lịch sử phiên bản" ngắn trong `README.md`.
3. Commit, push `main`, chờ Test xanh.
4. Sửa `VERSION` trong `KeoThaEbook.sh`, tiêu đề `README-Linux-macOS.md` và `.github/release-notes.md`, rồi đẩy tag `v1.6`: workflow tự tạo Release. Không đẩy được tag thì hướng dẫn tác giả:
   `https://github.com/NguyenDucDuyAnh/KeoThaEbook/releases/new` → **Tag: Select tag** → gõ `v1.6` → bấm "+ Create new tag" → Title `Kéo Thả Ebook v1.6` → dán mô tả → **Publish release**.
   Sửa Release đã có: nút ✏️ cạnh "Compare" → **Update release**.
5. Khoảng 1 phút sau, kiểm tra zip đã được đính kèm:
   `gh api repos/NguyenDucDuyAnh/KeoThaEbook/releases/tags/v1.6 -q '.assets[].name'`
6. Viết bài đăng (xem `references/bai-dang.md`), dùng link `https://tinyurl.com/keothaebook`.

Mô tả Release: mở đầu bằng giới thiệu **tool là gì** cho người lạ (tác giả muốn vậy), phần "Mới trong vN" để ngắn ở cuối, có đoạn tiếng Anh ngắn. Luôn dặn: tải `KeoThaEbook-vX.zip` ở **Assets**, đừng tải "Source code".

## Lưu ý khác

- Tool không gỡ DRM; giữ nguyên câu này trong README, Release, bài đăng.
- Không nhân danh Amazon; Kindle là nhãn hiệu của Amazon.
- Không đưa ảnh QR ủng hộ lên kho hay vào file zip, vì lộ số tài khoản.
- tinyurl tạo link mới được qua `https://tinyurl.com/api-create.php?url=...&alias=...`, nhưng **không sửa được** link đã có (cần tài khoản của tác giả).
