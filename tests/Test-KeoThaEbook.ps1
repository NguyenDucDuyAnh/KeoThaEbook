<#
.SYNOPSIS
  Automated checks for KeoThaEbook.ps1. Runs locally or on GitHub Actions (windows-latest).

.DESCRIPTION
  1. File format: KeoThaEbook.ps1 is UTF-8 with BOM; .ps1/.bat use CRLF line endings.
  2. The script parses without syntax errors.
  3. The version number matches in the script, both READMEs and CHANGELOG.md.
  4. If Calibre is installed: end-to-end conversion against a FAKE Kindle folder in %TEMP%
     (never touches a real Kindle), including a Vietnamese file name.

  This file is kept ASCII-only on purpose so it reads correctly in any PowerShell/encoding.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tests\Test-KeoThaEbook.ps1
#>
param(
    # Path to ebook-convert.exe or the Calibre folder. Empty = auto-detect.
    [string]$Calibre
)

$ErrorActionPreference = 'Stop'
$repo   = Split-Path -Parent $PSScriptRoot
$script = Join-Path $repo 'KeoThaEbook.ps1'
$script:failures = 0

function Pass([string]$msg) { Write-Host "  [PASS] $msg" -ForegroundColor Green }
function Fail([string]$msg) { Write-Host "  [FAIL] $msg" -ForegroundColor Red; $script:failures++ }
function Check([bool]$cond, [string]$msg) { if ($cond) { Pass $msg } else { Fail $msg } }

# ---------------------------------------------------------------- 1. File format
Write-Host '1. File format' -ForegroundColor Cyan
$bytes = [IO.File]::ReadAllBytes($script)
Check ($bytes.Length -gt 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) `
    'KeoThaEbook.ps1 starts with a UTF-8 BOM (needed for Vietnamese text in PowerShell 5.1)'
foreach ($name in 'KeoThaEbook.ps1', 'KeoThaEbook.bat') {
    $text = [IO.File]::ReadAllText((Join-Path $repo $name))
    $lf   = ([regex]::Matches($text, "(?<!`r)`n")).Count
    Check ($lf -eq 0) "$name uses CRLF line endings (found $lf bare LF)"
}

# ---------------------------------------------------------------- 2. Syntax
Write-Host '2. Syntax' -ForegroundColor Cyan
$tokens = $null; $errors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($script, [ref]$tokens, [ref]$errors)
Check ($errors.Count -eq 0) "KeoThaEbook.ps1 parses ($($errors.Count) errors)"
foreach ($e in $errors) { Write-Host "         line $($e.Extent.StartLineNumber): $($e.Message)" -ForegroundColor Red }

# ---------------------------------------------------------------- 3. Version
Write-Host '3. Version numbers' -ForegroundColor Cyan
$utf8 = New-Object System.Text.UTF8Encoding($false)
$src  = [IO.File]::ReadAllText($script, $utf8)
$ver  = if ($src -match "\`$Version\s*=\s*'([\d.]+)'") { $Matches[1] } else { $null }
Check ([bool]$ver) "Script declares `$Version ($ver)"
if ($ver) {
    $esc = [regex]::Escape($ver)
    Check ($src -match "v$esc") "Script synopsis mentions v$ver"
    foreach ($md in 'README.md', 'README.en.md') {
        $first = ([IO.File]::ReadAllLines((Join-Path $repo $md), $utf8) | Select-Object -First 1)
        Check ($first -match "v$esc\b") "$md title says v$ver"
    }
    $cl = [IO.File]::ReadAllText((Join-Path $repo 'CHANGELOG.md'), $utf8)
    $top = if ($cl -match '## \[([\d.]+)\]') { $Matches[1] } else { '' }
    Check ($top -eq $ver) "Newest CHANGELOG.md entry is $ver (found '$top')"
}

# ---------------------------------------------------------------- 4. End-to-end
Write-Host '4. End-to-end conversion (fake Kindle)' -ForegroundColor Cyan
if (-not $Calibre) {
    $guess = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ } |
        ForEach-Object { Join-Path $_ 'Calibre2\ebook-convert.exe' } |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $guess) { $cmd = Get-Command ebook-convert -ErrorAction SilentlyContinue; if ($cmd) { $guess = $cmd.Source } }
    $Calibre = $guess
}
if (-not $Calibre) {
    if ($env:CI) { Fail 'Calibre not found on the CI machine' }
    else { Write-Host '  [SKIP] Calibre not installed; skipping end-to-end tests.' -ForegroundColor Yellow }
} else {
    $exe = if (Test-Path -LiteralPath $Calibre -PathType Container) { Join-Path $Calibre 'ebook-convert.exe' } else { $Calibre }
    Write-Host "  Calibre: $exe"

    $work   = Join-Path ([IO.Path]::GetTempPath()) ('ktetest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $kindle = Join-Path $work 'kindle'
    $docs   = Join-Path $kindle 'documents'
    $books  = Join-Path $work 'books'
    $tool   = Join-Path $work 'tool'
    foreach ($d in $docs, (Join-Path $kindle 'system'), $books, $tool) { [void][IO.Directory]::CreateDirectory($d) }
    # Run a copy of the tool, so calibre-path.txt / log / shortcut don't land in the repo
    Copy-Item -LiteralPath $script -Destination $tool
    Copy-Item -LiteralPath (Join-Path $repo 'KeoThaEbook-sach.py') -Destination $tool
    $toolPs1 = Join-Path $tool 'KeoThaEbook.ps1'

    # Varied text (so the AZW3 is comfortably larger than the 10 KB -RemoveOriginal threshold)
    $rnd = New-Object System.Random 42
    $words = 'sach', 'doc', 'kindle', 'chuong', 'trang', 'mot', 'hai', 'ba', 'nguoi', 'thoi', 'gian', 'ngay', 'dem'
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in 1..12) {
        [void]$sb.AppendLine("# Chapter $ch").AppendLine()
        foreach ($p in 1..25) {
            $line = (1..40 | ForEach-Object { $words[$rnd.Next($words.Count)] + $rnd.Next(1000) }) -join ' '
            [void]$sb.AppendLine($line).AppendLine()
        }
    }
    # Vietnamese file name built from char codes: "Sach mau tieng Viet" with diacritics
    $viName = 'S' + [char]0xE1 + 'ch m' + [char]0x1EAB + 'u ti' + [char]0x1EBF + 'ng Vi' + [char]0x1EC7 + 't'
    $md = Join-Path $books "$viName.md"
    [IO.File]::WriteAllText($md, $sb.ToString(), $utf8)
    [IO.File]::WriteAllText((Join-Path $books 'page.html'),
        "<html><head><meta charset='utf-8'><title>Page</title></head><body><h1>Hello</h1><p>$($sb.ToString().Substring(0, 3000))</p></body></html>", $utf8)

    # An EPUB already sitting on the "Kindle" (made with Calibre itself)
    $epub = Join-Path $docs 'On Kindle.epub'
    & $exe $md $epub | Out-Null
    Check (Test-Path -LiteralPath $epub) 'Prepared sample EPUB on the fake Kindle'

    function Invoke-Tool([string[]]$toolArgs) {
        $all = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $toolPs1) + $toolArgs
        # PowerShell 5.1 turns child stderr into errors under 'Stop', so relax it here
        $ErrorActionPreference = 'Continue'
        $out = & powershell.exe @all 2>&1 | Out-String
        return @{ Code = $LASTEXITCODE; Out = $out }
    }

    # 4a. Scan mode (no source): converts the EPUB on the Kindle. Calibre given as a FOLDER.
    $r = Invoke-Tool @('-KindleRoot', $kindle, '-Calibre', (Split-Path $exe))
    Check ($r.Code -eq 0) "Scan mode exits 0 (got $($r.Code))"
    $azwKindle = Join-Path $docs 'On Kindle.azw3'
    Check (Test-Path -LiteralPath $azwKindle) 'Scan mode created On Kindle.azw3'
    if ($r.Code -ne 0) { Write-Host $r.Out }
    Check (Test-Path -LiteralPath (Join-Path $tool 'calibre-path.txt')) 'Remembered Calibre path in calibre-path.txt'

    # 4b. Source folder mode, including the Vietnamese file name
    $r = Invoke-Tool @($books, '-KindleRoot', $kindle, '-IncludeShort')
    Check ($r.Code -eq 0) "Folder mode exits 0 (got $($r.Code))"
    if ($r.Code -ne 0) { Write-Host $r.Out }
    Check (Test-Path -LiteralPath (Join-Path $docs "$viName.azw3")) 'Converted the file with a Vietnamese name'
    Check (Test-Path -LiteralPath (Join-Path $docs 'page.azw3')) 'Converted page.html'
    $leftovers = @(Get-ChildItem -LiteralPath $docs -Filter *.stktmp -Recurse)
    Check ($leftovers.Count -eq 0) 'No half-copied .stktmp files left on the Kindle'

    # v1.6: the log records every finished book with its duration
    $logText = [IO.File]::ReadAllText((Join-Path $tool 'KeoThaEbook.log'), $utf8)
    Check ($logText -match '\| XONG \| page\.html \| \d+') 'Log records finished books with their duration'

    # 4c. Running again skips books that already have an AZW3
    $before = (Get-Item -LiteralPath $azwKindle).LastWriteTimeUtc
    Start-Sleep -Seconds 1
    $r = Invoke-Tool @($books, '-KindleRoot', $kindle)
    Check ($r.Code -eq 0) "Second run exits 0 (got $($r.Code))"
    $r = Invoke-Tool @('-KindleRoot', $kindle)
    Check ((Get-Item -LiteralPath $azwKindle).LastWriteTimeUtc -eq $before) 'Second run skipped the already-converted book'

    # 4d. -RemoveOriginal -WhatIf deletes nothing; -RemoveOriginal deletes the EPUB
    $r = Invoke-Tool @('-KindleRoot', $kindle, '-RemoveOriginal', '-WhatIf')
    Check (Test-Path -LiteralPath $epub) '-RemoveOriginal -WhatIf kept the original EPUB'
    if ((Get-Item -LiteralPath $azwKindle).Length -gt 10KB) {
        $r = Invoke-Tool @('-KindleRoot', $kindle, '-RemoveOriginal')
        Check (-not (Test-Path -LiteralPath $epub)) '-RemoveOriginal deleted the EPUB that now has an AZW3'
    } else {
        Write-Host '  [SKIP] Sample AZW3 is under 10 KB; skipping the real -RemoveOriginal test.' -ForegroundColor Yellow
    }

    # 4f. v1.7: a mixed folder is split between the Kindle reader and KOReader
    $k2 = Join-Path $work 'kindle2'; $docs2 = Join-Path $k2 'documents'
    # A folder path longer than 260 characters used to stop the tool
    $mixed = Join-Path $work 'mixed'; $deep = $mixed
    foreach ($n in 1..3) { $deep = Join-Path $deep (('a very long folder name ' * 4) + $n) }
    foreach ($d in $docs2, (Join-Path $k2 'system'), (Join-Path $k2 'koreader'), $mixed) { [void][IO.Directory]::CreateDirectory($d) }
    [IO.File]::WriteAllText((Join-Path $k2 'koreader\settings.reader.lua'), "return {`n    [`"home_dir`"] = `"/mnt/us/koreader/$viName`",`n}`n", $utf8)
    $ko = Join-Path $k2 "koreader\$viName"
    $sbHtml = New-Object System.Text.StringBuilder
    $paras = foreach ($n in 1..120) {
        ((1..(30 + ($n * 13) % 60) | ForEach-Object { $words[$rnd.Next($words.Count)] }) -join ' ') + " end of paragraph $n."
    }
    $paras | ForEach-Object { [void]$sbHtml.Append("<p style='text-align:justify'>$_</p>") }
    $html = Join-Path $work 'src.html'
    [IO.File]::WriteAllText($html, "<html><head><meta charset='utf-8'><title>T</title></head><body>$sbHtml</body></html>", $utf8)
    & $exe $html (Join-Path $mixed 'Text book.pdf') --paper-size a5 --pdf-page-numbers | Out-Null
    & $exe $html (Join-Path $mixed "$viName.epub") | Out-Null
    [IO.File]::WriteAllText((Join-Path $mixed 'secret.txt'), 'short note', $utf8)
    & cmd.exe /c "mkdir `"\\?\$deep`"" | Out-Null
    $r = Invoke-Tool @($mixed, '-KindleRoot', $k2, '-WhatIf')
    Check (@(Get-ChildItem -LiteralPath $docs2).Count -eq 0 -and -not (Test-Path -LiteralPath $ko)) '-WhatIf copies nothing'
    $r = Invoke-Tool @($mixed, '-KindleRoot', $k2)
    Check ($r.Code -eq 0) "Mixed folder exits 0 (got $($r.Code))"
    Check (Test-Path -LiteralPath (Join-Path $docs2 'Text book.azw3')) 'Text PDF converted into documents'
    $koEpub = Join-Path $ko "$viName.epub"
    Check ((Test-Path -LiteralPath $koEpub) -and (Get-FileHash -LiteralPath $koEpub).Hash -eq (Get-FileHash -LiteralPath (Join-Path $mixed "$viName.epub")).Hash) 'EPUB copied unchanged into the KOReader folder'
    Check (@(Get-ChildItem -LiteralPath $k2 -Recurse -Filter 'secret*').Count -eq 0) 'Short private note is left out'
    if ($script:failures) { Write-Host $r.Out }
    if (Test-Path -LiteralPath (Join-Path $docs2 'Text book.azw3')) {
        $txt = Join-Path $work 'check.txt'
        & $exe (Join-Path $docs2 'Text book.azw3') $txt --max-line-length 0 | Out-Null
        $got = @([IO.File]::ReadAllLines($txt, $utf8) | ForEach-Object { $_.Trim() })
        $good = @($paras | Where-Object { $got -contains $_ }).Count
        Check ($good -ge 114) "PDF paragraphs survive page breaks ($good/120)"
    }
    Copy-Item -LiteralPath (Join-Path $mixed "$viName.epub") -Destination (Join-Path $docs2 'Already there.epub')
    $r = Invoke-Tool @('-KindleRoot', $k2)
    Check ((Test-Path -LiteralPath (Join-Path $docs2 'Already there.azw3')) -and -not (Test-Path -LiteralPath (Join-Path $ko 'Already there.epub'))) 'Scan mode converts in place, never moves books to KOReader'
    $r = Invoke-Tool @($mixed, '-KindleRoot', $k2, '-NoSplit', '-RemoveOriginal')
    Check (Test-Path -LiteralPath (Join-Path $docs2 'Text book.azw3')) '-RemoveOriginal never deletes AZW3 files'
    $r = Invoke-Tool @($mixed, '-KindleRoot', $k2, '-NoSplit', '-Force')
    Check (Test-Path -LiteralPath (Join-Path $docs2 "$viName.azw3")) '-NoSplit puts everything into documents'

    # 4e. Missing Kindle gives a clear error and a non-zero exit code
    $r = Invoke-Tool @('-KindleRoot', (Join-Path $work 'no-such-kindle'))
    Check ($r.Code -ne 0) "Missing Kindle folder exits non-zero (got $($r.Code))"

    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:failures) { Write-Host "$($script:failures) check(s) FAILED" -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed' -ForegroundColor Green
exit 0
