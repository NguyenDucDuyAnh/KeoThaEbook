# Lịch sử phiên bản

Ghi lại các thay đổi của Kéo Thả Ebook. Bản mới nhất ở trên cùng.

## [1.7] - 2026-12-25

Các phần mới đã qua test tự động với Kindle giả, chưa thử trên Kindle thật.

### Thêm mới
- PDF có chữ được ghép lại câu văn trước khi chuyển: bỏ số trang và đầu trang lặp lại, nối câu bị cắt khi sang trang, đọc đúng thứ tự sách hai cột, giữ bảng có kẻ khung, tách chú thích và ô trích dẫn, có bìa và mục lục. Không ghép được thì tự dùng cách cũ. Muốn dùng cách cũ: `-OldPdf` / `--old-pdf`.
- Tự chia sách khi Kindle có KOReader: EPUB, PDF scan, PDF khoá sao chép, PDF font cũ chép nguyên file vào thư mục sách của KOReader; còn lại vào `documents`. Máy không có KOReader thì mọi thứ vào `documents`. Tắt bằng `-NoSplit` / `--no-split`.
- Thả thư mục: hiện danh sách trước, bấm Enter mới chép. Tài liệu ngắn được để lại, muốn chép thì gõ `T` hoặc thêm `-IncludeShort` / `--include-short`.
- Nhận cả file AZW3 (chép nguyên file).
- File mới `KeoThaEbook-sach.py`, chạy bằng Python có sẵn trong Calibre, dùng chung cho Windows, Linux và macOS.

### Thay đổi
- MOBI, PRC, AZW được chép nguyên file thay vì chuyển sang AZW3.
- PDF scan, PDF khoá sao chép và PDF font cũ (VNI/TCVN3) được chép nguyên file, vì chuyển ra sẽ trống hoặc lỗi chữ.
- Sách có DRM được báo và bỏ qua ngay từ đầu.

### Sửa lỗi
- Windows: thư mục có đường dẫn dài hơn 260 ký tự làm tool dừng ngang.

## [1.6] - 2026-12-25

### Thêm mới
- Bản cho Linux và macOS: `KeoThaEbook.sh`, xem `README-Linux-macOS.md`. Mới thử trên máy ảo với Kindle giả, chưa thử với Kindle thật.
- Đồng hồ chạy từng giây và phần trăm (lấy từ Calibre) trong lúc chuyển, để biết tool không bị treo.
- Ghi thời gian chuyển của từng cuốn và tổng thời gian cả lượt.
- Báo trước khi gặp PDF từ 5 MB trở lên, vì loại này thường lâu.
- `KeoThaEbook.log` ghi cả cuốn chuyển xong kèm thời gian, không chỉ ghi lỗi.

## [1.5] - 2026-12-16

### Sửa lỗi
- Không tìm thấy Calibre thì không tắt cửa sổ ngay nữa.

### Thêm mới
- Tự quét các ổ đĩa để tìm Calibre, kể cả khi để ở thư mục tên lạ (ví dụ `D:\Phần mềm\...`).
- Vẫn không thấy thì hỏi ngay trong cửa sổ: kéo thả `ebook-convert.exe` hoặc thư mục Calibre vào, gõ `1` để chọn file, `2` để tự cài Calibre bằng winget, `3` để mở trang tải.
- Nhớ đường dẫn Calibre trong `calibre-path.txt` cho lần sau.
- `-Calibre` nhận cả đường dẫn thư mục, và chấp nhận cả khi dán nguyên dòng `-Calibre "..."`.
- Kiểm tra Calibre có chạy được thật không (loại trường hợp chỉ copy lẻ file `ebook-convert.exe`).

## [1.4]
- Đổi tên thành Kéo Thả Ebook.
- Thêm điều khoản sử dụng, báo rõ khi gặp sách có DRM, thêm mã QR ủng hộ.

## [1.3]
- Dừng giữa chừng bằng Q / Esc / Ctrl+C.
- Chép qua file tạm để Kindle không bao giờ dính file chép dở.

## [1.2]
- Bấm đúp mở tool rồi kéo sách thả thẳng vào cửa sổ, bấm Enter là chuyển, kéo được nhiều lượt.
- Thêm dòng `===> XONG` để biết đã chép xong.

## [1.1]
- Thêm shortcut "Kéo thả sách vào đây" để kéo nhiều file cùng lúc (trước đây file .bat tự tắt khi kéo nhiều file).
- Khi gặp lỗi nghiêm trọng, cửa sổ hiện lỗi và chờ người dùng đọc thay vì tự tắt.

## [1.0]
- Bản đầu tiên.
