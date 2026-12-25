# Kéo Thả Ebook v1.7

🇻🇳 Tiếng Việt · 🇬🇧 [English](README.en.md)

Chuyển sách sang **AZW3** bằng Calibre rồi chép thẳng vào máy đọc sách Kindle qua cáp USB. Không cần email, không cần cài thêm app nào khác. Miễn phí.

Lý do cần tool này: chép file EPUB, Word... vào Kindle qua cáp thì Kindle không mở được. Kindle chỉ đọc được AZW3, MOBI, PDF và TXT.

> 🐧 🍎 Dùng **Linux hoặc macOS**? Xem [hướng dẫn riêng](README-Linux-macOS.md). Phần dưới đây dành cho Windows.

[![Video giới thiệu Kéo Thả Ebook v1.7](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/anh-bia.jpg)](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/KeoThaEbook-v1.7-16x9.mp4)

▶️ Video giới thiệu 38 giây, bấm để tải về xem (7 MB): [bản ngang](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/KeoThaEbook-v1.7-16x9.mp4) · [bản dọc](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/KeoThaEbook-v1.7-9x16.mp4)

## 📥 Tải về

Vào mục **[Releases](../../releases/latest)**, tải file `KeoThaEbook-v….zip` ở phần **Assets** (bản Linux/macOS có chữ `Linux-macOS` trong tên), rồi giải nén ra một thư mục.

> Đừng bấm nút xanh **Code → Download ZIP**. Nút đó tải mã nguồn dành cho người muốn sửa code, không phải bản dành cho người dùng.

## Cần có

- Windows 10/11
- [Calibre](https://calibre-ebook.com/download). Tool tự tìm Calibre, kể cả khi cài ở ổ khác hoặc dùng bản portable. Nếu không tìm thấy, tool sẽ hỏi ngay trong cửa sổ: kéo thả file `ebook-convert.exe` (hoặc thư mục Calibre) vào, chọn bằng hộp thoại, hoặc để tool tự cài Calibre.
- Microsoft Word, **chỉ cần nếu có file `.doc`** (Word đời cũ). File `.docx` thì không cần Word.

## Cách dùng nhanh

0. **Giải nén** file zip ra một thư mục (đừng chạy trực tiếp trong file zip).
1. Cắm Kindle vào máy và mở khoá màn hình Kindle.
2. **Bấm đúp** `KeoThaEbook.bat`. Tool sẽ chuyển những file có sẵn trên Kindle mà Kindle không đọc được (EPUB, DOCX...).
3. Khi cửa sổ hiện dòng **"KÉO THẢ file hoặc thư mục vào cửa sổ này"**, kéo sách từ máy tính vào cửa sổ đó rồi bấm **Enter**. Có thể kéo nhiều file, cả thư mục, và kéo nhiều lượt.
   Thấy dòng **`===> XONG: đã chép X/Y cuốn vào Kindle`** là đã chép xong.
4. Bấm **Enter** (không kéo gì) để thoát. Sau đó bấm **Eject** Kindle rồi rút cáp. Đợi vài phút, sách sẽ hiện trong thư viện.

**Đang chuyển thì xem ở đâu?** Dưới tên sách có đồng hồ và phần trăm, ví dụ `Đang chuyển... 02:35 | 34%`. Phần trăm lấy từ Calibre nên hay nhảy cóc hoặc đứng yên khá lâu. PDF nặng có thể mất vài phút.

**Kéo cả thư mục lẫn lộn?** Được luôn. Tool xem từng cuốn, hiện danh sách cuốn nào sẽ đi đâu, bạn bấm **Enter** thì mới chép (gõ `K` để thôi). Văn bản ngắn dưới khoảng 8.000 chữ và PDF có chữ dưới 16 trang được coi là giấy tờ nên không chép; gõ `T` nếu muốn chép cả. File kéo lẻ từng cái thì luôn được chép.

**Muốn dừng giữa chừng?** Bấm **Q**, **Esc** hoặc **Ctrl+C**. Tool dừng ngay, sách đã chép vẫn còn trên Kindle, còn cuốn đang chuyển dở thì không bị chép vào. Lần sau kéo lại đúng các file đó, tool tự bỏ qua những cuốn đã có và chuyển tiếp phần còn lại. Lỡ bấm X tắt cửa sổ cũng không sao, Kindle không bị dính file hỏng.
Cách khác: kéo thả file hoặc thư mục **lên icon** `KeoThaEbook.bat`, hoặc lên shortcut **`Kéo thả sách vào đây`** (shortcut này được tạo sau lần chạy đầu tiên).
Nếu chạy lại, những sách đã có bản AZW3 sẽ được bỏ qua.

> 💡 Vẫn có thể kéo thả vào `KeoThaEbook.bat`, nhưng chỉ nên kéo vài file. Khi kéo nhiều file có đường dẫn dài, cmd của Windows sẽ báo lỗi "quá dài" và cửa sổ **tự tắt ngay**, không chép được gì. Kéo vào shortcut thì không bị lỗi này.
>
> Nếu chuyển thư mục cài tool sang chỗ khác, bấm đúp file .bat một lần để shortcut được tạo lại cho đúng đường dẫn.

## Sách được chép vào đâu?

Tool tự nhận, bạn không phải chọn gì:

| Loại sách | Kindle bình thường | Kindle có cài KOReader |
|---|---|---|
| Word, HTML, FB2, TXT, truyện tranh CBZ/CBR... | chuyển sang AZW3, vào `documents` | như bên trái |
| PDF có chữ | ghép lại câu văn, chuyển sang AZW3, vào `documents` | như bên trái |
| AZW3, MOBI, PRC, AZW | chép nguyên file vào `documents` | như bên trái |
| EPUB | chuyển sang AZW3, vào `documents` | chép nguyên file vào thư mục sách của KOReader |
| PDF scan, PDF khoá sao chép, PDF font cũ (VNI/TCVN3) | chép nguyên file vào `documents` | chép nguyên file vào thư mục sách của KOReader |

Có KOReader mà vẫn muốn dồn hết vào `documents` thì thêm `-NoSplit` khi chạy bằng PowerShell.

## Định dạng hỗ trợ

| Nhóm | Định dạng |
|---|---|
| Sách điện tử | epub, azw3, fb2, fbz, mobi, azw, azw4, prc, pdb, lit, lrf, rb, snb, tcr, pml |
| Văn bản | docx, doc, odt, rtf, txt, txtz, md, html, htm, xhtml, htmlz, chm |
| Truyện tranh | cbz, cbr, cb7, cbc |
| Khác | pdf, djvu |

Nếu một cuốn có nhiều định dạng cùng tên, tool chỉ chuyển bản cho kết quả đẹp nhất theo thứ tự EPUB > DOCX > ... > PDF.

Khi bấm đúp (quét trên Kindle), tool bỏ qua PDF, TXT và MOBI vì Kindle đã đọc được sẵn. Nếu muốn chuyển cả những loại này, xem phần tuỳ chọn bên dưới.

**Lưu ý về PDF:** từ v1.7, PDF có chữ được ghép lại câu văn cho liền mạch: bỏ số trang, nối câu bị cắt khi sang trang, đọc đúng thứ tự sách hai cột, giữ bảng có kẻ khung, chú thích và ảnh. Vẫn có thể sai ở bảng không kẻ khung, công thức, hoặc trang trình bày cầu kỳ. PDF scan (ảnh chụp) không có chữ nên được chép nguyên file.

## Tuỳ chọn nâng cao (PowerShell)

```powershell
# Chuyển sách từ thư mục, bỏ qua file có tên chứa "GIOI THIEU"
.\KeoThaEbook.ps1 'D:\Sach' -Exclude '*GIOI THIEU*'

# Chuyển cả file PDF đang có trên Kindle
.\KeoThaEbook.ps1 -Formats pdf

# Chỉ chuyển EPUB và DOCX
.\KeoThaEbook.ps1 'D:\Sach' -Formats epub,docx

# Xoá file gốc trên Kindle đã có bản AZW3 (chạy với -WhatIf trước để xem sẽ xoá gì)
.\KeoThaEbook.ps1 -RemoveOriginal -WhatIf
.\KeoThaEbook.ps1 -RemoveOriginal

# Chuyển lại kể cả sách đã có AZW3, chọn profile theo đời máy
.\KeoThaEbook.ps1 'D:\Sach' -Force -OutputProfile kindle_oasis

# Chép cả tài liệu ngắn trong thư mục; dồn hết vào documents dù có KOReader
.\KeoThaEbook.ps1 'D:\Sach' -IncludeShort -NoSplit

# Chuyển PDF theo cách cũ (v1.6), không ghép lại câu văn
.\KeoThaEbook.ps1 'D:\Sach\a.pdf' -OldPdf

# Chỉ định ổ Kindle hoặc đường dẫn Calibre nếu tool không tự tìm được
.\KeoThaEbook.ps1 -KindleRoot F:\ -Calibre 'E:\Apps\Calibre\ebook-convert.exe'
```

Nếu PowerShell báo không được chạy script, dùng lệnh:
`powershell -ExecutionPolicy Bypass -File .\KeoThaEbook.ps1 ...`

> ⚠️ Kindle không có thùng rác. Các file bị xoá bằng `-RemoveOriginal` sẽ mất hẳn.

## 🔒 Tool làm gì trên máy bạn

Tool gồm hai file script đọc được bằng Notepad, không có gì bị giấu: `KeoThaEbook.ps1` (PowerShell) và `KeoThaEbook-sach.py` (xếp sách và ghép câu PDF, chạy bằng Python có sẵn trong Calibre). Nhớ để hai file cạnh nhau. Cụ thể:

- **Đọc:** file sách bạn kéo vào, thư mục `documents` trên Kindle, và nếu có KOReader thì cả thư mục sách cùng file cài đặt của nó (để biết sách để ở đâu).
- **Ghi:** sách vào `documents` hoặc thư mục sách của KOReader trên Kindle; thư mục tạm `%TEMP%\keothaebook-…` (tự xoá); cạnh tool có `KeoThaEbook.log` (nhật ký: tên sách, thời gian chuyển, lỗi), `calibre-path.txt` (nhớ chỗ cài Calibre) và shortcut `Kéo thả sách vào đây`.
- **Xoá:** chỉ xoá file gốc trên Kindle khi bạn chủ động dùng `-RemoveOriginal`.
- **Cài phần mềm:** chỉ khi không tìm thấy Calibre **và** bạn gõ `2`, tool mới gọi `winget` để cài Calibre từ kho phần mềm của Microsoft.
- **Mạng:** tool **không** gửi dữ liệu đi đâu, không có quảng cáo, không thu thập thông tin. Tool chỉ dùng mạng khi bạn gõ `2` (cài Calibre) hoặc `3` (mở trang tải Calibre).
- **Vì sao file .bat có `-ExecutionPolicy Bypass`:** Windows mặc định chặn chạy script PowerShell. Tham số này chỉ cho phép chạy **riêng lần đó, riêng file này**, không thay đổi cài đặt bảo mật của máy.

## Khi gặp lỗi

- **Không tìm thấy Calibre:** làm theo hướng dẫn hiện trong cửa sổ (kéo thả `ebook-convert.exe` vào, gõ `1` để chọn file, gõ `2` để tự cài). Chỉ copy riêng file `ebook-convert.exe` ra chỗ khác thì không chạy được, cần nguyên thư mục Calibre. Tool nhớ đường dẫn trong file `calibre-path.txt`; muốn chọn lại thì xoá file này.
- **Không tìm thấy Kindle:** mở khoá màn hình Kindle, cắm lại cáp, kiểm tra trong This PC có ổ Kindle không.
- **Sách có DRM:** sách mua từ cửa hàng thường có khoá bản quyền (DRM). Tool không gỡ DRM, gặp sách loại này sẽ báo và bỏ qua.
- **Chuyển lỗi một số file:** chi tiết lỗi được ghi vào `KeoThaEbook.log` nằm cạnh script. Khi góp ý, gửi kèm file này. Lỗi thường gặp nhất là file bị hỏng.
- **Sách không hiện trên Kindle:** nhớ Eject trước khi rút cáp, sau đó đợi vài phút. Nếu vẫn không thấy, khởi động lại Kindle.

## Lịch sử phiên bản

Xem đầy đủ trong [`CHANGELOG.md`](CHANGELOG.md).

- **v1.7**: PDF chuyển ra liền câu hơn, ít bị ngắt giữa chừng; nhận cả thư mục lẫn lộn và tự chia sách cho Kindle và KOReader; đọc được thư mục có đường dẫn rất dài.
- **v1.6**: có đồng hồ, phần trăm và tổng thời gian khi chuyển; báo trước khi gặp PDF nặng; có thêm bản Linux và macOS.
- **v1.5**: không tìm thấy Calibre thì không tắt ngay nữa: tool tự quét các ổ đĩa, sau đó cho kéo thả / chọn file `ebook-convert.exe` hoặc tự cài Calibre, và nhớ đường dẫn cho lần sau.

## Góp ý & báo lỗi

Báo lỗi hoặc góp ý ở mục **[Issues](../../issues/new/choose)** (cần tài khoản GitHub, miễn phí). Nhờ ae ghi kèm: đời máy Kindle, bản Windows, định dạng file bị lỗi, và nội dung file `KeoThaEbook.log` (nếu có).

Muốn sửa code giúp? Xem [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Ủng hộ tác giả ☕

Tool miễn phí và sẽ luôn có bản miễn phí. Nếu thấy hữu ích, bạn giới thiệu cho người đang cần nhé. Cảm ơn bạn rất nhiều!

## Điều khoản & bản quyền

- Miễn phí sử dụng và chia sẻ. **Được sửa code** để dùng riêng hoặc gửi góp ý; chia sẻ bản đã sửa thì phải miễn phí, giữ dòng bản quyền và ghi rõ là bản sửa đổi.
- **Không được bán lại** (kể cả bản đã sửa) khi chưa hỏi tác giả. Chi tiết trong [`LICENSE.txt`](LICENSE.txt).
- Tool **không gỡ DRM**. Chỉ dùng với sách bạn có quyền sử dụng.
- Calibre là phần mềm riêng (GPL v3), bạn tự cài; Calibre không nằm trong gói này.
- Kéo Thả Ebook là công cụ độc lập, không liên kết với Amazon. Kindle là nhãn hiệu của Amazon.com, Inc.