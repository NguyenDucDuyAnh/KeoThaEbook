# Kéo Thả Ebook v1.7 (Drag & Drop Ebook)

🇻🇳 [Tiếng Việt](README.md) · 🇬🇧 English

A free Windows tool that converts ebooks to **AZW3** with [Calibre](https://calibre-ebook.com) and copies them straight to a Kindle over USB. Drag your books onto the window, press Enter, done. No email, no cloud.

Why: if you copy an EPUB or Word file to a Kindle over USB, the Kindle can't open it. Kindles read AZW3, MOBI, PDF and TXT only.

> The tool's on-screen messages are in Vietnamese. The steps below tell you what each one means.

> 🐧 🍎 On **Linux or macOS**? See the [separate guide](README-Linux-macOS.md#english). The rest of this page is for Windows.

[![Kéo Thả Ebook v1.7 intro video](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/anh-bia.jpg)](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/KeoThaEbook-v1.7-16x9.mp4)

▶️ 38-second intro video in Vietnamese, click to download (7 MB): [landscape](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/KeoThaEbook-v1.7-16x9.mp4) · [portrait](https://raw.githubusercontent.com/NguyenDucDuyAnh/KeoThaEbook/refs/heads/video/v1.7/KeoThaEbook-v1.7-9x16.mp4)

## 📥 Download

Go to **[Releases](../../releases/latest)**, download `KeoThaEbook-v….zip` under **Assets**, and extract it to a folder.

> Don't use the green **Code → Download ZIP** button. That gives you the source code, not the packaged release.

## Requirements

- Windows 10/11 (Windows PowerShell 5.1, built in)
- [Calibre](https://calibre-ebook.com/download). The tool finds it automatically, including portable installs on other drives. If it can't, it asks in the window: drag `ebook-convert.exe` (or the Calibre folder) in, type `1` to pick the file in a dialog, or `2` to install Calibre with winget.
- Microsoft Word, **only for old `.doc` files**. `.docx` doesn't need Word.

## Quick start

1. Plug in your Kindle and unlock its screen.
2. **Double-click** `KeoThaEbook.bat`. It first converts files already on the Kindle that the Kindle can't read (EPUB, DOCX…).
3. When you see **"KÉO THẢ file hoặc thư mục vào cửa sổ này"** ("drag files or folders into this window"), drag books from your PC into the window and press **Enter**. Multiple files, folders and repeated rounds all work.
   **`===> XONG: đã chép X/Y cuốn vào Kindle`** means "DONE: copied X/Y books to the Kindle".
4. Press **Enter** on an empty line to quit, **eject** the Kindle, then unplug. Books show up in the library after a few minutes.

While converting, the window shows a timer and Calibre's percentage (`Đang chuyển... 02:35 | 34%`). The percentage can sit still for a while, and large PDFs can take several minutes.

**Dropping a whole messy folder** is fine: the tool lists where each book will go and waits for **Enter** (`K` cancels). Text files under about 8,000 words and text PDFs under 16 pages are treated as paperwork and left out; type `T` to include them. Files you drop one by one are always copied.

**Stop midway:** press **Q**, **Esc** or **Ctrl+C**. Books already copied stay; the one in progress is not copied. Run again with the same files and finished books are skipped. Copies go through a temp file, so closing the window never leaves a broken file on the Kindle.

You can also drop files onto the `Kéo thả sách vào đây` ("drop books here") shortcut, created on first run. Prefer it over dropping many files onto the `.bat`, because cmd.exe has an ~8000-character limit and closes silently when it's exceeded.

## Where books go

Detected automatically. Without KOReader everything goes to `documents`. If the Kindle has KOReader installed, EPUBs and PDFs that can't be converted well (scans, copy-protected, legacy Vietnamese fonts) are copied unchanged into KOReader's book folder; everything else goes to `documents`. AZW3/MOBI files are copied as they are. Use `-NoSplit` to always use `documents`.

PDFs with real text are rebuilt before conversion: page numbers are dropped, sentences split by page breaks are joined, two-column pages are read in order, and ruled tables, footnotes and pictures are kept. Use `-OldPdf` for the previous behaviour.

## Supported formats

| Group | Formats |
|---|---|
| Ebooks | epub, azw3, fb2, fbz, mobi, azw, azw4, prc, pdb, lit, lrf, rb, snb, tcr, pml |
| Documents | docx, doc, odt, rtf, txt, txtz, md, html, htm, xhtml, htmlz, chm |
| Comics | cbz, cbr, cb7, cbc |
| Other | pdf, djvu |

If one title exists in several formats, only the best source is converted (EPUB > DOCX > … > PDF). When scanning the Kindle, formats it already reads (PDF, TXT, MOBI…) are skipped unless you pass `-Formats`.

## Command-line options (PowerShell)

```powershell
.\KeoThaEbook.ps1 'D:\Books' -Exclude '*SAMPLE*'      # convert a folder, skip matching names
.\KeoThaEbook.ps1 -Formats pdf                        # also convert PDFs already on the Kindle
.\KeoThaEbook.ps1 'D:\Books' -Formats epub,docx       # only these formats
.\KeoThaEbook.ps1 -RemoveOriginal -WhatIf             # preview deleting originals that now have an AZW3
.\KeoThaEbook.ps1 'D:\Books' -Force -OutputProfile kindle_oasis
.\KeoThaEbook.ps1 'D:\Books' -IncludeShort -NoSplit    # include short files, ignore KOReader
.\KeoThaEbook.ps1 -KindleRoot F:\ -Calibre 'E:\Apps\Calibre'
```

> ⚠️ Kindles have no recycle bin. Files removed with `-RemoveOriginal` are gone.

## 🔒 What the tool does on your PC

It is two readable scripts that must stay side by side: `KeoThaEbook.ps1` (PowerShell) and `KeoThaEbook-sach.py` (sorts books and rebuilds PDF text, run by Calibre's own Python).

- **Reads** the books you drop and the Kindle's `documents` folder, plus KOReader's settings and book folder if present.
- **Writes** books to the Kindle's `documents` or KOReader's book folder; a temp folder `%TEMP%\keothaebook-…` (cleaned up); next to the script: `KeoThaEbook.log` (book names, conversion times, errors), `calibre-path.txt` (remembered Calibre location) and the drop shortcut.
- **Deletes** originals on the Kindle only when you pass `-RemoveOriginal`.
- **Installs** software only if Calibre is missing **and** you type `2` (runs `winget install calibre.calibre`).
- **Network:** sends no data anywhere, no telemetry, no ads. It only goes online when you choose `2` or `3`.
- **`-ExecutionPolicy Bypass` in the .bat:** Windows blocks PowerShell scripts by default. This allows this one script for this one run; it does not change your system's policy.

## Troubleshooting

- **Calibre not found:** follow the prompt in the window. Copying `ebook-convert.exe` alone elsewhere won't work; it needs the whole Calibre folder. Delete `calibre-path.txt` to choose again.
- **Kindle not found:** unlock the Kindle, replug the cable, check it appears in This PC.
- **DRM-protected books** are reported and skipped. This tool does **not** remove DRM.
- **Conversion errors** are logged to `KeoThaEbook.log` next to the script. Please attach it when reporting.

## Feedback

Open an issue in **[Issues](../../issues/new/choose)**. Please include your Kindle model, Windows version, the file format, and `KeoThaEbook.log`. See [`CONTRIBUTING.md`](CONTRIBUTING.md) to help with code. Version history: [`CHANGELOG.md`](CHANGELOG.md).

## License & legal

- Free to use and share. **You may modify the code** for your own use or to contribute back. Modified copies may be shared only for free, keeping the copyright line and clearly marked as modified, with a link to the original.
- **No selling** (including modified versions) without the author's permission.
- The binding terms are in [`LICENSE.txt`](LICENSE.txt) (Vietnamese); these lines are only a summary.
- Use it only with books you have the right to use. It does not remove DRM.
- Calibre is separate software (GPL v3) that you install yourself; it is not bundled.
- Not affiliated with Amazon. Kindle is a trademark of Amazon.com, Inc. or its affiliates.
