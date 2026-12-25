#!/usr/bin/env python3
"""Automated checks for KeoThaEbook.sh (Linux / macOS). Never touches a real Kindle.

    python3 tests/test_unix.py            # needs Calibre
    BASH_BIN=/bin/bash python3 tests/test_unix.py   # choose the bash to test with
"""
import os, pty, re, select, shutil, subprocess, sys, tempfile, time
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
for n in ("KeoThaEbook.sh", "KeoThaEbook.command"):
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
check("cần chuyển 1." in out and "Trùng tên" in out, "Same title in two formats converted once", out)
check("Tổng thời gian:" in out, "Prints total time")
check(f"XONG | {vi}.md |" in (tool / "KeoThaEbook.log").read_text("utf-8"), "Log records finished book")
code, out = run("--kindle", kindle, books)
check("cần chuyển 0." in out, "Second run skips finished books", out)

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

print("4. Interactive window (real terminal)")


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
