<#
.SYNOPSIS
  Kéo Thả Ebook v1.7: chuyển sách (EPUB, Word, PDF, truyện tranh...) sang AZW3 bằng Calibre
  rồi chép vào Kindle qua cáp USB.

.DESCRIPTION
  Công cụ độc lập, miễn phí. Không liên kết với Amazon; Kindle là nhãn hiệu của Amazon.com, Inc.
  Calibre là phần mềm riêng (GPL v3) do người dùng tự cài. Tool KHÔNG gỡ DRM:
  chỉ dùng với sách bạn có quyền sử dụng.

  Quy trình:
    1. Tự tìm ổ Kindle (ổ có thư mục documents và system) và tự tìm Calibre.
    2. Gom file: từ các thư mục/file truyền vào, hoặc nếu không truyền gì
       thì quét thư mục documents trên Kindle.
    3. Bỏ qua file khớp -Exclude và file đã có bản AZW3 trên Kindle.
       Nếu cùng một tên sách có nhiều định dạng, chỉ chuyển bản tốt nhất
       (EPUB > DOCX > ... > PDF).
    4. Xem từng cuốn nên chép thẳng hay chuyển sang AZW3 (KeoThaEbook-sach.py, chạy bằng Calibre):
       AZW3/MOBI và PDF scan chép nguyên file; PDF có chữ được ghép lại câu văn rồi mới chuyển.
       Kindle có cài KOReader thì EPUB, PDF scan... được chép vào thư mục sách của KOReader;
       máy không có KOReader thì mọi thứ vào documents như thường. Tool tự nhận, không phải chọn.
       Còn lại chuyển bằng ebook-convert. File .doc (Word cũ) được chuyển sang .docx bằng Microsoft Word trước (nếu máy có Word).
    5. Chép vào Kindle.
    6. (Tuỳ chọn -RemoveOriginal) Xoá file gốc trên Kindle nếu đã có bản AZW3 hợp lệ (> 10 KB).
       Kindle không có thùng rác: xoá là mất hẳn. Nên chạy thử với -WhatIf trước.

  Định dạng hỗ trợ (mọi thứ Calibre đọc được):
    azw3, epub, docx, doc, odt, rtf, fb2, fbz, html, htm, xhtml, htmlz, txt, txtz, md, markdown,
    pdf, mobi, prc, azw, azw4, pdb, pml, rb, lit, lrf, chm, snb, tcr, djvu,
    cbz, cbr, cb7, cbc

  Khi quét trên Kindle (không truyền nguồn), mặc định bỏ qua những định dạng Kindle
  đã tự đọc được (azw3, pdf, txt, mobi, prc, azw, azw4) để không chuyển thừa.
  Muốn chuyển cả những loại đó thì dùng -Formats.

.EXAMPLE
  .\KeoThaEbook.ps1
  Chuyển mọi file trên Kindle mà Kindle không đọc được (EPUB, DOCX...) sang AZW3.

.EXAMPLE
  .\KeoThaEbook.ps1 'D:\Sach moi' 'D:\Tai lieu\bao cao.docx'
  Chuyển sách trong thư mục và file trên máy rồi chép sang Kindle.

.EXAMPLE
  .\KeoThaEbook.ps1 'D:\Sach moi' -Exclude '*GIOI THIEU*','*Phụ Lục*'
  Như trên nhưng bỏ qua file có tên khớp mẫu.

.EXAMPLE
  .\KeoThaEbook.ps1 -Formats pdf
  Chuyển cả các file PDF đang có trên Kindle sang AZW3.

.EXAMPLE
  .\KeoThaEbook.ps1 -RemoveOriginal -WhatIf
  Xem trước những file gốc trên Kindle sẽ bị xoá (không xoá thật).
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    # Thư mục hoặc file nguồn (nhiều cái cũng được). Bỏ trống = quét Kindle.
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]]$Source,

    # Mẫu tên file cần bỏ qua (wildcard), ví dụ '*GIOI THIEU*'.
    [string[]]$Exclude = @(),

    # Chỉ chuyển các định dạng này, ví dụ -Formats epub,docx. Bỏ trống = tất cả.
    [string[]]$Formats,

    # Gốc ổ Kindle, ví dụ 'F:\'. Bỏ trống = tự tìm.
    [string]$KindleRoot,

    # Đường dẫn ebook-convert.exe của Calibre. Bỏ trống = tự tìm.
    [string]$Calibre,

    # Profile đầu ra của Calibre: kindle_pw3 (Paperwhite 3 trở lên), kindle_oasis,
    # kindle_voyage, kindle_pw, kindle, kindle_scribe, kindle_fire...
    [string]$OutputProfile = 'kindle_pw3',

    # Chuyển lại kể cả khi Kindle đã có bản AZW3.
    [switch]$Force,

    # Sau khi chép xong, xoá file gốc trên Kindle đã có bản AZW3.
    [Alias('RemoveEpub')]
    [switch]$RemoveOriginal,

    # Không chia sách: chép hết vào documents kể cả khi Kindle có KOReader.
    [switch]$NoSplit,

    # Thả thư mục: chép cả tài liệu ngắn (mặc định bỏ qua vì thường là giấy tờ, ghi chú).
    [switch]$IncludeShort,

    # Chuyển PDF theo cách của v1.6, không ghép lại câu văn.
    [switch]$OldPdf,

    # Dừng lại chờ Enter trước khi đóng cửa sổ (shortcut kéo thả dùng cái này).
    [switch]$Pause
)

$ErrorActionPreference = 'Stop'
$Version = '1.7'

function Exit-Tool([int]$code) {
    if ($Pause) { Write-Host ''; [void](Read-Host 'Nhấn Enter để đóng') }
    exit $code
}

# Lỗi nghiêm trọng (không thấy Kindle, Calibre...): báo rõ và không tự tắt cửa sổ.
trap {
    Write-Host ''
    Write-Host "LỖI: $($_.Exception.Message)" -ForegroundColor Red
    Exit-Tool 1
}

# Tạo shortcut "Kéo thả sách vào đây" cạnh script. Shortcut gọi thẳng PowerShell, không qua cmd,
# nên kéo được hàng trăm file một lúc (file .bat bị cmd giới hạn khoảng 8000 ký tự).
function Update-DropShortcut([string]$iconExe) {
    try {
        $ps1 = $PSCommandPath
        $lnkPath = Join-Path $PSScriptRoot 'Kéo thả sách vào đây.lnk'
        $wanted = "-NoProfile -ExecutionPolicy Bypass -File `"$ps1`" -Pause"
        # Shortcut đã đúng thì thôi (chuỗi trong file .lnk lưu dạng UTF-16).
        if (Test-Path -LiteralPath $lnkPath) {
            $bytes = [IO.File]::ReadAllBytes($lnkPath)
            foreach ($skip in 0, 1) {   # chuỗi có thể bắt đầu ở byte chẵn hoặc lẻ
                if ([Text.Encoding]::Unicode.GetString($bytes, $skip, $bytes.Length - $skip).Contains($wanted)) { return }
            }
        }
        # Dùng IShellLinkW (Unicode) vì WScript.Shell làm hỏng đường dẫn có dấu tiếng Việt.
        if (-not ('StkShellLink' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
[ComImport, Guid("00021401-0000-0000-C000-000000000046")] class CShellLink { }
[ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("000214F9-0000-0000-C000-000000000046")]
interface IShellLinkW {
    void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder f, int c, IntPtr fd, int fl);
    void GetIDList(out IntPtr p); void SetIDList(IntPtr p);
    void GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder s, int c);
    void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string s);
    void GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder s, int c);
    void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string s);
    void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder s, int c);
    void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string s);
    void GetHotkey(out short h); void SetHotkey(short h);
    void GetShowCmd(out int s); void SetShowCmd(int s);
    void GetIconLocation([Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder s, int c, out int i);
    void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string s, int i);
    void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string s, int r);
    void Resolve(IntPtr h, int f);
    void SetPath([MarshalAs(UnmanagedType.LPWStr)] string s);
}
public static class StkShellLink {
    public static void Save(string lnk, string target, string args, string workDir, string desc, string icon) {
        IShellLinkW l = (IShellLinkW)new CShellLink();
        l.SetPath(target); l.SetArguments(args); l.SetWorkingDirectory(workDir); l.SetDescription(desc);
        if (!string.IsNullOrEmpty(icon)) l.SetIconLocation(icon, 0);
        ((IPersistFile)l).Save(lnk, true);
    }
}
'@
        }
        $icon = if ($iconExe -and (Test-Path -LiteralPath $iconExe)) { $iconExe } else { '' }
        [StkShellLink]::Save($lnkPath,
            (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'),
            $wanted, $PSScriptRoot, 'Kéo thả file hoặc thư mục sách vào đây để chuyển sang Kindle', $icon)
        Write-Host "Đã tạo shortcut: $lnkPath" -ForegroundColor DarkGray
    } catch { Write-Host "(Không tạo được shortcut kéo thả: $($_.Exception.Message))" -ForegroundColor DarkGray }
}

# Thứ tự ưu tiên: định dạng đứng trước cho chất lượng AZW3 tốt hơn.
$AllFormats = @(
    'azw3', 'epub', 'docx', 'odt', 'doc', 'fb2', 'fbz', 'htmlz', 'html', 'htm', 'xhtml', 'rtf',
    'mobi', 'azw', 'prc', 'azw4', 'lit', 'lrf', 'pdb', 'pml', 'rb', 'snb', 'tcr', 'chm',
    'md', 'markdown', 'txtz', 'txt',
    'cbz', 'cbr', 'cb7', 'cbc',
    'djvu', 'pdf'
)
# Kindle đọc trực tiếp những loại này khi chép qua cáp.
$KindleNative = @('azw3', 'pdf', 'txt', 'mobi', 'prc', 'azw', 'azw4')

function Find-KindleRoot {
    foreach ($d in Get-PSDrive -PSProvider FileSystem) {
        $root = $d.Root
        if ((Test-Path -LiteralPath (Join-Path $root 'documents')) -and
            (Test-Path -LiteralPath (Join-Path $root 'system'))) {
            return $root
        }
    }
    return $null
}

# Thư mục sách của KOReader (theo cài đặt trên máy). Không có KOReader thì trả về $null.
function Find-KoreaderDir([string]$root) {
    $ko = Join-Path $root 'koreader'
    if (-not (Test-Path -LiteralPath $ko -PathType Container)) { return $null }
    try {
        $lua = [IO.File]::ReadAllText((Join-Path $ko 'settings.reader.lua'))
        if ($lua -match '(?m)^\s*\["home_dir"\]\s*=\s*"/mnt/us/([^"]+)"') {
            return Join-Path $root ($Matches[1].Trim('/') -replace '/', '\')
        }
    } catch { }
    return Join-Path $ko 'books'
}

# Đường dẫn Calibre tìm được sẽ lưu ở đây để lần sau khỏi tìm lại.
$CalibreSaved = Join-Path $PSScriptRoot 'calibre-path.txt'

# Chạy thử "ebook-convert --version". Loại được trường hợp chỉ copy lẻ file ebook-convert.exe
# ra chỗ khác (file đó không chạy được vì thiếu thư mục app đi kèm của Calibre).
function Test-CalibreExe([string]$exe) {
    try {
        if (-not $exe -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { return $false }
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exe
        $psi.Arguments = '--version'
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true
        $p = [System.Diagnostics.Process]::Start($psi)
        $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch { }; return $false }
        return ($p.ExitCode -eq 0 -and ($o.Result + $e.Result) -match 'calibre')
    } catch { return $false }
}

# Đổi thứ người dùng đưa vào (file, thư mục, shortcut, dòng chữ "-Calibre ..." có/không ngoặc kép)
# thành đường dẫn ebook-convert.exe. Không ra thì trả về $null.
function Resolve-CalibrePath([string]$p) {
    if (-not $p) { return $null }
    $p = $p.Trim()
    if ($p.StartsWith('& ')) { $p = $p.Substring(2).Trim() }
    $p = ($p -replace '^-Calibre\s+', '').Trim().Trim('"', "'").Trim()
    if (-not $p) { return $null }
    try {
        if ($p -like '*.lnk' -and (Test-Path -LiteralPath $p -PathType Leaf)) {
            # Kéo nhầm shortcut Calibre ngoài Desktop: lấy thư mục thật của nó
            $p = (New-Object -ComObject WScript.Shell).CreateShortcut($p).TargetPath
        }
        if (Test-Path -LiteralPath $p -PathType Container) {
            foreach ($sub in '', 'Calibre', 'Calibre2', 'Calibre Portable\Calibre') {
                $c = [IO.Path]::Combine($p, $sub, 'ebook-convert.exe')
                if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
            }
            $hit = Get-ChildItem -LiteralPath $p -Filter ebook-convert.exe -File -Recurse -Depth 3 -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($hit) { return $hit.FullName }
            return $null
        }
        if (Test-Path -LiteralPath $p -PathType Leaf) {
            if ((Split-Path $p -Leaf) -eq 'ebook-convert.exe') { return $p }
            # Kéo nhầm calibre.exe hay file khác trong thư mục Calibre
            $c = Join-Path (Split-Path $p) 'ebook-convert.exe'
            if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
        }
    } catch { }
    return $null
}

function Save-CalibrePath([string]$exe) {
    try {
        if ((Test-Path -LiteralPath $CalibreSaved) -and
            ((Get-Content -LiteralPath $CalibreSaved -Raw -Encoding UTF8).Trim() -eq $exe)) { return }
        Set-Content -LiteralPath $CalibreSaved -Value $exe -Encoding UTF8 -WhatIf:$false
    } catch { }   # thư mục tool không ghi được thì thôi, lần sau tìm lại
}

# Quét nông các ổ đĩa, bắt được Calibre nằm ở thư mục tên lạ (ví dụ D:\Phần mềm\Calibre Portable).
function Find-CalibreOnDrives {
    Write-Host 'Đang tìm Calibre trên các ổ đĩa, đợi chút...' -ForegroundColor DarkGray
    $skip = 'Windows', '$Recycle.Bin', 'System Volume Information', 'Recovery', 'PerfLogs',
            'ProgramData', '$WinREAgent', 'Config.Msi', 'documents', 'system'
    foreach ($d in Get-PSDrive -PSProvider FileSystem) {
        if ($d.DisplayRoot -like '\\*') { continue }   # bỏ ổ mạng (chậm)
        if (-not (Test-Path -LiteralPath $d.Root)) { continue }   # ổ CD trống, thẻ nhớ đã rút...
        $dirs = Get-ChildItem -LiteralPath $d.Root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $skip -notcontains $_.Name }
        foreach ($dir in $dirs) {
            $hits = Get-ChildItem -LiteralPath $dir.FullName -Filter ebook-convert.exe -File -Recurse -Depth 3 -ErrorAction SilentlyContinue
            foreach ($h in $hits) { if (Test-CalibreExe $h.FullName) { return $h.FullName } }
        }
    }
    return $null
}

function Select-CalibreFile {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $owner = New-Object System.Windows.Forms.Form
        $owner.TopMost = $true   # để hộp thoại không bị chìm sau cửa sổ đen
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = 'Chọn file ebook-convert.exe trong thư mục Calibre'
        $dlg.Filter = 'ebook-convert.exe|ebook-convert.exe|Tất cả file .exe|*.exe'
        try {
            if ($dlg.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) { return $dlg.FileName }
        } finally { $dlg.Dispose(); $owner.Dispose() }
    } catch { Write-Host "(Không mở được hộp thoại chọn file: $($_.Exception.Message))" -ForegroundColor DarkGray }
    return $null
}

function Install-CalibreWinget {
    Write-Host 'Đang tải và cài Calibre bằng winget (vài phút, đừng tắt cửa sổ)...' -ForegroundColor Yellow
    try { & winget.exe install -e --id calibre.calibre --accept-source-agreements --accept-package-agreements }
    catch { Write-Host "(winget lỗi: $($_.Exception.Message))" -ForegroundColor DarkGray }
    # Nạp lại PATH vừa được bộ cài cập nhật
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

# Không tự tìm được: hỏi người dùng ngay trong cửa sổ thay vì tắt luôn.
function Request-CalibrePath {
    try { if ([Console]::IsInputRedirected) { return $null } } catch { }
    $hasWinget = [bool](Get-Command winget.exe -ErrorAction SilentlyContinue)
    while ($true) {
        Write-Host ''
        Write-Host 'KHÔNG TÌM THẤY CALIBRE (phần mềm tool dùng để chuyển sách).' -ForegroundColor Yellow
        Write-Host '  * Máy ĐÃ CÓ Calibre: KÉO THẢ file ebook-convert.exe hoặc cả thư mục Calibre'
        Write-Host '    vào cửa sổ này rồi bấm Enter.'
        Write-Host '  * Gõ 1 rồi Enter: mở hộp thoại để chọn file ebook-convert.exe.'
        if ($hasWinget) { Write-Host '  * Gõ 2 rồi Enter: tự động tải và cài Calibre (cần mạng).' }
        Write-Host '  * Gõ 3 rồi Enter: mở trang tải Calibre. Cài xong quay lại đây gõ R rồi Enter để tìm lại.'
        $line = Read-Host 'Hoặc bấm Enter luôn để thoát'
        if (-not $line -or -not $line.Trim()) { return $null }
        $line = $line.Trim()

        $exe = $null
        if ($line -eq '1') {
            $exe = Resolve-CalibrePath (Select-CalibreFile)
            if (-not $exe) { continue }
        } elseif ($line -eq '2' -and $hasWinget) {
            Install-CalibreWinget
            $exe = Find-Calibre
        } elseif ($line -eq '3') {
            try { Start-Process 'https://calibre-ebook.com/download_windows' } catch { }
            continue
        } elseif ($line -eq 'r' -or $line -eq 'R') {
            $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
            $exe = Find-Calibre
            if (-not $exe) { $exe = Find-CalibreOnDrives }
        } else {
            $exe = Resolve-CalibrePath $line
        }

        if (-not $exe) {
            Write-Host 'Vẫn chưa tìm thấy ebook-convert.exe ở đó. Thử lại nhé.' -ForegroundColor Red
            continue
        }
        Write-Host "Đang kiểm tra $exe ..." -ForegroundColor DarkGray
        if (Test-CalibreExe $exe) { return $exe }
        Write-Host 'File này không chạy được. Thường là do chỉ copy riêng file ebook-convert.exe ra chỗ khác;' -ForegroundColor Red
        Write-Host 'cần nguyên thư mục Calibre (có thư mục "app" đi kèm). Cài lại Calibre (gõ 2 hoặc 3) cho chắc.' -ForegroundColor Red
    }
}

function Find-Calibre {
    # Đường dẫn đã lưu từ lần trước
    if (Test-Path -LiteralPath $CalibreSaved) {
        try {
            $saved = (Get-Content -LiteralPath $CalibreSaved -Raw -Encoding UTF8).Trim()
            if ($saved -and (Test-Path -LiteralPath $saved -PathType Leaf)) { return $saved }
        } catch { }
    }
    $cmd = Get-Command ebook-convert.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @()
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)) {
        if ($base) {
            $candidates += Join-Path $base 'Calibre2\ebook-convert.exe'
            $candidates += Join-Path $base 'Calibre\ebook-convert.exe'
        }
    }
    foreach ($d in Get-PSDrive -PSProvider FileSystem) {
        foreach ($sub in 'Calibre', 'Calibre2', 'Calibre Portable\Calibre', 'Program Files\Calibre2') {
            $candidates += Join-Path $d.Root "$sub\ebook-convert.exe"
        }
    }
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { return $c } }
    # Tra registry (bản cài đặt chuẩn)
    foreach ($key in 'HKLM:\SOFTWARE\calibre\Installer', 'HKLM:\SOFTWARE\WOW6432Node\calibre\Installer') {
        try {
            $dir = (Get-ItemProperty -Path $key -ErrorAction Stop).InstallPath
            if ($dir -and (Test-Path -LiteralPath (Join-Path $dir 'ebook-convert.exe'))) { return (Join-Path $dir 'ebook-convert.exe') }
        } catch { }
    }
    return $null
}

# Mọi file trong thư mục, kể cả đường dẫn dài hơn 260 ký tự (Windows cần tiền tố \\?\ mới đọc được).
# File nào đường dẫn ngắn thì trả về dạng bình thường.
function Get-FilesIn([string]$dir) {
    $full = (Get-Item -LiteralPath $dir).FullName
    $long = if ($full.StartsWith('\\')) { $full } else { '\\?\' + $full }
    try { $all = @(Get-ChildItem -LiteralPath $long -Recurse -File -ErrorAction SilentlyContinue) } catch { $all = @() }
    if (-not $all.Count) { $all = @(Get-ChildItem -LiteralPath $full -Recurse -File -ErrorAction SilentlyContinue) }
    foreach ($x in $all) {
        if ($x.FullName.StartsWith('\\?\') -and $x.FullName.Length -lt 250) { New-Object IO.FileInfo ($x.FullName.Substring(4)) } else { $x }
    }
}

function Test-Excluded([string]$name, [string[]]$patterns) {
    foreach ($p in $patterns) { if ($name -like $p) { return $true } }
    return $false
}

function Get-Ext([System.IO.FileInfo]$f) { $f.Extension.TrimStart('.').ToLowerInvariant() }

$script:Word = $null
function Convert-DocToDocx([string]$in, [string]$out) {
    if (-not $script:Word) {
        try { $script:Word = New-Object -ComObject Word.Application; $script:Word.Visible = $false; $script:Word.DisplayAlerts = 0 }
        catch { throw 'Cần Microsoft Word để đọc file .doc (hoặc tự lưu lại thành .docx).' }
    }
    $doc = $script:Word.Documents.Open($in, $false, $true)   # ConfirmConversions=false, ReadOnly=true
    try { $doc.SaveAs2($out, 16) } finally { $doc.Close($false) }   # 16 = wdFormatDocumentDefault (.docx)
}

Write-Host "Kéo Thả Ebook v$Version" -ForegroundColor Cyan
$logFile = Join-Path $PSScriptRoot 'KeoThaEbook.log'

# --- 1. Kiểm tra Calibre và Kindle ---
if ($Calibre) {
    # Chấp nhận cả thư mục Calibre, không bắt buộc trỏ đúng file .exe
    $given = Resolve-CalibrePath $Calibre
    if ($given) { $Calibre = $given }
    else { Write-Warning "Không thấy ebook-convert.exe tại '$Calibre', tool sẽ tự tìm."; $Calibre = $null }
}
if (-not $Calibre) { $Calibre = Find-Calibre }
if (-not $Calibre) { $Calibre = Find-CalibreOnDrives }
if (-not $Calibre) { $Calibre = Request-CalibrePath }
if (-not $Calibre) {
    throw 'Không tìm thấy Calibre. Cài Calibre (https://calibre-ebook.com/download) rồi chạy lại tool.'
}
Save-CalibrePath $Calibre
Write-Host "Calibre: $Calibre"
Update-DropShortcut (Join-Path (Split-Path $Calibre) 'calibre.exe')

if (-not $KindleRoot) { $KindleRoot = Find-KindleRoot }
if (-not $KindleRoot) { throw 'Không tìm thấy Kindle. Cắm cáp, mở khoá màn hình Kindle rồi chạy lại (hoặc truyền -KindleRoot F:\).' }
$docs = Join-Path $KindleRoot 'documents'
if (-not (Test-Path -LiteralPath $docs)) { throw "Không có thư mục '$docs'." }
Write-Host "Kindle:  $KindleRoot"
$koDir = if ($NoSplit) { $null } else { Find-KoreaderDir $KindleRoot }
if ($koDir) { Write-Host "KOReader: $koDir" }
$helper = Join-Path $PSScriptRoot 'KeoThaEbook-sach.py'
$calibreDebug = Join-Path (Split-Path $Calibre) 'calibre-debug.exe'
$hasHelper = (Test-Path -LiteralPath $helper) -and (Test-Path -LiteralPath $calibreDebug)
if (-not $hasHelper) {
    Write-Warning 'Thiếu file KeoThaEbook-sach.py cạnh tool (hoặc calibre-debug.exe): vẫn chuyển được, nhưng PDF dàn trang kém hơn và không tự chia sách.'
    $koDir = $null
}
@($docs, $koDir) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } |
    ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -File -Filter *.stktmp -ErrorAction SilentlyContinue } |
    Remove-Item -Force -ErrorAction SilentlyContinue -WhatIf:$false
Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter 'keothaebook-*' -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddHours(-3) } |
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue -WhatIf:$false

# Người dùng muốn dừng? (Q, Esc hoặc Ctrl+C; STK_STOP_FILE chỉ dùng khi test)
function Test-StopKey {
    if ($env:STK_STOP_FILE -and (Test-Path -LiteralPath $env:STK_STOP_FILE)) { return $true }
    try {
        if ([Console]::IsInputRedirected) { return $false }
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'Q' -or $k.Key -eq 'Escape' -or
                ($k.Key -eq 'C' -and ($k.Modifiers -band [ConsoleModifiers]::Control))) { return $true }
        }
    } catch { }
    return $false
}

# --- Đồng hồ và tiến độ ---
# PDF từ cỡ này trở lên thì báo trước là sẽ lâu.
$BigPdfBytes = 5MB

function Format-Clock([TimeSpan]$t) {
    if ($t.TotalHours -ge 1) { return '{0}:{1:00}:{2:00}' -f [int][Math]::Floor($t.TotalHours), $t.Minutes, $t.Seconds }
    return '{0:00}:{1:00}' -f $t.Minutes, $t.Seconds
}

function Format-Duration([TimeSpan]$t) {
    if ($t.TotalHours -ge 1) { return '{0} giờ {1} phút {2} giây' -f [int][Math]::Floor($t.TotalHours), $t.Minutes, $t.Seconds }
    if ($t.TotalMinutes -ge 1) { return '{0} phút {1} giây' -f $t.Minutes, $t.Seconds }
    return '{0} giây' -f [Math]::Max(1, [int][Math]::Round($t.TotalSeconds))
}

# Dòng trạng thái tự ghi đè lên chính nó. Gọi với chuỗi rỗng để xoá dòng.
# Đầu ra bị chuyển hướng (không phải cửa sổ thật) thì không vẽ.
$script:statusLen = 0
function Write-Status([string]$text) {
    try {
        if ([Console]::IsOutputRedirected) { return }
        $max = [Math]::Max(10, [Console]::WindowWidth - 1)   # không để tràn sang dòng thứ hai
        if ($text.Length -gt $max) { $text = $text.Substring(0, $max) }
        $pad = [Math]::Min($max, [Math]::Max($script:statusLen, $text.Length))
        Write-Host ("`r" + $text.PadRight($pad)) -NoNewline -ForegroundColor DarkCyan
        if (-not $text) { Write-Host "`r" -NoNewline }
        $script:statusLen = $text.Length
    } catch { }
}

# Ghi nhật ký. Không ghi được (thư mục chỉ đọc...) thì bỏ qua, không làm hỏng việc chuyển sách.
function Write-ToolLog([string[]]$lines) {
    try { Add-Content -LiteralPath $logFile -Encoding UTF8 -Value $lines -WhatIf:$false } catch { }
}

# Chạy một chương trình của Calibre ở nền, vừa chạy vừa hiện đồng hồ, phần trăm và canh phím dừng.
# Bấm dừng thì tắt luôn chương trình đó.
function Invoke-Background([string]$exe, [string[]]$arguments, [string]$logBase, [Diagnostics.Stopwatch]$clock, [string]$label) {
    $argLine = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $proc = Start-Process -FilePath $exe -ArgumentList $argLine -NoNewWindow -PassThru `
        -RedirectStandardOutput "$logBase.out" -RedirectStandardError "$logBase.err"
    [void]$proc.Handle   # PowerShell 5.1 cần giữ handle thì mới đọc được ExitCode
    $reader = $null; $tail = ''; $percent = -1
    try {
        while (-not $proc.WaitForExit(250)) {
            if (Test-StopKey) {
                # Tắt Calibre và các tiến trình con của nó (chỉ của lượt này, không đụng tiến trình khác)
                $ErrorActionPreference = 'SilentlyContinue'
                & taskkill.exe /PID $proc.Id /T /F 2>&1 | Out-Null
                $ErrorActionPreference = 'Stop'
                [void]$proc.WaitForExit(5000)
                return @{ Stopped = $true }
            }
            # Calibre in ra các dòng kiểu "34% Running transforms on e-book...": đọc tiếp phần mới ghi
            try {
                if (-not $reader) {
                    $fs = [IO.File]::Open("$logBase.out", 'Open', 'Read', 'ReadWrite, Delete')
                    $reader = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
                }
                $tail += $reader.ReadToEnd()
                foreach ($m in [regex]::Matches($tail, '(?m)^(\d{1,3})% ')) {
                    $v = [int]$m.Groups[1].Value
                    if ($v -le 100 -and $v -gt $percent) { $percent = $v }
                }
                $tail = $tail.Substring($tail.LastIndexOf("`n") + 1)   # giữ lại dòng đang ghi dở
            } catch { }   # không đọc được % thì vẫn còn đồng hồ
            $status = "  $label... " + (Format-Clock $clock.Elapsed)
            if ($percent -ge 0) { $status += " | $percent%" }
            Write-Status $status
        }
    } finally {
        if ($reader) { $reader.Dispose() }
        Write-Status ''
    }
    $log = ((Get-Content -LiteralPath "$logBase.out", "$logBase.err" -ErrorAction SilentlyContinue) | Out-String)
    return @{ Stopped = $false; Code = $proc.ExitCode; Log = $log }
}

# Hỏi KeoThaEbook-sach.py xem mỗi cuốn nên đi đâu, làm gì. Không hỏi được thì chuyển hết như v1.6.
function Get-BookPlan([IO.FileInfo[]]$files, $fromFolder, [bool]$scan, [string]$work) {
    $plan = @($files | ForEach-Object { [pscustomobject]@{ File = $_; Dest = 'kindle'; How = 'azw3'; Why = '' } })
    if (-not $hasHelper -or -not $plan.Count) { return , $plan }
    $list = Join-Path $work 'danh-sach.txt'; $result = Join-Path $work 'ket-qua.txt'
    $lines = $files | ForEach-Object { $(if ($fromFolder.ContainsKey($_.FullName)) { 'D' } else { 'F' }) + "`t" + $_.FullName }
    [IO.File]::WriteAllLines($list, [string[]]@($lines), (New-Object Text.UTF8Encoding($false)))
    $a = @('-e', $helper, '--', 'xep', $list, $result)
    if ($koDir) { $a += '--koreader' }
    if ($scan) { $a += '--quet' }
    if ($IncludeShort) { $a += '--ca-ngan' }
    if ($OldPdf) { $a += '--pdf-cu' }
    $r = Invoke-Background $calibreDebug $a (Join-Path $work 'xep') ([Diagnostics.Stopwatch]::StartNew()) 'Đang xem từng cuốn'
    if ($r.Stopped) { return $null }
    $rows = @(); if (Test-Path -LiteralPath $result) { $rows = [IO.File]::ReadAllLines($result) }
    if ($r.Code -ne 0 -or $rows.Count -ne $plan.Count) {
        Write-ToolLog "===== $(Get-Date -Format s) | xếp sách lỗi | exit $($r.Code)", $r.Log
        Write-Warning 'Không xem trước được sách, sẽ chuyển hết sang AZW3 như bình thường.'
        return , $plan
    }
    for ($n = 0; $n -lt $rows.Count; $n++) {
        $c = $rows[$n].Split("`t"); $plan[$n].Dest = $c[0]; $plan[$n].How = $c[1]; $plan[$n].Why = $c[2]
    }
    return , $plan
}

function Show-Group([string]$title, $items, [string]$color, [int]$max = 12) {
    if (-not $items.Count) { return }
    Write-Host "$title $($items.Count) cuốn" -ForegroundColor $color
    foreach ($x in ($items | Select-Object -First $max)) {
        Write-Host ('  - ' + $x.File.Name + $(if ($x.Why) { "  ($($x.Why))" })) -ForegroundColor DarkGray
    }
    if ($items.Count -gt $max) { Write-Host "  ... và $($items.Count - $max) cuốn nữa" -ForegroundColor DarkGray }
}

function Split-DroppedPaths([string]$line) {
    # Text dán vào khi kéo thả file vào cửa sổ: "C:\a b.pdf" "C:\c.pdf" hoặc C:\x.pdf
    $line = $line.Trim()
    if ($line.StartsWith('& ')) { $line = $line.Substring(2).Trim() }
    $whole = $line.Trim('"', "'")
    if ($whole -and $whole -notmatch '["<>|]') {
        try { if (Test-Path -LiteralPath $whole) { return , @($whole) } } catch { }
    }
    $out = foreach ($m in [regex]::Matches($line, '"([^"]+)"|''([^'']+)''|(\S+)')) {
        foreach ($g in 1..3) { if ($m.Groups[$g].Success) { $m.Groups[$g].Value } }
    }
    return , @($out)
}

# Chuyển một lượt. Trả về số file lỗi.
function Invoke-Batch([string[]]$src) {
    # Định dạng sẽ xử lý
    $scanKindle = (-not $src -or $src.Count -eq 0)
    if ($Formats) {
        $wanted = @($Formats | ForEach-Object { $_.TrimStart('.').ToLowerInvariant() })
        $bad = @($wanted | Where-Object { $AllFormats -notcontains $_ })
        if ($bad.Count) { throw "Định dạng không hỗ trợ: $($bad -join ', ')" }
    } elseif ($scanKindle) {
        $wanted = @($AllFormats | Where-Object { $KindleNative -notcontains $_ })
    } else {
        $wanted = $AllFormats
    }

    # Tên các AZW3 đã có trên Kindle (để bỏ qua sách đã chuyển)
    $existing = @{}
    Get-ChildItem -LiteralPath $docs -Recurse -File -Filter *.azw3 |
        ForEach-Object { $existing[$_.BaseName.ToLowerInvariant()] = $true }
    # Sách đã chép nguyên file: so cả đuôi file. Sách đã nằm bên KOReader cũng tính là có rồi.
    $existingFile = @{}
    if (-not $scanKindle) {
        Get-ChildItem -LiteralPath $docs -Recurse -File | ForEach-Object { $existingFile[$_.Name.ToLowerInvariant()] = $true }
        if ($koDir -and (Test-Path -LiteralPath $koDir)) {
            Get-ChildItem -LiteralPath $koDir -Recurse -File | ForEach-Object {
                $existingFile[$_.Name.ToLowerInvariant()] = $true
                if ('epub', 'azw3', 'azw', 'mobi' -contains (Get-Ext $_)) { $existing[$_.BaseName.ToLowerInvariant()] = $true }
            }
        }
    }

    # --- 2. Gom file ---
    if ($scanKindle) {
        Write-Host 'Đang quét file trên Kindle mà Kindle không đọc được...'
        $src = @($docs)
    }
    $fromFolder = @{}   # file lấy từ thư mục (không phải thả lẻ): được lọc bớt giấy tờ
    $found = foreach ($s in $src) {
        $exists = $false; try { $exists = Test-Path -LiteralPath $s } catch { }
        if (-not $exists) { Write-Warning "Bỏ qua, không tìm thấy: $s"; continue }
        $item = Get-Item -LiteralPath $s
        if ($item.PSIsContainer) {
            $inside = @(Get-FilesIn $s | Where-Object { $wanted -contains (Get-Ext $_) })
            if (-not $scanKindle) { $inside | ForEach-Object { $fromFolder[$_.FullName] = $true } }
            $inside
        } elseif ($wanted -contains (Get-Ext $item)) { $item }
        else { Write-Warning "Bỏ qua, định dạng không hỗ trợ: $($item.Name)" }
    }
    $found = @($found | Where-Object { -not $_.Name.StartsWith('~$') } | Sort-Object FullName -Unique)

    # --- 3. Lọc ---
    $todo = @()
    foreach ($grp in ($found | Group-Object { $_.BaseName.ToLowerInvariant() })) {
        $files = @($grp.Group | Where-Object {
            if (Test-Excluded $_.Name $Exclude) { Write-Host "  - Loại trừ: $($_.Name)" -ForegroundColor DarkGray; $false } else { $true }
        })
        if (-not $files.Count) { continue }
        $best = $files | Sort-Object { $AllFormats.IndexOf((Get-Ext $_)) } | Select-Object -First 1
        foreach ($o in $files) { if ($o -ne $best) { Write-Host "  - Trùng tên, dùng bản $(Get-Ext $best): $($o.Name)" -ForegroundColor DarkGray } }
        if (-not $Force -and ($existing.ContainsKey($grp.Name) -or $existingFile.ContainsKey($best.Name.ToLowerInvariant()))) {
            Write-Host "  - Đã có trên Kindle, bỏ qua: $($best.Name)" -ForegroundColor DarkGray; continue
        }
        $todo += $best
    }
    if ($scanKindle -and $todo.Count -eq 0) {
        Write-Host 'Trên Kindle không có file nào cần chuyển.' -ForegroundColor Cyan
    } else {
        Write-Host "Tìm thấy $($found.Count) file, cần chép $($todo.Count)." -ForegroundColor Cyan
    }

    $work = Join-Path $env:TEMP ('keothaebook-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    [void][System.IO.Directory]::CreateDirectory($work)

    # --- 4. Xếp sách: cuốn nào chép thẳng, cuốn nào chuyển, để ở đâu ---
    $plan = @(); $short = @()
    if ($todo.Count) {
        $plan = Get-BookPlan $todo $fromFolder $scanKindle $work
        if ($null -eq $plan) {
            Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue -WhatIf:$false
            Write-Host '===> ĐÃ DỪNG, chưa chép gì.' -ForegroundColor Yellow; return 0
        }
        $short = @($plan | Where-Object { $_.Dest -eq 'ngan' })
        foreach ($x in @($plan | Where-Object { $_.Dest -eq 'bo' })) {
            Write-Host "  - Bỏ qua: $($x.File.Name): $($x.Why)" -ForegroundColor Yellow
            Write-ToolLog "$(Get-Date -Format s) | BỎ QUA | $($x.File.Name) | $($x.Why)"
        }
        $plan = @($plan | Where-Object { 'kindle', 'koreader' -contains $_.Dest })
        if ($koDir -or $fromFolder.Count) {
            Write-Host ''
            Show-Group 'Đọc bằng Kindle (documents):' @($plan | Where-Object { $_.Dest -eq 'kindle' }) 'Cyan'
            Show-Group "Đọc bằng KOReader ($(if ($koDir) { Split-Path $koDir -Leaf })):" @($plan | Where-Object { $_.Dest -eq 'koreader' }) 'Cyan'
            Show-Group 'Không chép vì ngắn, giống giấy tờ hơn là sách:' $short 'Yellow' 6
        }
        if ($fromFolder.Count -and $Pause -and -not $WhatIfPreference -and ($plan.Count + $short.Count)) {
            $ask = 'Bấm Enter để bắt đầu' + $(if ($short.Count) { ', gõ T để chép cả tài liệu ngắn' }) + ', gõ K để thôi'
            $answer = (Read-Host $ask).Trim()
            if ($answer -eq 'k') { $plan = @(); $short = @() }
            elseif ($answer -eq 't') {
                foreach ($x in $short) { $x.Dest = 'kindle' }
                $plan = @($plan) + $short; $short = @()
            }
        } elseif ($short.Count) { Write-Host '(Muốn chép cả tài liệu ngắn thì thêm -IncludeShort.)' -ForegroundColor DarkGray }
    }

    # --- 5. Chuyển đổi và chép ---
    $ok = 0; $toKo = 0; $failed = @(); $i = 0; $stopped = $false
    $batchClock = [Diagnostics.Stopwatch]::StartNew()
    if ($plan.Count -gt 0) { Write-Host '(Muốn dừng giữa chừng: bấm Q, Esc hoặc Ctrl+C)' -ForegroundColor DarkGray }
    # Ctrl+C thành phím bình thường để dừng gọn gàng thay vì tắt ngang cả cửa sổ
    $oldCtrlC = $null
    try { if (-not [Console]::IsInputRedirected) { $oldCtrlC = [Console]::TreatControlCAsInput; [Console]::TreatControlCAsInput = $true } } catch { }
    try {
        foreach ($book in $plan) {
            $f = $book.File
            if (Test-StopKey) { $stopped = $true; break }
            $i++
            $ext = Get-Ext $f
            $out = Join-Path $work ($f.BaseName + '.azw3')
            Write-Host ("[{0}/{1}] {2}" -f $i, $plan.Count, $f.Name)
            if (-not $PSCmdlet.ShouldProcess($f.Name, $(if ($book.How -eq 'chep') { 'Chép nguyên file vào Kindle' } else { 'Chuyển sang AZW3 và chép vào Kindle' }))) { continue }
            $clock = [Diagnostics.Stopwatch]::StartNew()
            if ($ext -eq 'pdf' -and $book.How -ne 'chep' -and $f.Length -ge $BigPdfBytes) {
                Write-Host ('  PDF nặng ({0:N1} MB): có thể mất vài phút, % có lúc đứng yên khá lâu. Cứ để chạy nhé.' -f ($f.Length / 1MB)) -ForegroundColor Yellow
            }
            try {
                $in = $f.FullName; $leaf = $f.BaseName + '.azw3'; $extra = @()
                if ($book.How -eq 'chep') { $out = $f.FullName; $leaf = $f.Name }
                elseif ($in.Length -ge 250) {   # đường dẫn quá dài: Calibre và Word cần bản sao tên ngắn
                    $in = Join-Path $work "nguon-$i.$ext"; Copy-Item -LiteralPath $f.FullName -Destination $in -WhatIf:$false
                }
                if ($ext -eq 'doc' -and $book.How -ne 'chep') {
                    $source = $in; $in = Join-Path $work ($f.BaseName + '.docx')
                    Convert-DocToDocx $source $in
                } elseif ($book.How -eq 'pdf') {
                    # PDF có chữ: ghép lại câu văn, bỏ số trang... rồi mới đưa cho Calibre
                    $pdfDir = Join-Path $work "pdf-$i"; [void][IO.Directory]::CreateDirectory($pdfDir)
                    $r = Invoke-Background $calibreDebug @('-e', $helper, '--', 'pdf', $in, $pdfDir, $f.BaseName) (Join-Path $work "ghep-$i") $clock 'Đang ghép lại câu văn'
                    if ($r.Stopped) { $stopped = $true; Write-Host '  Đã dừng, cuốn này chưa được chép.' -ForegroundColor Yellow; break }
                    $html = Join-Path $pdfDir 'sach.html'; $cover = Join-Path $pdfDir 'bia.jpg'
                    if ($r.Code -eq 0 -and (Test-Path -LiteralPath $html)) {
                        $in = $html; $extra = @('--chapter', '//h:h2', '--level1-toc', '//h:h2', '--level2-toc', '//h:h3')
                        if (Test-Path -LiteralPath $cover) { $extra += @('--cover', $cover) }
                    } else {
                        Write-Host '  PDF này không ghép lại câu được, dùng cách chuyển thường.' -ForegroundColor DarkGray
                        Write-ToolLog "===== $(Get-Date -Format s) | ghép PDF lỗi | $($f.FullName) | exit $($r.Code)", $r.Log
                    }
                }
                if ($ext -eq 'pdf' -and -not $extra.Count) { $extra = @('--enable-heuristics') }
                if ($book.How -ne 'chep') {
                    $r = Invoke-Background $Calibre (@($in, $out, '--output-profile', $OutputProfile) + $extra) (Join-Path $work "calibre-$i") $clock 'Đang chuyển'
                    if ($r.Stopped) { $stopped = $true; Write-Host '  Đã dừng, cuốn này chưa được chép.' -ForegroundColor Yellow; break }
                    if ($r.Code -ne 0 -or -not (Test-Path -LiteralPath $out)) {
                        Write-ToolLog "===== $(Get-Date -Format s) | $($f.FullName) | exit $($r.Code)", $r.Log
                        if ($r.Log -match 'DRM') { throw 'Sách có DRM (khoá bản quyền của cửa hàng): tool không hỗ trợ, bỏ qua.' }
                        throw "Calibre lỗi (exit $($r.Code)), xem KeoThaEbook.log"
                    }
                }
                # Chép ra tên tạm rồi mới đổi tên, để nếu bị tắt ngang thì Kindle không giữ file dở dang
                $destDir = if ($book.Dest -eq 'koreader') { $koDir } else { $docs }
                [void][IO.Directory]::CreateDirectory($destDir)
                $final = Join-Path $destDir $leaf
                $partial = "$final.stktmp"
                Write-Status '  Đang chép vào Kindle...'
                try {
                    Copy-Item -LiteralPath $out -Destination $partial -Force
                    Move-Item -LiteralPath $partial -Destination $final -Force
                } finally { Write-Status '' }
                $existing[$f.BaseName.ToLowerInvariant()] = $true
                if ($book.Dest -eq 'koreader') { $toKo++ }
                $ok++; $script:okTotal++
                $took = Format-Duration $clock.Elapsed
                Write-Host "  XONG ($took)" -ForegroundColor Green
                Write-ToolLog "$(Get-Date -Format s) | XONG | $($f.Name) | $took"
            } catch {
                $msg = $_.Exception.Message; $took = Format-Duration $clock.Elapsed
                Write-Warning "  LỖI sau ${took}: $msg"
                Write-ToolLog "$(Get-Date -Format s) | LỖI | $($f.Name) | $took | $msg"
                $failed += $f.Name
            }
        }
    } finally {
        try { if ($null -ne $oldCtrlC) { [Console]::TreatControlCAsInput = $oldCtrlC } } catch { }
        if ($script:Word) {
            try { $script:Word.Quit() } catch { }
            [void][Runtime.InteropServices.Marshal]::ReleaseComObject($script:Word); $script:Word = $null
        }
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue -WhatIf:$false
    }

    # --- 6. Xoá file gốc trùng trên Kindle (tuỳ chọn) ---
    $removed = 0
    if ($RemoveOriginal -and -not $stopped) {
        $candidates = Get-ChildItem -LiteralPath $docs -Recurse -File | Where-Object { (Get-Ext $_) -ne 'azw3' -and $wanted -contains (Get-Ext $_) }
        foreach ($e in $candidates) {
            $azw = Join-Path $e.DirectoryName ($e.BaseName + '.azw3')
            if (-not (Test-Path -LiteralPath $azw)) { $azw = Join-Path $docs ($e.BaseName + '.azw3') }
            if ((Test-Path -LiteralPath $azw) -and (Get-Item -LiteralPath $azw).Length -gt 10KB) {
                if ($PSCmdlet.ShouldProcess($e.FullName, 'Xoá vĩnh viễn file gốc (đã có AZW3)')) {
                    Remove-Item -LiteralPath $e.FullName -Force
                    $removed++
                }
            }
        }
    }

    # --- Tổng kết ---
    $total = Format-Duration $batchClock.Elapsed
    Write-Host ''
    if ($stopped) {
        $left = $plan.Count - $ok - $failed.Count
        Write-Host ("===> ĐÃ DỪNG: đã chép {0} cuốn, còn {1} cuốn chưa chép." -f $ok, $left) -ForegroundColor Yellow
        Write-Host "     Tổng thời gian: $total" -ForegroundColor Yellow
        Write-ToolLog "$(Get-Date -Format s) | ĐÃ DỪNG | đã chép $ok, còn $left | $total"
        Write-Host '     Lần sau kéo lại đúng các file đó, tool sẽ tự bỏ qua những cuốn đã chép.' -ForegroundColor DarkGray
    } elseif ($plan.Count -gt 0) {
        $color = if ($failed.Count) { 'Yellow' } else { 'Green' }
        Write-Host ("===> XONG: đã chép {0}/{1} cuốn vào Kindle." -f $ok, $plan.Count) -ForegroundColor $color
        Write-Host "     Tổng thời gian: $total" -ForegroundColor $color
    }
    if ($RemoveOriginal) { Write-Host "Đã xoá file gốc trùng: $removed" }
    if ($failed.Count) {
        Write-Host "Lỗi: $($failed.Count) (chi tiết trong $logFile)" -ForegroundColor Red
        $failed | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    }
    if ($ok -gt 0) { Write-Host 'Nhớ Eject Kindle trước khi rút cáp; sách sẽ hiện trong thư viện sau vài phút.' -ForegroundColor Yellow }
    if ($toKo -gt 0) { Write-Host "$toKo cuốn nằm bên KOReader: mở KOReader, vào thư mục $(Split-Path $koDir -Leaf)." -ForegroundColor Yellow }
    return $failed.Count
}

# --- Chạy ---
$script:okTotal = 0
$failTotal = Invoke-Batch $Source

# Chế độ cửa sổ (bấm đúp / kéo thả): cho kéo thêm file vào chính cửa sổ này.
while ($Pause) {
    Write-Host ''
    Write-Host '------------------------------------------------------------' -ForegroundColor DarkGray
    Write-Host 'Muốn chép sách: KÉO THẢ file hoặc thư mục vào cửa sổ này, rồi bấm Enter.' -ForegroundColor Yellow
    $line = Read-Host 'Hoặc bấm Enter luôn để thoát'
    if (-not $line -or -not $line.Trim()) { break }
    Write-Host ''
    $failTotal += Invoke-Batch (Split-DroppedPaths $line)
}
# Lời cảm ơn + ủng hộ (chỉ hiện một lần khi thoát, và chỉ khi đã chép được sách)
if ($script:okTotal -gt 0) {
    Write-Host ''
    Write-Host 'Thấy tool hữu ích? Giới thiệu cho người đang cần nhé. Cảm ơn bạn!' -ForegroundColor Magenta
}
exit ([int]($failTotal -gt 0))
