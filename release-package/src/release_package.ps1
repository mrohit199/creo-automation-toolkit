# Release Package - rename + zip script.
# Called by release-package.html through a queued Creo macro (@SYSTEM). Do not run by hand
# except "-Mode SelfTest".
#
#   -Mode Prepare  : runs just before Creo's PDF/DXF export. Creates empty placeholder
#                    <drawing>.pdf / .dxf if missing, so Creo's "file exists, overwrite?"
#                    prompt always appears - the recorded macros click OK on that prompt.
#   -Mode Finish   : runs after the PDF/DXF export. Waits for the fresh files, moves them
#                    into <WorkDir>\<Package>\ with UPPER CASE names, zips that folder to
#                    <WorkDir>\<Package>.ZIP, and shows a popup with the result.
#   -Mode SelfTest : checks PowerShell, the working folder, and zipping; shows a popup.
#
#   Batch mode (release-package.html?batch=1):
#   -Mode ReadList : reads a CSV / TXT / XLSX list of drawings (-ListFile) and writes it as a small
#                    JS data file (-Out) that the page loads with a <script> tag (-Token = its key).
#   -Mode Finish   : with -ResultFile, writes the result there instead of showing a popup.
#   -Mode Collect  : PDF-only / STEP-only runs. Waits for the fresh files (-Kinds pdf and/or step), moves them
#                    with UPPER CASE names into <WorkDir>\<Folder>\ (created if missing, never emptied),
#                    and writes the result to -ResultFile.
#   -Mode Cleanup  : end of a batch - removes the ~rp_batch_*.js helper files (no popup). "Notify" = same.
#   -Mode Open     : opens <WorkDir>\<Folder> (or <WorkDir>) in Explorer.
#   -Mode Update   : the page's "Update now". Copies the shared update folder (-Source) to %TEMP%, checks the
#                    copy is one consistent version, then starts its install.ps1 -Update (detached, so Creo
#                    isn't held up; the installer shows the Windows administrator prompt and a short result).
#
#   -DxfTag        : the page exported the DXF itself as <DxfTag>*.dxf (no overwrite prompt possible);
#                    Finish renames it back to the drawing name. Empty = recorded DXF macro was used.
#
# Log: %TEMP%\ReleasePackage\last_run.log
# Keep this file plain ASCII (it is read with [IO.File]::ReadAllText).

param(
    [string]$Mode = "SelfTest",
    [string]$WorkDir = "",
    [string]$Drawing = "",
    [string]$Package = "",
    [string]$Steps = "",
    [string]$Start = "0",
    [string]$DxfTag = "",      # optional: DXF exported under <DxfTag>*.dxf, renamed back to <Drawing>
    [string]$Failed = "",      # STEP exports that failed in Creo (names), reported in the popup
    [string]$Sheets = "0",     # sheet count of the drawing, used to check the DXF has every sheet
    [string]$Batch = "",       # "1" = part of a batch: keep appending to the log
    [string]$ResultFile = "",  # batch: write the result here (JS) instead of a popup
    [string]$Token = "",       # batch: key under which the page looks up the result / list
    [string]$ListFile = "",    # ReadList: the CSV / TXT / XLSX to read
    [string]$Out = "",         # ReadList: JS data file to write
    [string]$Message = "",     # (unused since v1.5.0, kept so older pages don't fail)
    [string]$Kinds = "",       # Prepare / Collect: which files - "pdf", "dxf", "step" (comma separated)
    [string]$Folder = "",      # Collect / Open: output folder inside WorkDir, e.g. PDF_2026-10-27
    [string]$Source = "",      # Update: the shared folder new versions are published in
    [string]$Version = ""      # Update: the version the page offered (for the log)
)

# Paths arrive with forward slashes (Creo's macro player mangles backslashes) - normalise on Windows.
if ([System.IO.Path]::DirectorySeparatorChar -eq '\') {
    $WorkDir = $WorkDir -replace '/', '\'; $ResultFile = $ResultFile -replace '/', '\'
    $ListFile = $ListFile -replace '/', '\'; $Out = $Out -replace '/', '\'; $Source = $Source -replace '/', '\'
}

$ErrorActionPreference = "Stop"
$Title   = "Release Package"
$LogDir  = Join-Path $env:TEMP "ReleasePackage"
$LogFile = Join-Path $LogDir "last_run.log"
$WaitSeconds = 45          # longest time to wait for Creo's PDF/DXF to appear

$ICON_ERROR = 0x10; $ICON_WARN = 0x30; $ICON_INFO = 0x40; $BTN_YESNO = 0x4; $ANSWER_YES = 6
$CHECK = [string][char]0x2713; $CROSS = [string][char]0x2717; $TIMES = [string][char]0x00D7   # popup glyphs (file stays ASCII)
$TOPMOST = 0x40000         # keeps the popup in front of Creo

function Write-Log([string]$Message, [switch]$New) {
    try {
        if (-not (Test-Path -LiteralPath $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }
        $line = "{0:yyyy-MM-dd HH:mm:ss.fff}  [{1}] {2}" -f (Get-Date), $Mode, $Message
        if ($New) { Set-Content -LiteralPath $LogFile -Value $line } else { Add-Content -LiteralPath $LogFile -Value $line }
    } catch { }
}

function Show-Popup([string]$Text, [int]$Flags) {
    try {
        $shell = New-Object -ComObject WScript.Shell
        return $shell.Popup($Text, 0, $Title, ($Flags -bor $TOPMOST))
    } catch {
        Add-Type -AssemblyName PresentationFramework
        [void][System.Windows.MessageBox]::Show($Text, $Title)
        return 1
    }
}

function Test-Unlocked([string]$Path) {
    try { $fs = [System.IO.File]::Open($Path, 'Open', 'Read', 'None'); $fs.Close(); return $true }
    catch { return $false }
}

# Fresh = written during this run and not empty.
function Get-Fresh([string]$Pattern, [datetime]$SinceUtc) {
    return @(Get-ChildItem -LiteralPath $WorkDir -Filter $Pattern -File -ErrorAction SilentlyContinue |
             Where-Object { $_.Length -gt 0 -and $_.LastWriteTimeUtc -ge $SinceUtc })
}

# Waits until fresh files matching $Pattern exist, stop growing and are not locked.
function Wait-Files([string]$Pattern, [datetime]$SinceUtc, [datetime]$Deadline) {
    while ($true) {
        $first = @(Get-Fresh $Pattern $SinceUtc)
        if ($first.Count -gt 0) {
            Start-Sleep -Milliseconds 800
            $second = @(Get-Fresh $Pattern $SinceUtc)
            $sameSize = ($first.Count -eq $second.Count)
            if ($sameSize) {
                for ($i = 0; $i -lt $first.Count; $i++) {
                    $match = $second | Where-Object { $_.FullName -eq $first[$i].FullName } | Select-Object -First 1
                    if (-not $match -or $match.Length -ne $first[$i].Length) { $sameSize = $false; break }
                }
            }
            $unlocked = $true
            foreach ($f in $second) { if (-not (Test-Unlocked $f.FullName)) { $unlocked = $false; break } }
            if ($sameSize -and $unlocked) { return $second }
            if ((Get-Date) -ge $Deadline) { return $second }
        }
        elseif ((Get-Date) -ge $Deadline) { return @() }
        else { Start-Sleep -Milliseconds 500 }
    }
}

function Remove-EmptyPlaceholders {
    foreach ($ext in @("pdf", "dxf")) {
        $p = Join-Path $WorkDir ($Drawing + "." + $ext)
        try {
            if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p).Length -eq 0)) {
                Remove-Item -LiteralPath $p -Force
                Write-Log "Removed unused placeholder $p"
            }
        } catch { Write-Log "Could not remove placeholder ${p}: $($_.Exception.Message)" }
    }
}

# Creo leaves <name>__out.log.N / <name>_dxf__out.log.N next to every export. Remove the ones
# written during this run for the files we exported (older logs are left alone).
function Remove-ExportLogs([datetime]$SinceUtc) {
    $bases = @()
    if ($Drawing) { $bases += $Drawing }
    foreach ($s in ($Steps -split ",")) { if ($s.Trim()) { $bases += [System.IO.Path]::GetFileNameWithoutExtension($s.Trim()) } }
    if ($DxfTag) { $bases += $DxfTag }
    foreach ($b in $bases) {
        foreach ($f in @(Get-Fresh ($b + "*__out.log*") $SinceUtc)) {
            try { Remove-Item -LiteralPath $f.FullName -Force; Write-Log "Removed export log $($f.Name)" } catch { }
        }
    }
}

# Writes  window.__rp['<Token>'] = <json>;  so the page can load it with a <script> tag.
function Write-JsData([string]$Path, $Data) {
    $json = ConvertTo-Json -InputObject $Data -Depth 6 -Compress
    $js = "window.__rp = window.__rp || {}; window.__rp['" + $Token + "'] = " + $json + ";"
    $dir = Split-Path $Path -Parent
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($Path, $js, (New-Object System.Text.UTF8Encoding($false)))
}

function Test-Kind([string]$Kind, [string]$Default) {
    $k = $Kinds; if (-not $k) { $k = $Default }
    return ((("," + $k.ToLowerInvariant() + ",") -replace '\s', '').Contains("," + $Kind + ","))
}

# Moves a file to $Dir with an UPPER CASE name, replacing an older copy. Returns the new name or "" if it failed.
function Move-Upper($File, [string]$Dir) {
    $upper = $File.Name.ToUpperInvariant()
    $dest  = Join-Path $Dir $upper
    if (Test-Path -LiteralPath $dest) {
        try { Remove-Item -LiteralPath $dest -Force } catch { return "" }
    }
    try { Move-Item -LiteralPath $File.FullName -Destination $dest -Force }
    catch { try { Copy-Item -LiteralPath $File.FullName -Destination $dest -Force } catch { return "" } }
    return $upper
}

function Get-ColIndex([string]$Ref) {
    $letters = ($Ref -replace '[0-9]', '').ToUpperInvariant()
    $n = 0
    foreach ($ch in $letters.ToCharArray()) { $n = $n * 26 + ([int]$ch - 64) }
    return $n - 1
}

function Read-ZipText($Zip, [string]$Name) {
    $e = $Zip.GetEntry($Name)
    if (-not $e) { return $null }
    $sr = New-Object System.IO.StreamReader($e.Open())
    try { return $sr.ReadToEnd() } finally { $sr.Close() }
}

# First worksheet of an .xlsx, as an array of string arrays (no Excel needed).
function Read-XlsxRows([string]$File) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [System.IO.Compression.ZipFile]::OpenRead($File)
    try {
        $sheetPath = "xl/worksheets/sheet1.xml"
        $wbText = Read-ZipText $zip "xl/workbook.xml"; $relText = Read-ZipText $zip "xl/_rels/workbook.xml.rels"
        if ($wbText -and $relText) {
            $wb = [xml]$wbText; $rels = [xml]$relText
            $first = @($wb.workbook.sheets.sheet)[0]
            $rid = $first.GetAttribute("id", "http://schemas.openxmlformats.org/officeDocument/2006/relationships")
            $target = (@($rels.Relationships.Relationship) | Where-Object { $_.Id -eq $rid } | Select-Object -First 1).Target
            if ($target) { if ($target.StartsWith("/")) { $sheetPath = $target.TrimStart("/") } else { $sheetPath = "xl/" + $target } }
        }
        $shared = @()
        $ssText = Read-ZipText $zip "xl/sharedStrings.xml"
        if ($ssText) { foreach ($si in @(([xml]$ssText).sst.si)) { $shared += [string]$si.InnerText } }
        $sheetText = Read-ZipText $zip $sheetPath
        if (-not $sheetText) { throw "Couldn't find the first worksheet in the Excel file." }
        $rows = @()
        foreach ($r in @(([xml]$sheetText).worksheet.sheetData.row)) {
            if (-not $r) { continue }
            $vals = @{}; $max = -1
            foreach ($c in @($r.c)) {
                if (-not $c) { continue }
                $i = Get-ColIndex $c.GetAttribute("r")
                $t = $c.GetAttribute("t")
                $v = ""
                if ($t -eq "s") { $v = $shared[[int]$c.v] }
                elseif ($t -eq "inlineStr") { $v = [string]$c.is.InnerText }
                elseif ($c.v -ne $null) { $v = [string]$c.v }
                $vals[$i] = $v; if ($i -gt $max) { $max = $i }
            }
            $row = @(); for ($k = 0; $k -le $max; $k++) { $row += [string]$vals[$k] }
            $rows += ,$row
        }
        return ,$rows
    } finally { $zip.Dispose() }
}

# CSV / TXT (comma, semicolon or tab separated - whatever the line uses).
function Read-TextRows([string]$File) {
    $rows = @()
    foreach ($line in ([System.IO.File]::ReadAllText($File) -split "\r?\n")) {
        if (-not $line.Trim()) { continue }
        $sep = ","
        if ($line.Contains("`t")) { $sep = "`t" } elseif ($line.Contains(";") -and -not $line.Contains(",")) { $sep = ";" }
        $rows += ,@($line.Split($sep) | ForEach-Object { $_.Trim().Trim('"').Trim() })
    }
    return ,$rows
}

# Rows -> drawing items. Column with a "drawing/dwg/name/number/file" header (else the first) is the
# drawing; a "rev" column (optional) overrides the revision. A header row is detected and skipped.
function Convert-RowsToItems($Rows) {
    # Header cells are whole words like "Drawing", "Part Number", "Rev" - a name such as PART-123 is data.
    $HDR = '^(?i)\s*(drawings?|dwg|drw|names?|numbers?|files?|file ?names?|parts?|part ?(number|no\.?|#)|models?|drawing ?(number|no\.?|#))\s*$'
    $REV = '^(?i)\s*rev(ision)?s?\.?\s*$'
    $dcol = 0; $rcol = -1; $start = 0
    if ($Rows.Count -gt 0) {
        $h = @($Rows[0])
        $isHeader = $false
        for ($i = 0; $i -lt $h.Count; $i++) {
            $cell = [string]$h[$i]
            if ($cell -match $HDR) { $isHeader = $true; if ($dcol -eq 0 -and $i -ne 0 -and -not ([string]$h[0] -match $HDR)) { $dcol = $i } }
            if ($cell -match $REV) { $isHeader = $true; if ($rcol -lt 0) { $rcol = $i } }
        }
        if ($isHeader) { $start = 1 }
    }
    $items = @(); $seen = @{}; $skipped = 0
    for ($r = $start; $r -lt $Rows.Count; $r++) {
        $row = @($Rows[$r])
        $d = ""; if ($dcol -lt $row.Count) { $d = [string]$row[$dcol] }
        $d = ($d.Trim() -split '[\\/]')[-1]
        $d = $d -replace '(?i)\.drw(\.\d+)?$', ''   # .prt / .asm stay: the STEP files tab reads them
        if (-not $d) { $skipped++; continue }
        $key = $d.ToLowerInvariant()
        if ($seen.ContainsKey($key)) { $skipped++; continue }
        $seen[$key] = $true
        $rev = ""; if ($rcol -ge 0 -and $rcol -lt $row.Count) { $rev = ([string]$row[$rcol]).Trim() }
        $items += [ordered]@{ drawing = $d; rev = $rev }
    }
    return [ordered]@{ items = [object[]]$items; skipped = $skipped; hadHeader = ($start -eq 1) }
}

# ---------------------------------------------------------------------------------------

function Invoke-ReadList {
    Write-Log "ReadList: '$ListFile' -> '$Out'"
    try {
        if (-not (Test-Path -LiteralPath $ListFile)) { throw "List file not found: $ListFile" }
        $ext = [System.IO.Path]::GetExtension($ListFile).ToLowerInvariant()
        if ($ext -eq ".xls") { throw "Old .xls files can't be read - save the list as .xlsx or .csv." }
        if ($ext -eq ".xlsx" -or $ext -eq ".xlsm") { $rows = Read-XlsxRows $ListFile } else { $rows = Read-TextRows $ListFile }
        $res = Convert-RowsToItems $rows
        Write-Log "ReadList: $($res.items.Count) drawings, $($res.skipped) skipped rows"
        Write-JsData $Out ([ordered]@{ ok = $true; file = [System.IO.Path]::GetFileName($ListFile); items = $res.items; skipped = $res.skipped })
    } catch {
        Write-Log "ReadList ERROR: $($_.Exception.Message)"
        Write-JsData $Out ([ordered]@{ ok = $false; error = $_.Exception.Message })
    }
}

function Invoke-Cleanup {
    Write-Log "Cleanup"
    if ($WorkDir -and (Test-Path -LiteralPath $WorkDir)) {
        foreach ($pat in @("~rp_batch_*.js")) {
            Get-ChildItem -LiteralPath $WorkDir -Filter $pat -File -ErrorAction SilentlyContinue |
                ForEach-Object { try { Remove-Item -LiteralPath $_.FullName -Force } catch { } }
        }
    }
}

function Invoke-Open {
    $target = $WorkDir
    if ($Folder) { $f = Join-Path $WorkDir $Folder; if (Test-Path -LiteralPath $f -PathType Container) { $target = $f } }
    Write-Log "Open: $target"
    if (Test-Path -LiteralPath $target -PathType Container) { Start-Process explorer.exe -ArgumentList ('"' + $target + '"') }
}

function Invoke-Prepare {
    if ($Batch -eq "1") { Write-Log "Run started (batch). WorkDir='$WorkDir' Drawing='$Drawing'" }
    else { Write-Log "Run started. WorkDir='$WorkDir' Drawing='$Drawing'" -New }
    if (-not (Test-Path -LiteralPath $WorkDir -PathType Container)) { Write-Log "Working directory not found."; return }
    $exts = @()
    if (Test-Kind "pdf" "pdf,dxf") { $exts += "pdf" }
    if ((Test-Kind "dxf" "pdf,dxf") -and -not $DxfTag) { $exts += "dxf" }   # DXF needs a placeholder only for the recorded DXF macro
    foreach ($ext in $exts) {
        $p = Join-Path $WorkDir ($Drawing + "." + $ext)
        if (-not (Test-Path -LiteralPath $p)) {
            [System.IO.File]::WriteAllBytes($p, [byte[]]@())
            Write-Log "Placeholder created: $p"
        } else {
            Write-Log "Existing file will be overwritten: $p"
        }
    }
}

function Invoke-Finish {
    Write-Log "Finish: Package='$Package' Steps='$Steps' Failed='$Failed' Sheets=$Sheets DxfTag='$DxfTag' Start=$Start"
    if (-not (Test-Path -LiteralPath $WorkDir -PathType Container)) {
        throw "The working directory doesn't exist or isn't reachable:`n$WorkDir"
    }
    $sinceUtc = [DateTimeOffset]::FromUnixTimeMilliseconds([int64][double]$Start).UtcDateTime.AddSeconds(-15)
    $deadline = (Get-Date).AddSeconds($WaitSeconds)

    $collected = @()
    $problems  = @()

    $pdf = @(Wait-Files ($Drawing + ".pdf") $sinceUtc $deadline)
    if ($pdf.Count) { $collected += $pdf } else { $problems += "PDF - not created by Creo" }

    # DXF: exported by the page under a unique tag (already on disk), or by the recorded macro.
    # Multi-sheet export may write one file per sheet, so take every matching fresh file.
    if ($DxfTag) { $dxf = @(Wait-Files ($DxfTag + "*.dxf") $sinceUtc (Get-Date)) }
    else         { $dxf = @(Wait-Files ($Drawing + "*.dxf") $sinceUtc $deadline) }
    if ($dxf.Count) { $collected += $dxf } else { $problems += "DXF - not created by Creo" }

    foreach ($s in ($Steps -split ",")) {
        $s = $s.Trim()
        if (-not $s) { continue }
        $f = @(Wait-Files $s $sinceUtc (Get-Date))      # STEP was written before the macro started - no waiting
        if ($f.Count) { $collected += $f } else { $problems += "$($s.ToUpperInvariant()) - not found" }
    }

    foreach ($n in ($Failed -split ",")) { if ($n.Trim()) { $problems += "$($n.Trim()).STP - export failed in Creo" } }

    # A multi-sheet drawing must give a DXF with one layout per sheet (plus "Model").
    $want = [int]$Sheets
    if ($want -gt 1 -and $dxf.Count -eq 1) {
        try {
            # Each sheet is a paper-space layout named after it; "Model" and the empty default "Layout1" don't count.
            $names = [regex]::Matches([System.IO.File]::ReadAllText($dxf[0].FullName), '(?m)^AcDbLayout\r?\n\s*1\r?\n([^\r\n]+)') |
                     ForEach-Object { $_.Groups[1].Value.Trim() } | Where-Object { $_ -ne 'Model' -and $_ -ne 'Layout1' }
            $layouts = @($names).Count
            Write-Log "DXF layouts: $layouts (drawing sheets: $want)"
            if ($layouts -lt $want) { $problems += "DXF - only $([Math]::Max($layouts,1)) of $want sheets exported" }
        } catch { Write-Log "Could not count DXF sheets: $($_.Exception.Message)" }
    }

    foreach ($f in $collected) { if (-not (Test-Unlocked $f.FullName)) { $problems += "$($f.Name.ToUpperInvariant()) - still in use, copied anyway" } }
    Write-Log ("Collected: " + (($collected | ForEach-Object { $_.Name }) -join ", "))
    if ($problems.Count) { Write-Log ("Problems: " + ($problems -join " | ")) }

    if ($collected.Count -eq 0) {
        Remove-EmptyPlaceholders
        throw ("Nothing was exported, so no package was made.`n`n" + ($problems -join "`n"))
    }

    # Folder + zip in the working directory (replaced if this package was made earlier today).
    $pkgDir  = Join-Path $WorkDir $Package
    $zipPath = Join-Path $WorkDir ($Package + ".ZIP")
    if (Test-Path -LiteralPath $pkgDir) {
        try { Remove-Item -LiteralPath $pkgDir -Recurse -Force }
        catch { throw "An older package folder is open or in use - close it and try again:`n$pkgDir" }
    }
    New-Item -ItemType Directory -Path $pkgDir | Out-Null

    $names = @()
    foreach ($f in $collected) {
        $name = $f.Name
        if ($DxfTag -and $name.StartsWith($DxfTag, [System.StringComparison]::OrdinalIgnoreCase)) { $name = $Drawing + $name.Substring($DxfTag.Length) }
        $upper = $name.ToUpperInvariant()
        $dest  = Join-Path $pkgDir $upper
        try { Move-Item -LiteralPath $f.FullName -Destination $dest -Force }
        catch { Copy-Item -LiteralPath $f.FullName -Destination $dest -Force }
        $names += $upper
    }
    Remove-EmptyPlaceholders
    Remove-ExportLogs $sinceUtc

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $tmpZip = Join-Path $LogDir ("rp_" + [guid]::NewGuid().ToString("N") + ".zip")
    [System.IO.Compression.ZipFile]::CreateFromDirectory($pkgDir, $tmpZip, [System.IO.Compression.CompressionLevel]::Optimal, $false)
    if (Test-Path -LiteralPath $zipPath) {
        try { Remove-Item -LiteralPath $zipPath -Force }
        catch { Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue; throw "The existing zip is open in another program - close it and try again:`n$zipPath" }
    }
    Move-Item -LiteralPath $tmpZip -Destination $zipPath
    Write-Log "Created $zipPath"

    if ($ResultFile) {
        Write-JsData $ResultFile ([ordered]@{ ok = $true; zip = "$Package.ZIP"; files = [object[]]$names; problems = [object[]]$problems })
        return
    }

    # Compact popup:  <PACKAGE>.ZIP  /  check-mark PDF  DXF  STP x2  /  what needs checking
    $marks = @()
    foreach ($k in @("PDF", "DXF", "STP")) {
        $n = @($names | Where-Object { $_.EndsWith("." + $k) -or ($k -eq "STP" -and $_.EndsWith(".STEP")) }).Count
        $bad = @($problems | Where-Object { $_.StartsWith($k + " ") -or ($k -eq "STP" -and $_ -match '\.STP - ') }).Count
        if ($n -eq 0 -and $bad -eq 0) { continue }
        $m = $CHECK; if ($n -eq 0) { $m = $CROSS } elseif ($bad) { $m = "!" }
        $label = "$m $k"; if ($k -eq "STP" -and $n -gt 1) { $label += " $TIMES$n" }
        $marks += $label
    }
    $text = "$Package.ZIP`n`n" + ($marks -join "      ")
    $icon = $ICON_INFO
    if ($problems.Count) {
        $text += "`n`n" + (($problems | ForEach-Object { "$CROSS  $_" }) -join "`n")
        $icon = $ICON_WARN
    }
    $text += "`n`nOpen the folder?"
    if ((Show-Popup $text ($icon -bor $BTN_YESNO)) -eq $ANSWER_YES) {
        Start-Process explorer.exe -ArgumentList ('/select,"' + $zipPath + '"')
    }
}

# PDF-only / STEP-only: collect into one shared, dated folder.
function Invoke-Collect {
    Write-Log "Collect: Folder='$Folder' Kinds='$Kinds' Drawing='$Drawing' Steps='$Steps' Start=$Start"
    if (-not (Test-Path -LiteralPath $WorkDir -PathType Container)) {
        throw "The working directory doesn't exist or isn't reachable:`n$WorkDir"
    }
    if (-not $Folder) { throw "No output folder given." }
    $sinceUtc = [DateTimeOffset]::FromUnixTimeMilliseconds([int64][double]$Start).UtcDateTime.AddSeconds(-15)
    $deadline = (Get-Date).AddSeconds($WaitSeconds)
    $collected = @(); $problems = @()

    if ($Drawing -and (Test-Kind "pdf" "")) {
        $pdf = @(Wait-Files ($Drawing + ".pdf") $sinceUtc $deadline)
        if ($pdf.Count) { $collected += $pdf } else { $problems += "PDF - not created by Creo" }
    }
    foreach ($s in ($Steps -split ",")) {
        $s = $s.Trim()
        if (-not $s) { continue }
        $f = @(Wait-Files $s $sinceUtc (Get-Date))
        if ($f.Count) { $collected += $f } else { $problems += "$($s.ToUpperInvariant()) - not found" }
    }
    foreach ($n in ($Failed -split ",")) { if ($n.Trim()) { $problems += "$($n.Trim()).STP - export failed in Creo" } }

    $outDir = Join-Path $WorkDir $Folder
    if ($collected.Count -and -not (Test-Path -LiteralPath $outDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    $names = @()
    foreach ($f in $collected) {
        $n = Move-Upper $f $outDir
        if ($n) { $names += $n } else { $problems += "$($f.Name.ToUpperInvariant()) - an older copy is open in another program" }
    }
    if ($Drawing -and (Test-Kind "pdf" "")) { Remove-EmptyPlaceholders }
    Remove-ExportLogs $sinceUtc
    Write-Log ("Collected into ${outDir}: " + ($names -join ", "))
    if ($problems.Count) { Write-Log ("Problems: " + ($problems -join " | ")) }

    $res = [ordered]@{ ok = ($names.Count -gt 0); folder = $Folder; files = [object[]]$names; problems = [object[]]$problems }
    if (-not $res.ok) { $res.error = ($problems -join "; ") }
    if ($ResultFile) { Write-JsData $ResultFile $res }
}

function Get-FileVersion([string]$Path, [string]$Pattern) {
    try { $m = [regex]::Match([System.IO.File]::ReadAllText($Path), $Pattern); if ($m.Success) { return $m.Groups[1].Value } } catch { }
    return ""
}

function Invoke-Update {
    Write-Log "Update from '$Source' (offered v$Version)" -New
    $src = $Source.TrimEnd('\')
    if (-not $src) { throw "No update folder is set on this PC. Run INSTALL.cmd from the shared Release Package folder." }
    if (-not (Test-Path -LiteralPath $src -PathType Container)) { throw "The update folder can't be reached:`n$src`n`nIs the network folder reachable (VPN)? Try again later." }
    $need = @("install.ps1", "release-package.html", "table-editor.html", "release_package.ps1", "release_package_mapkey.pro", "release_package_version.js", "release_package_step.dep_step")
    foreach ($f in $need) {
        if (-not (Test-Path -LiteralPath (Join-Path $src $f))) { throw "The update folder is missing $f.`n`nIt may be in the middle of an update - try again in a few minutes." }
    }
    $root = $LogDir
    Get-ChildItem -LiteralPath $root -Directory -Filter "update_*" -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    $stage = Join-Path $root ("update_" + (Get-Date -Format "yyyyMMdd-HHmmss"))
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    foreach ($f in @(Get-ChildItem -LiteralPath $src -File)) {
        if ($f.Length -lt 20MB) { Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $stage $f.Name) -Force }
    }
    # A half-finished copy into the shared folder would mix versions - all three must agree.
    $v1 = Get-FileVersion (Join-Path $stage "release_package_version.js") 'version"?\s*:\s*"([^"]+)"'
    $v2 = Get-FileVersion (Join-Path $stage "release_package_mapkey.pro") 'BEGIN\s+v(\S+)'
    $v3 = Get-FileVersion (Join-Path $stage "release-package.html") 'const VERSION = "([^"]+)"'
    Write-Log "Staged $stage : version.js=$v1 mapkeys=$v2 page=$v3"
    $v4 = Get-FileVersion (Join-Path $stage "table-editor.html") 'const VERSION = "([^"]+)"'
    if (-not $v1 -or $v1 -ne $v2 -or $v2 -ne $v3 -or $v3 -ne $v4) {
        throw "The files in the update folder are not all the same version (page $v3, mapkeys $v2, notes $v1).`n`nIt may be in the middle of an update - try again in a few minutes."
    }
    $inst = Join-Path $stage "install.ps1"
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @("-NoProfile", "-STA", "-ExecutionPolicy", "Bypass", "-File", ('"' + $inst + '"'), "-Update", "-Source", ('"' + $src + '"'))
    Write-Log "Installer started: $inst -Update -Source $src"
}

function Invoke-SelfTest {
    Write-Log "Self-test. WorkDir='$WorkDir'" -New
    $lines = @("PowerShell started from Creo: OK  (version $($PSVersionTable.PSVersion))")
    $okAll = $true

    if ($WorkDir) {
        if (Test-Path -LiteralPath $WorkDir -PathType Container) {
            try {
                $t = Join-Path $WorkDir ("~rp_test_" + [guid]::NewGuid().ToString("N") + ".tmp")
                Set-Content -LiteralPath $t -Value "x"; Remove-Item -LiteralPath $t -Force
                $lines += "Working folder writable: OK  ($WorkDir)"
            } catch { $lines += "Working folder writable: FAILED  ($($_.Exception.Message))"; $okAll = $false }
        } else { $lines += "Working folder: NOT FOUND  ($WorkDir)"; $okAll = $false }
    }

    $tmp = Join-Path $LogDir ("selftest_" + [guid]::NewGuid().ToString("N"))
    try {
        New-Item -ItemType Directory -Path (Join-Path $tmp "PKG") -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $tmp "PKG\TEST.PDF") -Value "x"
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [System.IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $tmp "PKG"), (Join-Path $tmp "PKG.ZIP"))
        if (Test-Path -LiteralPath (Join-Path $tmp "PKG.ZIP")) { $lines += "Zip: OK" } else { $lines += "Zip: FAILED"; $okAll = $false }
    } catch { $lines += "Zip: FAILED  ($($_.Exception.Message))"; $okAll = $false }
    finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

    $lines += ""
    if ($okAll) { $lines += "Everything needed is working." } else { $lines += "Something above needs fixing before the tool will work." }
    Write-Log ($lines -join " | ")
    $icon = $ICON_INFO
    if (-not $okAll) { $icon = $ICON_WARN }
    [void](Show-Popup ($lines -join "`n") $icon)
}

# ---------------------------------------------------------------------------------------

try {
    switch ($Mode) {
        "Prepare"  { Invoke-Prepare }
        "Finish"   { Invoke-Finish }
        "SelfTest" { Invoke-SelfTest }
        "ReadList" { Invoke-ReadList }
        "Collect"  { Invoke-Collect }
        "Cleanup"  { Invoke-Cleanup }
        "Notify"   { Invoke-Cleanup }
        "Open"     { Invoke-Open }
        "Update"   { Invoke-Update }
        default    { throw "Unknown mode '$Mode'." }
    }
}
catch {
    $msg = $_.Exception.Message
    Write-Log "ERROR: $msg"
    if ($ResultFile) {
        try { Write-JsData $ResultFile ([ordered]@{ ok = $false; error = $msg }) } catch { Write-Log "Could not write result: $($_.Exception.Message)" }
    }
    elseif ($Mode -eq "Update") {
        [void](Show-Popup ("$CROSS  Release Package wasn't updated.`n`n$msg") $ICON_ERROR)
    }
    elseif ($Mode -eq "Finish" -or $Mode -eq "SelfTest") {
        [void](Show-Popup ("$CROSS  The release package was NOT created.`n`n$msg`n`nLog: $LogFile") $ICON_ERROR)
    }
}
