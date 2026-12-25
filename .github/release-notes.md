## 📚 Kéo Thả Ebook: chép sách vào Kindle chỉ bằng kéo thả

Tool **miễn phí**: chuyển sách (EPUB, Word, PDF, truyện tranh...) sang **AZW3** rồi chép thẳng vào máy đọc sách Kindle qua cáp USB. Không cần gửi email, không cần tài khoản Amazon.

### 📥 Tải về (mục **Assets** bên dưới)
- **Windows 10/11:** `KeoThaEbook-v1.7.zip`
- **Linux / macOS:** `KeoThaEbook-v1.7-Linux-macOS.zip`

Tải xong thì **giải nén** ra một thư mục. *(Đừng tải "Source code", đó là mã nguồn dành cho người muốn sửa code.)*

### 🚀 Cách dùng trên Windows
1. Cắm Kindle vào máy, mở khoá màn hình Kindle
2. Bấm đúp `KeoThaEbook.bat`
3. Kéo sách vào cửa sổ rồi bấm Enter
4. Thấy dòng **XONG** là đã chép xong. Nhớ **Eject** Kindle trước khi rút cáp

Linux và macOS: xem [hướng dẫn riêng](https://github.com/NguyenDucDuyAnh/KeoThaEbook/blob/main/README-Linux-macOS.md).

### ✨ Mới trong v1.7
- **PDF chuyển ra liền câu:** ít bị ngắt giữa chừng khi sang trang hơn hẳn, bỏ số trang lẫn vào chữ; đọc được sách hai cột, giữ bảng có kẻ khung, chú thích và ảnh
- **Kéo cả thư mục lẫn lộn cũng được:** tool hiện danh sách trước, tự để riêng giấy tờ ngắn
- **Tự chia sách** nếu Kindle có KOReader; máy bình thường thì mọi thứ vào `documents` như cũ

Đang dùng bản cũ: giải nén đè lên thư mục cũ, nhớ có đủ file `KeoThaEbook-sach.py`. Các phần mới của v1.7 đã qua test tự động trên Windows, Linux và macOS với Kindle giả, chưa thử trên Kindle thật. Gặp lỗi thì báo giúp nhé, trong lúc chờ có thể dùng lại [v1.6](https://github.com/NguyenDucDuyAnh/KeoThaEbook/releases/tag/v1.6).

### 📋 Cần có
- [Calibre](https://calibre-ebook.com/download) (phần mềm chuyển sách miễn phí; trên Windows chưa có thì tool cài giúp)
- Kindle hiện thành ổ đĩa khi cắm cáp

⚠️ Tool **không gỡ DRM**. Chỉ dùng với sách bạn có quyền sử dụng.

💬 Góp ý và báo lỗi ở mục [Issues](https://github.com/NguyenDucDuyAnh/KeoThaEbook/issues/new/choose), nhớ kèm đời Kindle và file `KeoThaEbook.log`.

---

**English:** A free tool that converts ebooks (EPUB, Word, PDF, comics and 30+ formats) to AZW3 with Calibre and copies them to a Kindle over USB. New in v1.7: PDF text is rebuilt so far fewer sentences are cut at page breaks, whole mixed folders can be dropped, and books are split between the Kindle reader and KOReader when it is installed. The new v1.7 features have been tested automatically with a simulated Kindle only, not yet on a physical one. Download the zip for your system from Assets. Guide: [README.en.md](https://github.com/NguyenDucDuyAnh/KeoThaEbook/blob/main/README.en.md).
