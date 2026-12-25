# Kéo Thả Ebook v1.7 cho Linux và macOS

🇻🇳 Tiếng Việt · 🇬🇧 [English below](#english)

Chuyển sách sang **AZW3** bằng Calibre rồi chép vào Kindle qua cáp USB, giống bản Windows. Miễn phí.

> **Bản mới, đang cần người thử.** Bản này đã qua test tự động trên máy ảo Ubuntu và macOS với một Kindle giả, nhưng tác giả chưa thử với Kindle thật trên hai hệ này. Gặp lỗi thì báo giúp ở mục [Issues](https://github.com/NguyenDucDuyAnh/KeoThaEbook/issues/new/choose).

## Cần có

- [Calibre](https://calibre-ebook.com/download). Trên Linux, dùng bản tải từ trang chủ hoặc từ kho của hệ điều hành. Tool chưa tự nhận Calibre cài bằng Flatpak hoặc Snap.
- Kindle phải **hiện thành một ổ đĩa** khi cắm cáp. Một số đời Kindle mới kết nối kiểu MTP nên không hiện thành ổ đĩa, tool sẽ không tìm thấy.
- File `.doc` (Word đời cũ): macOS đọc được sẵn, Linux cần LibreOffice. File `.docx` không cần gì thêm.

## Cách dùng trên macOS

1. Giải nén file zip, cắm Kindle và mở khoá màn hình.
2. Mở **Terminal**, gõ `bash` rồi một dấu cách, kéo file `KeoThaEbook.sh` vào cửa sổ Terminal và bấm **Enter**.
3. Khi hiện dòng **"KÉO THẢ file hoặc thư mục vào cửa sổ này"**, kéo sách vào rồi bấm **Enter**.
4. Thấy **`===> XONG`** là đã chép xong. Bấm Enter để thoát, **Eject** Kindle rồi mới rút cáp.

Có thể bấm đúp `KeoThaEbook.command` thay cho bước 2, nhưng macOS sẽ chặn ở lần đầu vì tool không có chữ ký của Apple. Muốn dùng cách này thì vào **System Settings → Privacy & Security**, bấm **Open Anyway**.

Nếu macOS hỏi quyền truy cập ổ rời hoặc thư mục Downloads thì bấm cho phép, nếu không Terminal không đọc được sách.

## Cách dùng trên Linux

1. Giải nén file zip, cắm Kindle, mở khoá màn hình và bấm vào ổ Kindle trong trình quản lý file để gắn ổ.
2. Mở Terminal trong thư mục vừa giải nén, chạy `./KeoThaEbook.sh`
3. Kéo sách vào cửa sổ Terminal rồi bấm **Enter**. Nếu Terminal không nhận kéo thả thì dán đường dẫn vào.
4. Thấy **`===> XONG`** thì bấm Enter để thoát, tháo ổ Kindle an toàn rồi mới rút cáp.

**Kéo cả thư mục lẫn lộn:** tool hiện danh sách cuốn nào đi đâu rồi đợi bạn bấm **Enter** (gõ `K` để thôi, `T` để chép cả tài liệu ngắn).

**Sách chép vào đâu:** Kindle bình thường thì vào `documents`. Kindle có cài KOReader thì EPUB và PDF scan được chép nguyên file vào thư mục sách của KOReader, tool tự nhận. PDF có chữ được ghép lại câu văn rồi mới chuyển sang AZW3.

Nhớ để `KeoThaEbook-sach.py` cạnh `KeoThaEbook.sh`.

**Dừng giữa chừng:** bấm **Q**, **Esc** hoặc **Ctrl+C**. Sách đã chép vẫn còn, cuốn đang dở không bị chép vào.

## Tuỳ chọn

```bash
./KeoThaEbook.sh ~/Sach                         # chuyển cả thư mục
./KeoThaEbook.sh ~/Sach --exclude '*GIOI THIEU*'
./KeoThaEbook.sh --formats pdf                  # chuyển cả PDF đang có trên Kindle
./KeoThaEbook.sh ~/Sach --include-short         # chép cả tài liệu ngắn trong thư mục
./KeoThaEbook.sh ~/Sach --no-split              # dồn hết vào documents dù có KOReader
./KeoThaEbook.sh a.pdf --old-pdf                # chuyển PDF theo cách cũ
./KeoThaEbook.sh --kindle /Volumes/Kindle       # chỉ định ổ Kindle
./KeoThaEbook.sh --remove-original --dry-run    # xem trước file gốc sẽ bị xoá
./KeoThaEbook.sh --help
```

> ⚠️ `--remove-original` xoá hẳn file gốc trên Kindle, không lấy lại được. Hãy chạy kèm `--dry-run` trước.

Tool không gửi dữ liệu đi đâu và **không gỡ DRM**. Lỗi được ghi vào `KeoThaEbook.log` cạnh script. Điều khoản: [`LICENSE.txt`](LICENSE.txt). Không liên kết với Amazon; Kindle là nhãn hiệu của Amazon.com, Inc.

---

## English

Converts ebooks to **AZW3** with Calibre and copies them to a Kindle over USB. On-screen messages are in Vietnamese.

> **New, testers wanted.** Automated tests pass on Ubuntu and macOS virtual machines with a fake Kindle folder. It has not yet been tried with a physical Kindle on either system.

- **Requirements:** [Calibre](https://calibre-ebook.com/download) (Flatpak/Snap installs are not detected) and a Kindle that shows up as a drive. Newer models that connect over MTP are not supported.
- **macOS:** open Terminal, type `bash` and a space, drag `KeoThaEbook.sh` in, press Enter. Then drag books into the window and press Enter. Double-clicking `KeoThaEbook.command` also works after you allow it under System Settings → Privacy & Security.
- **Linux:** mount the Kindle, run `./KeoThaEbook.sh`, drag books into the terminal, press Enter.
- Dropping a folder lists where each book goes and waits for Enter (`K` cancels, `T` includes short files). With KOReader on the Kindle, EPUBs and scanned PDFs go to its book folder unchanged. Keep `KeoThaEbook-sach.py` next to the script.
- `===> XONG` means done. Press Enter on an empty line to quit, then eject the Kindle. **Q**, **Esc** or **Ctrl+C** stops safely.
- Options: `./KeoThaEbook.sh --help`. The tool sends no data anywhere and does not remove DRM.
