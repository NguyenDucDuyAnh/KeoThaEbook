#!/usr/bin/env python3
"""Automated checks for KeoThaEbook.sh (Linux / macOS). Never touches a real Kindle.

    python3 tests/test_unix.py            # needs Calibre
    BASH_BIN=/bin/bash python3 tests/test_unix.py   # choose the bash to test with
"""
import html, os, pty, re, select, shutil, subprocess, sys, tempfile, time, zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
BASH = os.environ.get("BASH_BIN", "/bin/bash")
failures = 0


def check(ok, msg, detail=""):
    global failures
    print(f"  [{'PASS' if ok else 'FAIL'}] {msg}", flush=True)
    if not ok:
        failures += 1
        if os.environ.get("CI"):   # show the reason on the GitHub results page
            print("::error::" + (msg + "\n" + detail[-1500:]).replace("%", "%25").replace("\r", "").replace("\n", "%0A"))
        if detail:
            print(detail)


def crash(kind, err, tb):
    sys.__excepthook__(kind, err, tb)
    if os.environ.get("CI"):
        print(f"::error::test_unix.py line {tb.tb_lineno}: {kind.__name__}: {err}")


sys.excepthook = crash
print("1. Files and version")
src = (REPO / "KeoThaEbook.sh").read_bytes()
check(b"\r" not in src, "KeoThaEbook.sh uses LF line endings")
check(b"\r" not in (REPO / "KeoThaEbook.command").read_bytes(), "KeoThaEbook.command uses LF line endings")
for n in ("KeoThaEbook.sh", "KeoThaEbook.command"):
    check(os.access(REPO / n, os.X_OK), f"{n} is executable")
ver = re.search(rb"^VERSION='([\d.]+)'", src, re.M).group(1).decode()
win = re.search(r"\$Version = '([\d.]+)'", (REPO / "KeoThaEbook.ps1").read_text("utf-8-sig")).group(1)
check(ver == win, f"Same version as the Windows script ({ver} / {win})")
check(f"v{ver}" in (REPO / "README-Linux-macOS.md").read_text("utf-8").splitlines()[0], "README-Linux-macOS.md title version")
print("  bash:", subprocess.run([BASH, "--version"], capture_output=True, text=True).stdout.splitlines()[0])

work = Path(tempfile.mkdtemp(prefix="ktetest-")).resolve()
tool, kindle, books = work / "tool", work / "kindle", work / "books"
docs = kindle / "documents"
for d in (tool, docs, kindle / "system", books):
    d.mkdir(parents=True)
for n in ("KeoThaEbook.sh", "KeoThaEbook.command", "KeoThaEbook-sach.py"):
    shutil.copy(REPO / n, tool)
script = tool / "KeoThaEbook.sh"

print("2. Dropped paths")


def split(line):
    r = subprocess.run([BASH, "-c", 'source "$1"; split_paths "$2"; for p in "${PATHS[@]}"; do printf "%s\\n" "$p"; done',
                        "_", str(script), line], capture_output=True, text=True)
    return r.stdout.splitlines()


check(split(r"/a/My\ Book\ \(1\).epub /b/x.pdf ") == ["/a/My Book (1).epub", "/b/x.pdf"], "macOS style: backslashes")
check(split(r"'/a/Bob'\''s book.epub' '/b/x y.pdf'") == ["/a/Bob's book.epub", "/b/x y.pdf"], "Linux style: single quotes")
check(split("file:///a/S%C3%A1ch%20hay.epub") == ["/a/Sách hay.epub"], "file:// URL")
marker = work / "pwned"
check(split(f"'/a/$(touch {marker})' /b/`id`") == [f"/a/$(touch {marker})", "/b/`id`"] and not marker.exists(), "Paths are never executed")

print("3. Conversion (fake Kindle)")


def run(*args):
    r = subprocess.run([BASH, str(script), *map(str, args)], capture_output=True, text=True, stdin=subprocess.DEVNULL)
    return r.returncode, r.stdout + r.stderr


text = "\n\n".join(f"# Chapter {c}\n\n" + "\n\n".join(" ".join(f"sach{(c * 7919 + p * 104729 + w * 1299709) % 99991}" for w in range(40)) for p in range(25)) for c in range(12))
vi = "Sách mẫu tiếng Việt [1] 'hay'"
(books / f"{vi}.md").write_text(text, "utf-8")
(books / f"{vi}.txt").write_text(text, "utf-8")
(books / "._rac.epub").write_text("junk")
(docs / "Tren Kindle.html").write_text("<h1>Hi</h1><p>" + text + "</p>", "utf-8")
(docs / "Giu nguyen.pdf").write_text("native format, must be left alone")
(docs / "do dang.azw3.stktmp").write_text("leftover")

code, out = run("--kindle", kindle)
check(code == 0 and (docs / "Tren Kindle.azw3").exists(), "Scan mode converts what the Kindle can't read", out)
check(not (docs / "Giu nguyen.azw3").exists(), "Scan mode leaves PDF alone")
check(not list(docs.glob("*.stktmp")), "Leftover .stktmp removed")

code, out = run("--kindle", kindle, "--dry-run", books)
check(code == 0 and not (docs / f"{vi}.azw3").exists(), "--dry-run converts nothing", out)
code, out = run("--kindle", kindle, books)
check(code == 0 and (docs / f"{vi}.azw3").exists(), "Folder mode, Vietnamese name with brackets and quotes", out)
check("cần chép 1." in out and "Trùng tên" in out, "Same title in two formats converted once", out)
check("Tổng thời gian:" in out, "Prints total time")
check(f"XONG | {vi}.md |" in (tool / "KeoThaEbook.log").read_text("utf-8"), "Log records finished book")
code, out = run("--kindle", kindle, books)
check("cần chép 0." in out, "Second run skips finished books", out)

bad = work / "hong.epub"
bad.write_text("not an epub")
code, out = run("--kindle", kindle, bad)
check(code == 1 and "LỖI sau" in out and not (docs / "hong.azw3").exists(), "Broken book is reported, exit code 1", out)
check("exit 1" in (tool / "KeoThaEbook.log").read_text("utf-8"), "Calibre error is in the log")

run("--kindle", kindle, "--remove-original", "--dry-run")
check((docs / "Tren Kindle.html").exists(), "--remove-original --dry-run deletes nothing")
run("--kindle", kindle, "--remove-original")
check(not (docs / "Tren Kindle.html").exists() and (docs / "Tren Kindle.azw3").exists(), "--remove-original deletes the original")
check((docs / "Giu nguyen.pdf").exists(), "--remove-original keeps other files")
code, out = run("--kindle", work / "khong-co")
check(code == 1 and "LỖI" in out, "Missing Kindle: clear error")

print("4. Sorting books and rebuilding PDFs (fake KOReader)")
exe = (tool / "calibre-path.txt").read_text("utf-8").strip()
kindle2, mixed = work / "kindle2", work / "lẫn lộn"
docs2, ko = kindle2 / "documents", kindle2 / "koreader" / "Sách"
for d in (docs2, kindle2 / "system", kindle2 / "koreader", mixed / "con"):
    d.mkdir(parents=True)
(kindle2 / "koreader" / "settings.reader.lua").write_text('return {\n    ["home_dir"] = "/mnt/us/koreader/Sách",\n}\n', "utf-8")


def convert(src, dst, *args):
    r = subprocess.run([exe, str(src), str(dst), *args], capture_output=True, text=True)
    if r.returncode:
        check(False, f"Prepared {dst.name}", r.stdout + r.stderr)


def blank_pdf(path, pages=20):
    """A PDF without any text, like a scan."""
    objs = ["<</Type/Catalog/Pages 2 0 R>>",
            f"<</Type/Pages/Count {pages}/Kids[{' '.join(f'{i + 3} 0 R' for i in range(pages))}]>>"]
    objs += ["<</Type/Page/Parent 2 0 R/MediaBox[0 0 420 595]>>"] * pages
    out, pos = b"%PDF-1.4\n", []
    for i, o in enumerate(objs):
        pos.append(len(out))
        out += f"{i + 1} 0 obj{o}endobj\n".encode()
    x = len(out)
    out += f"xref\n0 {len(objs) + 1}\n0000000000 65535 f \n".encode() + b"".join(b"%010d 00000 n \n" % p for p in pos)
    path.write_bytes(out + f"trailer<</Size {len(objs) + 1}/Root 1 0 R>>\nstartxref\n{x}\n%%EOF".encode())


VI = "người ngồi ghế trước xe con thắt dây an toàn khi tai nạn khả năng giảm hơn bốn phần mười trong số chuyến đi xa".split()
paras = [" ".join(VI[(i * 7 + j * (i % 5 + 3)) % len(VI)] for j in range(30 + i * 13 % 60)).capitalize() + f" đoạn số {i}." for i in range(150)]
cells = [["Mã", "Tên hàng", "Ghi chú"], ["A1", "Bút chì gỗ", "Còn hàng"], ["B2", "Vở kẻ ngang", "Hết hàng"], ["C3", "Thước nhựa", "Đang đặt"]]
table = "<table>" + "".join("<tr>" + "".join(f"<td>{c}</td>" for c in r) + "</tr>" for r in cells) + "</table>"
page = work / "nguon.html"
page.write_text("<html><head><meta charset='utf-8'><title>Mau</title><style>p{text-align:justify;margin:0 0 .8em}"
                "td{border:1px solid black;padding:4pt}table{border-collapse:collapse;width:100%}</style></head><body><h1>Chương mở đầu</h1>"
                + "".join(f"<p>{p}</p>" for p in paras[:75]) + table + "".join(f"<p>{p}</p>" for p in paras[75:]) + "</body></html>", "utf-8")
convert(page, mixed / "Sách chữ.pdf", "--paper-size", "a5", "--pdf-page-numbers")
convert(page, mixed / "con" / "Truyện 'hay' [1].epub")
blank_pdf(mixed / "Bản scan.pdf")
(mixed / "mật khẩu.txt").write_text("ngắn thôi", "utf-8")
with zipfile.ZipFile(mixed / "con" / "Truyện 'hay' [1].epub") as a, zipfile.ZipFile(mixed / "Có khoá.epub", "w") as b:
    for i in a.namelist():
        b.writestr(i, a.read(i))
    b.writestr("META-INF/encryption.xml", '<EncryptionMethod Algorithm="http://www.w3.org/2001/04/xmlenc#aes128-cbc"/>')

code, out = run("--kindle", kindle2, "--dry-run", mixed)
check(code == 0 and not ko.exists() and not list(docs2.iterdir()), "--dry-run copies nothing", out)
code, out = run("--kindle", kindle2, mixed)
same = lambda a, b: a.exists() and b.exists() and a.read_bytes() == b.read_bytes()
check(code == 0, "Mixed folder exits 0", out)
check(same(ko / "Truyện 'hay' [1].epub", mixed / "con" / "Truyện 'hay' [1].epub"), "EPUB copied unchanged to the KOReader folder", out)
check(same(ko / "Bản scan.pdf", mixed / "Bản scan.pdf"), "Scanned PDF copied unchanged to the KOReader folder", out)
check((docs2 / "Sách chữ.azw3").exists() and not (ko / "Sách chữ.pdf").exists(), "Text PDF converted for the Kindle", out)
check("Không chép vì ngắn" in out and not list(kindle2.rglob("mật khẩu*")), "Short private note is left out", out)
check("có DRM" in out and not list(kindle2.rglob("Có khoá*")), "DRM book is skipped", out)
check(not list(kindle2.rglob("*.stktmp")), "No half-copied files")
code, out = run("--kindle", kindle2, mixed)
check("cần chép 2." in out, "Second run skips books in both places", out)   # còn lại: ghi chú ngắn và sách có DRM

shutil.copy(mixed / "con" / "Truyện 'hay' [1].epub", docs2 / "Có sẵn.epub")
code, out = run("--kindle", kindle2)
check((docs2 / "Có sẵn.azw3").exists() and not (ko / "Có sẵn.epub").exists(), "Scan mode converts in place, never moves books to KOReader", out)

z = work / "xem.htmlz"
convert(docs2 / "Sách chữ.azw3", z)
body = zipfile.ZipFile(z).read("index.html").decode("utf-8")
blocks = [" ".join(html.unescape(re.sub(r"<[^>]+>", "", x)).split()) for x in re.split(r"</(?:p|h\d|td|div)>", body[body.find("<body"):])]
good = sum(p in blocks for p in paras)
check(good >= 143, f"PDF paragraphs survive page breaks ({good}/150)", "\n".join(p for p in blocks if p not in paras)[:1400])
check(not any(re.fullmatch(r"\d+", b) for b in blocks), "PDF page numbers removed")
check(all(c in blocks for r in cells for c in r), "PDF table keeps its cells", "\n".join(b for b in blocks if len(b) < 40)[:900])

code, out = run("--kindle", kindle2, "--no-split", "--force", "--include-short", mixed)
check(code == 0 and (docs2 / "Truyện 'hay' [1].azw3").exists() and same(docs2 / "Bản scan.pdf", mixed / "Bản scan.pdf"), "--no-split puts everything in documents", out)
check((docs2 / "mật khẩu.azw3").exists(), "--include-short converts short files", out)
code, out = run("--kindle", kindle2, "--no-split", "--remove-original", mixed)
check(len(list(docs2.glob("*.azw3"))) >= 3, "--remove-original never deletes AZW3 files", out)
(tool / "KeoThaEbook-sach.py").rename(work / "cat.py")
code, out = run("--kindle", kindle, "--force", mixed / "Sách chữ.pdf")
check(code == 0 and "Thiếu file KeoThaEbook-sach.py" in out and (docs / "Sách chữ.azw3").exists(), "Still converts when the helper file is missing", out)
(work / "cat.py").rename(tool / "KeoThaEbook-sach.py")

print("5. Interactive window (real terminal)")


# Wait for the input prompt itself, as a person would. Anything sent before readline
# has taken over the terminal is cut at 1024 bytes by macOS.
PROMPT = "để thoát: "


class Term:
    def __init__(self, *args):
        self.buf = ""
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.environ["TERM"] = "xterm"
            os.execv(BASH, [BASH, *map(str, args)])

    def expect(self, pattern, timeout=90):
        end = time.time() + timeout
        while time.time() < end:
            m = re.search(pattern, self.buf)
            if m:
                self.buf = self.buf[m.end():]
                return m
            if select.select([self.fd], [], [], 0.5)[0]:
                try:
                    self.buf += os.read(self.fd, 65536).decode("utf-8", "replace")
                except OSError:
                    break
        m = re.search(pattern, self.buf)
        if not m:
            print("  --- terminal ---\n" + self.buf[-2000:])
            if os.environ.get("CI"):
                print("::error::terminal: " + repr(self.buf[-1200:]).replace("%", "%25"))
        return m

    def send(self, s):
        os.write(self.fd, s.encode())

    def close(self):
        end = time.time() + 15
        while time.time() < end:
            pid, st = os.waitpid(self.pid, os.WNOHANG)
            if pid:
                return os.waitstatus_to_exitcode(st)
            if select.select([self.fd], [], [], 0.2)[0]:
                try:
                    os.read(self.fd, 65536)
                except OSError:
                    pass
        os.kill(self.pid, 9)
        return None


big = work / "Sách dài.md"
big.write_text("\n\n".join(text.replace("Chapter", f"Part {n} chapter") for n in range(40)), "utf-8")
for key, label in (("q", "Q"), ("\x1b", "Esc"), ("\x03", "Ctrl+C")):
    t = Term(tool / "KeoThaEbook.command", "--kindle", kindle)
    check(t.expect(PROMPT), f"[{label}] Window asks for books")
    t.send("'" + str(big) + "'\r")
    check(t.expect(r"Đang chuyển\.\.\. \d\d:0[1-9] \| \d+%"), f"[{label}] Live clock and percent")
    t.send(key)
    check(t.expect("ĐÃ DỪNG"), f"[{label}] stops the conversion")
    check(not (docs / "Sách dài.azw3").exists() and not list(docs.glob("*.stktmp")), f"[{label}] nothing half-copied")
    check(t.expect(PROMPT), f"[{label}] Window stays open")
    t.send("\r")
    check(t.close() == 0, f"[{label}] Enter quits")

# Dropping a folder: shows the list first, K cancels
kindle3 = work / "kindle3"
(kindle3 / "documents").mkdir(parents=True)
(kindle3 / "system").mkdir()
t = Term(tool / "KeoThaEbook.command", "--kindle", kindle3)
t.expect(PROMPT)
t.send("'" + str(mixed) + "'\r")
check(t.expect("gõ K để thôi: "), "Folder: lists the books and asks before copying")
t.send("k\r")
t.expect(PROMPT)
check(not list((kindle3 / "documents").iterdir()), "Folder: K copies nothing")
t.send("\r")
check(t.close() == 0, "Folder: window closes normally")

# Many dropped files: longer than the 1024-character terminal line limit on macOS
many = []
for n in range(6):
    d = work / ("thư mục rất dài " * 8 + str(n))   # a name may be at most 255 bytes
    d.mkdir()
    p = d / f"Cuốn {n}.html"
    p.write_text(f"<h1>{n}</h1><p>Xin chào</p>", "utf-8")
    many.append(str(p).replace(" ", "\\ "))
line = " ".join(many) + " "
t = Term(tool / "KeoThaEbook.command", "--kindle", kindle)
t.expect(PROMPT)
t.send(line + "\r")
check(t.expect("đã chép 6/6"), f"Dropping several files at once ({len(line.encode())} bytes)")
t.expect(PROMPT)
t.send("\r")
t.close()

time.sleep(1)
left = subprocess.run(["pgrep", "-fl", str(work)], capture_output=True, text=True).stdout
check(not left.strip(), "No Calibre process left behind", left)
shutil.rmtree(work, ignore_errors=True)
print()
print(f"{failures} check(s) FAILED" if failures else "All checks passed")
sys.exit(1 if failures else 0)
