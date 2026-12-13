# Release Package - installer.
#
#   1. Copies release-package.html, release_package.ps1 and the solids-only
#      STEP profile release_package_step.dep_step (v1.14.0) into every Creo installation's Creo.js
#      web folder (...\PTC\Creo *\Common Files\apps\creojs\creojsweb, next to creojs.js).
#      Program Files needs administrator rights, so Windows asks once (UAC) - only for this copy.
#   2. Adds the Release Package mapkeys to the config.pro you choose, between two marker lines:
#         ! >>>>> RELEASE-PACKAGE-MAPKEYS BEGIN v<version> >>>>> ...
#         ! <<<<< RELEASE-PACKAGE-MAPKEYS END <<<<<
#      - A backup (config.pro.bak-ReleasePackage-<date>-<time>) is saved next to it first.
#      - Everything outside the markers is kept byte-for-byte (encoding and line endings included).
#      - Running this or any later installer again replaces only the marked block.
#      - Release Package mapkeys pasted by hand before markers existed (rpk / rpb / rps / rpp / rpx with the
#        Release Package labels) are removed, so they can't sit in the file as stale duplicates.
#      - The mapkey URLs are pointed at the Creo folder the tool was copied into.
#   3. Remembers where updates come from (release_package_settings.js next to the page): the folder INSTALL.cmd
#      was started from when that is a shared folder (network, or synced by OneDrive / SharePoint), else the
#      first folder in update_source.txt that exists on this PC. The page checks that folder
#      each time it opens and offers newer versions; "Update now" runs this installer again with -Update.
#      The config.pro chosen here is remembered per user (%LOCALAPPDATA%\ReleasePackage\install.json), so an
#      update asks nothing but the Windows administrator prompt.
#
# Start it with INSTALL.cmd. Keep this file plain ASCII.

param(
    [switch]$CopyOnly,          # internal: the elevated copy step
    [string]$ResultFile = "",   # internal: where the elevated step reports back
    [switch]$Update,            # started by the page's "Update now": reuse the remembered config.pro, short summary
    [string]$Source = "",       # update folder to remember (given by -Update; otherwise found as described above)
    [switch]$KeysOnly,          # started by the page's shortcut Save (v1.11.0): rename mapkeys in config.pro, nothing else
    [string]$Keys = "",         # KeysOnly: tab=name pairs, e.g. "tbl=te,all=rpa"
    [string]$ToolDir = "",      # KeysOnly: the Creo.js folder this script sits in (the page passes it)
    [string]$Token = ""         # KeysOnly: key of the answer in -ResultFile
)

$ErrorActionPreference = "Stop"
if ($ToolDir -and [System.IO.Path]::DirectorySeparatorChar -eq '\') { $ToolDir = $ToolDir -replace '/', '\' }
if ($ResultFile -and [System.IO.Path]::DirectorySeparatorChar -eq '\') { $ResultFile = $ResultFile -replace '/', '\' }
if ($PSCommandPath) { $here = Split-Path -Parent $PSCommandPath } else { $here = $ToolDir }   # -KeysOnly runs as a script block
$SETTINGS_JS = "release_package_settings.js"            # written by this installer: update folder + version
$files  = @("release-package.html", "table-editor.html", "release_package.ps1", "release_package_step.dep_step", "install.ps1", "release_package_mapkey.pro", $SETTINGS_JS)
$PACKAGE_FILES = @("INSTALL.cmd", "install.ps1", "release-package.html", "table-editor.html", "release_package.ps1",
                   "release_package_mapkey.pro", "release_package_version.js", "release_package_batch_template.csv", "SETUP.md", "update_source.txt", "release_package_step.dep_step")
$UserDir      = Join-Path $env:LOCALAPPDATA "ReleasePackage"
$UserSettings = Join-Path $UserDir "install.json"
$proSrc = Join-Path $here "release_package_mapkey.pro"
$Title  = "Release Package - install"

$BEGIN_RX = '^\s*!.*RELEASE-PACKAGE-MAPKEYS\s+BEGIN'
$END_RX   = '^\s*!.*RELEASE-PACKAGE-MAPKEYS\s+END'
$OUR_KEYS = @("rpa", "rpk", "rpb", "rps", "rpt", "rpp", "rpx")
# A hand-pasted mapkey is ours if it carries one of these (anything else with the same key is the user's own).
$OURS_RX  = '(?i)release-package\.html|table-editor\.html|@MAPKEY_NAMERelease Package|@MAPKEY_NAMETable Editor|@MAPKEY_LABEL(Release Package|RP: PDF|RP: DXF|Table Editor)'
$Latin1   = [System.Text.Encoding]::GetEncoding(28591)   # 1 byte = 1 char: any file round-trips unchanged

# Shortcuts (v1.11.0): page tab -> default mapkey. A user's own names (set on the page) are kept in keys.json and replace
# the default names in the block this installer writes, so updates keep them. rpp / rpx (exports) keep their names.
$KEY_DEFAULTS = [ordered]@{ all = "rpa"; single = "rpk"; batch = "rpb"; step = "rps"; tbl = "rpt" }
$KEY_FIXED    = @("rpp", "rpx")
$KeysFile     = Join-Path $UserDir "keys.json"
$KeysJs       = Join-Path $UserDir "release_package_keys.js"    # read by the page
$KeysLive     = Join-Path $UserDir "release_package_keys.pro"   # the block alone; the page's "Load now" loads it into Creo

# Comment lines shipped above the mapkeys in v1.0 - v1.4.1 (before markers). Removed only when they sit
# directly above a removed hand-pasted Release Package mapkey.
$LEGACY_HEADER = @(
    '! ---- Release Package (paste into config.pro, then restart Creo or load config.pro) ----',
    '! Opens release-package.html in Creo''s browser; ?run=1 makes it start automatically.',
    '! Built from the "exp" mapkey you recorded, with the typed URL reduced to its final value.',
    '! If your Creo install path differs, change the URL in BOTH the Input and Update lines.',
    '! ============================================================================',
    '! Release Package v1.3 - mapkeys (paste at the END of config.pro, then restart Creo)',
    '! rpk  Release Package     Opens release-package.html in Creo''s browser; ?run=1 starts it.',
    '!                          This is the one to put on the Quick Access Toolbar.',
    '!                          If Creo is installed elsewhere, change the URL in the Input AND Update lines.',
    '! rpp  RP: PDF (all sheets) The PDF export the page uses: Save As PDF, current folder, overwrite OK,',
    '!                          all sheets, monochrome, stroke all fonts, no viewer. Same as File > Save As > PDF.',
    '! rpx  RP: DXF (all sheets) The DXF export the page uses: File > Save As > DXF with its manual',
    '!                          pause replaced by current folder + OK + overwrite OK.',
    '! The page carries its own copies of rpp/rpx (it does not call these by name). Keep them identical:',
    '! if you change export settings here, paste the same steps into release-package.html.',
    '! Note: no "!" comment lines may appear INSIDE a mapkey - they end it (see the zd mapkey problem).',
    '! Release Package v1.4 - mapkeys (paste at the END of config.pro, then restart Creo)',
    '! rpk  Release Package          Opens release-package.html for the ACTIVE drawing (?run=1 starts it).',
    '! rpb  Release Package (Batch)  Opens the page in batch mode (?batch=1): Creo''s file dialog opens',
    '!                               for a CSV / XLSX list of drawings, one package per drawing.',
    '!                               Put rpk and rpb on the Quick Access Toolbar.',
    '!                               If Creo is installed elsewhere, change the URL in the Input AND Update lines.',
    '! rpp  RP: PDF (all sheets)     The PDF export the page uses (File > Save As > PDF).',
    '! rpx  RP: DXF (all sheets)     The DXF export the page uses (File > Save As > DXF, without the pause).',
    '! Note: no "!" comment lines may appear INSIDE a mapkey - they end it.'
)

$I_ERR = 0x10; $I_Q = 0x20; $I_WARN = 0x30; $I_INFO = 0x40; $B_YESNO = 4; $B_YESNOCANCEL = 3

function Ask([string]$Text, [int]$Flags) {
    try { return (New-Object -ComObject WScript.Shell).Popup($Text, 0, $Title, ($Flags -bor 0x40000)) }
    catch { Write-Host $Text; return 1 }
}

# ------------------------------------------------------------------------------------------------
# Tool files
# ------------------------------------------------------------------------------------------------

function Get-Targets {
    $roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramW6432) | Where-Object { $_ } | Select-Object -Unique |
             ForEach-Object { Join-Path $_ "PTC" } | Where-Object { Test-Path -LiteralPath $_ }
    $out = @()
    foreach ($r in $roots) {
        foreach ($d in @(Get-ChildItem -LiteralPath $r -Directory -Filter "Creo *" -ErrorAction SilentlyContinue)) {
            $web = [System.IO.Path]::Combine($d.FullName, "Common Files", "apps", "creojs", "creojsweb")
            if (-not (Test-Path -LiteralPath (Join-Path $web "creojs.js"))) { continue }
            $ver = [version]"0.0"
            $m = [regex]::Match($d.Name, '(\d+(\.\d+){1,3})')
            if ($m.Success) { try { $ver = [version]$m.Groups[1].Value } catch { } }
            $out += [pscustomobject]@{ Folder = $web; Name = $d.Name; Version = $ver }
        }
    }
    return @($out | Sort-Object Version -Descending)
}

function Test-UpToDate($Targets) {
    foreach ($t in $Targets) {
        foreach ($f in $files) {
            $dst = Join-Path $t.Folder $f
            if (-not (Test-Path -LiteralPath $dst)) { return $false }
            if ((Get-FileHash -LiteralPath $dst).Hash -ne (Get-FileHash -LiteralPath (Join-Path $here $f)).Hash) { return $false }
        }
    }
    return $true
}

function Copy-ToolFiles($Targets) {
    foreach ($t in $Targets) {
        foreach ($f in $files) {
            $dst = Join-Path $t.Folder $f
            Copy-Item -LiteralPath (Join-Path $here $f) -Destination $dst -Force
            try { Unblock-File -LiteralPath $dst } catch { }
        }
    }
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Copies the tool files. Only this step runs elevated, so the config.pro step below runs as the real user.
function Install-Files($Targets) {
    if (Test-UpToDate $Targets) { return "already up to date" }
    if (Test-Admin) { Copy-ToolFiles $Targets; return "copied" }
    $res = Join-Path $env:TEMP ("rp_install_" + [guid]::NewGuid().ToString("N") + ".txt")
    $argLine = '-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $here "install.ps1") + '" -CopyOnly -ResultFile "' + $res + '"'
    try { $p = Start-Process powershell -Verb RunAs -ArgumentList $argLine -WindowStyle Hidden -Wait -PassThru }
    catch {
        $again = "Run INSTALL.cmd again"; if ($Update) { $again = "Press Update now again" }
        throw "Administrator approval was not given, so the tool could not be copied into Program Files.`n`nNothing was changed. $again and choose Yes when Windows asks."
    }
    $detail = ""
    if (Test-Path -LiteralPath $res) { $detail = [System.IO.File]::ReadAllText($res); Remove-Item -LiteralPath $res -Force -ErrorAction SilentlyContinue }
    if ($p.ExitCode -ne 0) { throw "Copying into Program Files failed:`n$detail`n`nNothing else was changed." }
    if (-not (Test-UpToDate $Targets)) { throw "Copying into Program Files did not complete (the files there don't match the package).`n$detail" }
    return "copied"
}

# ------------------------------------------------------------------------------------------------
# config.pro
# ------------------------------------------------------------------------------------------------

function Get-PackageVersion {
    foreach ($l in [System.IO.File]::ReadAllLines($proSrc)) {
        if ($l -match $BEGIN_RX) { $m = [regex]::Match($l, 'BEGIN\s+v(\S+)'); if ($m.Success) { return $m.Groups[1].Value } }
    }
    throw "release_package_mapkey.pro has no BEGIN line - the package is damaged."
}

# file:///C:/Program%20Files/PTC/Creo%2010.0.8.0/Common%20Files/apps/creojs/creojsweb/release-package.html
function Get-PageUrl([string]$Folder) {
    $parts = $Folder.TrimEnd('\') -split '\\'
    $enc = @($parts[0])
    for ($i = 1; $i -lt $parts.Count; $i++) { $enc += [Uri]::EscapeDataString($parts[$i]) }
    return "file:///" + ($enc -join "/") + "/release-package.html"
}

# The BEGIN..END lines of release_package_mapkey.pro, with the URLs pointed at $Url.
function Get-NewBlock([string]$Url, $KeySet = $null) {
    if (-not $KeySet) { $KeySet = Read-Keys }
    $ren = @{}
    foreach ($t in $KEY_DEFAULTS.Keys) { if ($KeySet[$t] -cne $KEY_DEFAULTS[$t]) { $ren[$KEY_DEFAULTS[$t]] = [string]$KeySet[$t] } }
    $lines = [System.IO.File]::ReadAllLines($proSrc)
    $b = -1; $e = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($b -lt 0) { if ($lines[$i] -match $BEGIN_RX) { $b = $i } }
        elseif ($lines[$i] -match $END_RX) { $e = $i; break }
    }
    if ($b -lt 0 -or $e -lt 0) { throw "release_package_mapkey.pro is missing its BEGIN or END line - the package is damaged." }
    $safe = $Url.Substring(0, $Url.LastIndexOf('/') + 1).Replace('$', '$$') + '$1.html'   # same folder, the page each mapkey opens
    $out = @()
    for ($i = $b; $i -le $e; $i++) {
        $l = [regex]::Replace($lines[$i], 'file:///[^`]*?/(release-package|table-editor)\.html', $safe)
        $m = [regex]::Match($l, '^mapkey (\S+) ')
        if ($m.Success -and $ren.ContainsKey($m.Groups[1].Value)) { $l = "mapkey " + $ren[$m.Groups[1].Value] + $l.Substring($m.Groups[1].Index + $m.Groups[1].Length) }
        $out += $l
        if ($i -eq $b -and $ren.Count) {
            $out += "! Your own shortcuts (changed on the Release Package page): " + ((@($ren.Keys) | Sort-Object | ForEach-Object { "$_ -> " + $ren[$_] }) -join ", ")
        }
    }
    return ,$out
}

# This user's shortcuts: the defaults, with the names saved on the page (keys.json) where they are valid.
function Read-Keys {
    $k = [ordered]@{}
    foreach ($t in $KEY_DEFAULTS.Keys) { $k[$t] = $KEY_DEFAULTS[$t] }
    try {
        if (Test-Path -LiteralPath $KeysFile) {
            $j = [System.IO.File]::ReadAllText($KeysFile) | ConvertFrom-Json
            foreach ($t in $KEY_DEFAULTS.Keys) { $v = [string]$j.$t; if ($v -cmatch '^[A-Za-z0-9]{1,8}$') { $k[$t] = $v } }
        }
    } catch { }
    if (Test-KeySet $k) { foreach ($t in $KEY_DEFAULTS.Keys) { $k[$t] = $KEY_DEFAULTS[$t] } }   # a broken file = defaults
    return $k
}

# "" = the names can all be used together; else why not. Creo can't tell apart two mapkeys where one starts with the other.
function Test-KeySet($k) {
    foreach ($t in $KEY_DEFAULTS.Keys) { if ([string]$k[$t] -cnotmatch '^[A-Za-z0-9]{1,8}$') { return "'" + $k[$t] + "' can't be a shortcut: use 1 to 8 letters or digits." } }
    $names = @(@($KEY_DEFAULTS.Keys | ForEach-Object { [string]$k[$_] }) + $KEY_FIXED)
    for ($i = 0; $i -lt $names.Count; $i++) {
        for ($j = $i + 1; $j -lt $names.Count; $j++) {
            $a = $names[$i]; $c = $names[$j]
            if ($a -ceq $c) { return "$a is used for two things." }
            if ($a.StartsWith($c, [System.StringComparison]::Ordinal) -or $c.StartsWith($a, [System.StringComparison]::Ordinal)) { return "$a and $c start the same way, so Creo couldn't tell them apart." }
        }
    }
    return ""
}

function Save-Keys($k) {
    if (-not (Test-Path -LiteralPath $UserDir)) { New-Item -ItemType Directory -Path $UserDir -Force | Out-Null }
    $o = [ordered]@{}; foreach ($t in $KEY_DEFAULTS.Keys) { $o[$t] = [string]$k[$t] }
    [System.IO.File]::WriteAllText($KeysFile, (ConvertTo-Json -InputObject $o), (New-Object System.Text.UTF8Encoding($false)))
}

# What the page shows (release_package_keys.js) and what its "Load now" loads into Creo (release_package_keys.pro).
function Write-KeysFiles($k, [string]$Cfg, [string[]]$Block) {
    try {
        if (-not (Test-Path -LiteralPath $UserDir)) { New-Item -ItemType Directory -Path $UserDir -Force | Out-Null }
        $o = [ordered]@{ keys = [ordered]@{}; configPro = $Cfg; liveFile = $KeysLive }
        foreach ($t in $KEY_DEFAULTS.Keys) { $o.keys[$t] = [string]$k[$t] }
        $js = "window.__rp = window.__rp || {}; window.__rp['keys'] = " + (ConvertTo-Json -InputObject $o -Compress -Depth 4) + ";"
        [System.IO.File]::WriteAllText($KeysJs, $js, (New-Object System.Text.UTF8Encoding($false)))
        [System.IO.File]::WriteAllBytes($KeysLive, $Latin1.GetBytes(($Block -join "`r`n") + "`r`n"))
    } catch { }
}

# Names of the mapkeys in config.pro OUTSIDE the Release Package block (the user's own).
function Get-OwnMapkeys([string]$Path) {
    $out = @(); $inside = $false
    foreach ($l in [System.IO.File]::ReadAllLines($Path, $Latin1)) {
        if ($l -match $BEGIN_RX) { $inside = $true; continue }
        if ($l -match $END_RX) { $inside = $false; continue }
        if ($inside) { continue }
        $m = [regex]::Match($l, '^\s*mapkey\s+(\S+)')
        if ($m.Success) { $out += $m.Groups[1].Value }
    }
    return ,$out
}

# Lines with their own line ending, so untouched lines are written back exactly as they were.
function Split-Lines([string]$Text) {
    $list = New-Object System.Collections.ArrayList
    $pos = 0
    while ($pos -lt $Text.Length) {
        $nl = $Text.IndexOf([char]10, $pos)
        if ($nl -lt 0) { [void]$list.Add([pscustomobject]@{ T = $Text.Substring($pos); E = "" }); break }
        $end = $nl; $term = "`n"
        if ($end -gt $pos -and $Text[$end - 1] -eq [char]13) { $end--; $term = "`r`n" }
        [void]$list.Add([pscustomobject]@{ T = $Text.Substring($pos, $end - $pos); E = $term })
        $pos = $nl + 1
    }
    return ,$list
}

function Update-ConfigPro([string]$Path, [string[]]$Block, [string]$Version) {
    $res = [pscustomobject]@{ Action = ""; Removed = 0; Backup = ""; Foreign = ""; MapkeysChanged = $true }
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -gt 20MB) { throw "$Path is too large to be a config.pro. Nothing was changed." }
    if ([Array]::IndexOf($bytes, [byte]0) -ge 0) { throw "$Path is not a text file. Nothing was changed." }
    $text = $Latin1.GetString($bytes)
    $L = Split-Lines $text
    $nl = "`r`n"
    if ($text.Length -gt 0 -and -not $text.Contains("`r`n")) { $nl = "`n" }

    # 1. Existing marked block(s). Any mismatch = stop without touching the file.
    $blocks = @(); $open = -1
    $fix = "`n`nNothing was changed. Fix the marker lines by hand (or restore a config.pro.bak-ReleasePackage-* backup), then run INSTALL.cmd again."
    for ($i = 0; $i -lt $L.Count; $i++) {
        $t = $L[$i].T
        if ($t -match $BEGIN_RX) {
            if ($open -ge 0) { throw "config.pro has two Release Package BEGIN lines with no END between them (lines $($open + 1) and $($i + 1)).$fix" }
            $open = $i
        } elseif ($t -match $END_RX) {
            if ($open -lt 0) { throw "config.pro has a Release Package END line without a BEGIN line (line $($i + 1)).$fix" }
            $blocks += ,@($open, $i); $open = -1
        }
    }
    if ($open -ge 0) { throw "config.pro has a Release Package BEGIN line without an END line (line $($open + 1)).$fix" }
    $inBlock = New-Object bool[] ($L.Count + 1)
    foreach ($bk in $blocks) { for ($k = $bk[0]; $k -le $bk[1]; $k++) { $inBlock[$k] = $true } }
    $oldVersion = ""
    if ($blocks.Count) { $m = [regex]::Match($L[$blocks[0][0]].T, 'BEGIN\s+v(\S+)'); if ($m.Success) { $oldVersion = $m.Groups[1].Value } }

    # 2. Mapkeys outside the block that use our keys: ours (hand-pasted earlier) are removed, others are the user's.
    $drop = New-Object bool[] ($L.Count + 1)
    $foreign = @()
    $i = 0
    while ($i -lt $L.Count) {
        $m = $null
        if (-not $inBlock[$i]) { $m = [regex]::Match($L[$i].T, '^\s*mapkey\s+(\S+)') }
        if (-not $m -or -not $m.Success) { $i++; continue }
        $start = $i; $end = $i
        while ($L[$end].T.TrimEnd().EndsWith("\") -and ($end + 1) -lt $L.Count -and -not $inBlock[$end + 1] -and $L[$end + 1].T -match '^\s*mapkey\(continued\)') { $end++ }
        $key = $m.Groups[1].Value
        if ($OUR_KEYS -ccontains $key) {
            $def = (@($start..$end) | ForEach-Object { $L[$_].T }) -join "`n"
            if ($def -match $OURS_RX) {
                for ($k = $start; $k -le $end; $k++) { $drop[$k] = $true }
                $res.Removed++
                $h = $start - 1
                while ($h -ge 0 -and -not $inBlock[$h] -and -not $drop[$h] -and ($LEGACY_HEADER -ccontains $L[$h].T.TrimEnd())) { $drop[$h] = $true; $h-- }
            } else { $foreign += $key }
        }
        $i = $end + 1
    }
    $foreign = @($foreign | Select-Object -Unique)
    if ($foreign.Count) {
        $names = $foreign -join ", "
        $a = Ask ("Your config.pro already has its own mapkey named:  $names`n`nIt is not a Release Package mapkey. Two mapkeys with the same name can't both work - Creo uses the one that comes last in the file, which will be the Release Package one. Your lines are kept in the file either way.`n`nYes = add the Release Package mapkeys anyway`nNo = leave config.pro unchanged") ($I_WARN -bor $B_YESNO)
        if ($a -ne 6) { $res.Action = "skipped - config.pro left unchanged (your own mapkey $names)"; return $res }
        $res.Foreign = $names
    }

    # 3. New text: the block replaces the first marked block in place, otherwise it goes at the end.
    $blockText = ($Block -join $nl) + $nl
    $sb = New-Object System.Text.StringBuilder
    $written = $false
    for ($i = 0; $i -lt $L.Count; $i++) {
        if ($inBlock[$i]) {
            if (-not $written -and $L[$i].T -match $BEGIN_RX) { [void]$sb.Append($blockText); $written = $true }
            continue
        }
        if ($drop[$i]) { continue }
        [void]$sb.Append($L[$i].T).Append($L[$i].E)
    }
    if (-not $written) {
        $cur = $sb.ToString()
        if ($cur.Length -gt 0) {
            if (-not $cur.EndsWith("`n")) { [void]$sb.Append($nl); $cur += $nl }
            if ($cur -notmatch '(\r?\n)[ \t]*\r?\n$') { [void]$sb.Append($nl) }      # one blank line before the block
        }
        [void]$sb.Append($blockText)
    }
    $newText = $sb.ToString()

    # Do the mapkeys themselves differ (not just the version on the BEGIN line)? Then Creo needs a restart.
    if ($blocks.Count -eq 1 -and $res.Removed -eq 0) {
        $old = @(($blocks[0][0] + 1)..$blocks[0][1] | ForEach-Object { $L[$_].T.TrimEnd() }) -join "`n"
        $new = @($Block | Select-Object -Skip 1 | ForEach-Object { $_.TrimEnd() }) -join "`n"
        $res.MapkeysChanged = -not ($old -ceq $new)
    }
    if ($blocks.Count -eq 0) { $res.Action = "added" }
    elseif ($oldVersion -and $oldVersion -ne $Version) { $res.Action = "updated from v$oldVersion to v$Version" }
    else { $res.Action = "updated" }
    if ($newText -ceq $text) { $res.Action = "already up to date"; return $res }

    # 4. Can it be written at all? (read-only, locked, needs admin) - checked before anything is touched.
    try { $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::Read); $fs.Close() }
    catch { throw "config.pro can't be changed:`n$($_.Exception.Message)`n`nIt may be read-only, open in another program, or in a folder that needs administrator rights. Nothing was changed." }

    # 5. Backup (never overwrites an earlier one), write, read back. Any failure leaves the original in place.
    $base = $Path + ".bak-ReleasePackage-" + (Get-Date -Format "yyyyMMdd-HHmmss")
    $backup = $base; $n = 1
    while (Test-Path -LiteralPath $backup) { $n++; $backup = "$base-$n" }
    try { [System.IO.File]::Copy($Path, $backup, $false) }
    catch { throw "Couldn't save a backup next to config.pro:`n$($_.Exception.Message)`n`nNothing was changed. Is the folder read-only?" }
    $newBytes = $Latin1.GetBytes($newText)
    $err = ""
    try { [System.IO.File]::WriteAllBytes($Path, $newBytes) } catch { $err = $_.Exception.Message }
    $check = $null
    try { $check = $Latin1.GetString([System.IO.File]::ReadAllBytes($Path)) } catch { }
    if (-not $err -and $check -ceq $newText) {
        $res.Backup = $backup
        # Keep the 5 newest Release Package backups of this file (updates would otherwise pile them up).
        try {
            Get-ChildItem -LiteralPath ([System.IO.Path]::GetDirectoryName($Path)) -File -Filter ([System.IO.Path]::GetFileName($Path) + ".bak-ReleasePackage-*") |
                Sort-Object LastWriteTime -Descending | Select-Object -Skip 5 | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
        } catch { }
        return $res
    }
    # Something went wrong: make sure the original is what's on disk.
    if ($check -ceq $text) {
        Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue
        throw "Couldn't save config.pro ($err).`n`nNothing was changed."
    }
    try {
        [System.IO.File]::Copy($backup, $Path, $true)
        if ($Latin1.GetString([System.IO.File]::ReadAllBytes($Path)) -ceq $text) { throw "Couldn't save config.pro correctly ($err), so the original was put back. Nothing was changed." }
    } catch { if ($_.Exception.Message -like "Couldn't save config.pro correctly*") { throw } }
    throw "Couldn't save config.pro ($err), and putting the original back failed too.`n`nRestore it by copying this backup over config.pro:`n$backup"
}

# Where Creo probably loads config.pro from: Creo shortcuts' "Start in" folders, HOME, Documents.
function Get-ConfigCandidates {
    $dirs = @()
    if ($env:HOME) { $dirs += $env:HOME }
    if ($env:PUBLIC) { $dirs += (Join-Path $env:PUBLIC "Documents") }
    if ($env:USERPROFILE) { $dirs += $env:USERPROFILE }
    try { $dirs += [Environment]::GetFolderPath("MyDocuments") } catch { }
    $lnkRoots = @()
    if ($env:ProgramData) { $lnkRoots += (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs") }
    if ($env:APPDATA) { $lnkRoots += (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs") }
    try { $lnkRoots += [Environment]::GetFolderPath("Desktop") } catch { }
    if ($env:PUBLIC) { $lnkRoots += (Join-Path $env:PUBLIC "Desktop") }
    try {
        $sh = New-Object -ComObject WScript.Shell
        foreach ($r in $lnkRoots) {
            if (-not $r -or -not (Test-Path -LiteralPath $r)) { continue }
            foreach ($l in @(Get-ChildItem -LiteralPath $r -Filter "*.lnk" -Recurse -ErrorAction SilentlyContinue)) {
                try {
                    $s = $sh.CreateShortcut($l.FullName)
                    if ($s.WorkingDirectory -and ($s.TargetPath -match '(?i)parametric\.(exe|bat)$|\\PTC\\|creo')) { $dirs += [Environment]::ExpandEnvironmentVariables($s.WorkingDirectory) }
                } catch { }
            }
        }
    } catch { }
    $seen = @{}; $out = @()
    foreach ($d in $dirs) {
        if (-not $d) { continue }
        try {
            $p = Join-Path $d "config.pro"
            if (Test-Path -LiteralPath $p -PathType Leaf) {
                $it = Get-Item -LiteralPath $p
                $k = $it.FullName.ToLowerInvariant()
                if (-not $seen.ContainsKey($k)) { $seen[$k] = $true; $out += $it }
            }
        } catch { }
    }
    return @($out | Sort-Object LastWriteTime -Descending)
}

function Select-ConfigPro {
    $cands = @(Get-ConfigCandidates)
    $init = ""
    if ($cands.Count -ge 1) {
        $c = $cands[0]
        $more = ""
        if ($cands.Count -gt 1) { $more = "`n`n(" + ($cands.Count - 1) + " other config.pro found on this PC - choose No to pick a different one.)" }
        $a = Ask ("Add the Release Package mapkeys to this config.pro?`n`n  " + $c.FullName + "`n  (last changed " + $c.LastWriteTime.ToString("yyyy-MM-dd HH:mm") + ")" + $more +
                  "`n`nA backup is saved next to it first, and nothing else in the file changes.`n`nYes = use this file`nNo = choose another file`nCancel = skip the mapkeys") ($I_Q -bor $B_YESNOCANCEL)
        if ($a -eq 6) { return $c.FullName }
        if ($a -eq 2) { return $null }
        $init = $c.DirectoryName
    } else {
        [void](Ask "Next, choose the config.pro that Creo loads at start-up (usually in Creo's start-in folder, for example C:\Users\Public\Documents).`n`nA backup is saved next to it first, and nothing else in the file changes." $I_INFO)
        if ($env:PUBLIC) { $init = Join-Path $env:PUBLIC "Documents" }
    }
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Choose your config.pro (Release Package adds its mapkeys to it)"
    $dlg.Filter = "Creo config.pro|config.pro|Creo .pro files (*.pro)|*.pro|All files (*.*)|*.*"
    $dlg.FileName = "config.pro"
    if ($init -and (Test-Path -LiteralPath $init)) { $dlg.InitialDirectory = $init }
    $dlg.CheckFileExists = $true
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    try {
        if ($dlg.ShowDialog($owner) -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
        $path = $dlg.FileName
    } finally { $owner.Dispose() }
    if ([System.IO.Path]::GetFileName($path) -ne "config.pro") {
        $a = Ask ("The file you chose is not named config.pro:`n`n  $path`n`nCreo only loads mapkeys from config.pro at start-up. Use this file anyway?") ($I_WARN -bor $B_YESNO)
        if ($a -ne 6) { return $null }
    }
    return $path
}

# ------------------------------------------------------------------------------------------------
# Updates
# ------------------------------------------------------------------------------------------------

function Test-NetworkPath([string]$Path) {
    if ($Path.StartsWith("\\")) { return $true }
    try { return ([System.IO.DriveInfo]([System.IO.Path]::GetPathRoot($Path))).DriveType -eq [System.IO.DriveType]::Network } catch { return $false }
}

# Folders OneDrive keeps in sync on this PC: the OneDrive folders (shortcuts to folders shared with you
# appear inside them) and SharePoint / OneDrive libraries synced on their own.
function Get-SyncRoots {
    $roots = @($env:OneDriveCommercial, $env:OneDrive, $env:OneDriveConsumer)
    try {
        foreach ($k in @(Get-ChildItem -Path "HKCU:\Software\SyncEngines\Providers\OneDrive" -ErrorAction Stop)) {
            try { $roots += [string](Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction Stop).MountPoint } catch { }
        }
    } catch { }
    return @($roots | Where-Object { $_ } | ForEach-Object { $_.TrimEnd("\") } | Select-Object -Unique)
}

# A folder everyone can see: on the network, or inside a OneDrive / SharePoint synced folder.
function Test-SharedPath([string]$Path) {
    if (Test-NetworkPath $Path) { return $true }
    $p = ($Path -replace '\\', '/').TrimEnd('/') + '/'
    foreach ($r in (Get-SyncRoots)) {
        if ($p.StartsWith((($r -replace '\\', '/').TrimEnd('/') + '/'), [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Read-UserSettings {
    try { if (Test-Path -LiteralPath $UserSettings) { return ([System.IO.File]::ReadAllText($UserSettings) | ConvertFrom-Json) } } catch { }
    return $null
}

function Save-UserSettings([string]$ConfigPro, [string]$Src, [string]$Version) {
    try {
        if (-not (Test-Path -LiteralPath $UserDir)) { New-Item -ItemType Directory -Path $UserDir -Force | Out-Null }
        $o = [ordered]@{ configPro = $ConfigPro; updateSource = $Src; version = $Version; installed = (Get-Date -Format "yyyy-MM-dd HH:mm") }
        [System.IO.File]::WriteAllText($UserSettings, (ConvertTo-Json -InputObject $o), (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

# Mapped drive letters (Z:\...) are not visible to the elevated copy step, so a mapped folder is stored as its UNC path.
function Get-UncPath([string]$Path) {
    try {
        $root = [System.IO.Path]::GetPathRoot($Path).TrimEnd("\")
        if ($root -match '^[A-Za-z]:$') {
            $d = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='" + $root + "'") -ErrorAction Stop
            if ($d -and $d.ProviderName) { return $d.ProviderName.TrimEnd("\") + $Path.Substring($root.Length) }
        }
    } catch { }
    return $Path
}

# Where this PC looks for updates: -Source, else the shared folder this was started from, else the first
# folder in update_source.txt that exists here (%VARIABLES% allowed), else whatever this user had before.
# "" = no update checks.
function Resolve-UpdateSource([string]$Dir) {
    $src = ""
    if ($Source) { $src = $Source }
    elseif (Test-SharedPath $Dir) { $src = $Dir }
    else {
        $f = Join-Path $Dir "update_source.txt"
        if (Test-Path -LiteralPath $f) {
            foreach ($l in [System.IO.File]::ReadAllLines($f)) {
                $t = $l.Trim().Trim('"')
                if (-not $t -or $t.StartsWith("#")) { continue }
                $t = [Environment]::ExpandEnvironmentVariables($t)
                if (Test-Path -LiteralPath $t -PathType Container) { $src = $t; break }
            }
        }
        if (-not $src) { $prev = Read-UserSettings; if ($prev -and $prev.updateSource) { $src = [string]$prev.updateSource } }
    }
    $src = $src.Trim().TrimEnd("\").TrimEnd("/")
    if ($src -and -not $src.StartsWith("\\")) { $src = Get-UncPath $src }
    return $src
}

# Copies the package to a local folder (the elevated step can't always read network folders) and writes the
# settings file the page reads. Returns the local folder.
function New-Stage([string]$From, [string]$Src, [string]$Version) {
    $root = Join-Path $env:TEMP "ReleasePackage"
    Get-ChildItem -LiteralPath $root -Directory -Filter "install_*" -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    $stage = Join-Path $root ("install_" + (Get-Date -Format "yyyyMMdd-HHmmss") + "_" + [guid]::NewGuid().ToString("N").Substring(0, 6))
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    foreach ($f in $PACKAGE_FILES) {
        $p = Join-Path $From $f
        if (Test-Path -LiteralPath $p) { Copy-Item -LiteralPath $p -Destination (Join-Path $stage $f) -Force }
    }
    # dataDir: this user's folder where release_package.ps1 leaves answers for the page
    $o = [ordered]@{ version = $Version; updateSource = $Src; dataDir = $UserDir }
    $js = "// Written by the Release Package installer: this PC's version and where it looks for updates.`r`n" +
          "window.RP_SETTINGS = " + (ConvertTo-Json -InputObject $o -Compress) + ";`r`n" +
          "window.__rp = window.__rp || {}; window.__rp['settings'] = window.RP_SETTINGS;`r`n"
    [System.IO.File]::WriteAllText((Join-Path $stage $SETTINGS_JS), $js, (New-Object System.Text.UTF8Encoding($false)))
    return $stage
}

# ==== MAIN ====

if ($CopyOnly) {
    $code = 0; $msg = "OK"
    try {
        $t = @(Get-Targets)
        if ($t.Count -eq 0) { throw "No Creo.js folder found." }
        Copy-ToolFiles $t
    } catch { $code = 1; $msg = $_.Exception.Message }
    if ($ResultFile) { try { [System.IO.File]::WriteAllText($ResultFile, $msg) } catch { } }
    exit $code
}

# The page's shortcut Save: new names into config.pro (only the Release Package block changes). No files are copied,
# nothing needs administrator rights, no questions. The answer goes to -ResultFile for the page.
if ($KeysOnly) {
    $res = $null
    try {
        if (-not $here -or -not (Test-Path -LiteralPath (Join-Path $here "release_package_mapkey.pro"))) { throw "release_package_mapkey.pro is not next to the page. Run INSTALL.cmd again." }
        $proSrc = Join-Path $here "release_package_mapkey.pro"
        $k = Read-Keys
        foreach ($pair in ($Keys -split ",")) {
            $kv = $pair -split "=", 2
            if ($kv.Count -eq 2 -and $KEY_DEFAULTS.Contains($kv[0].Trim())) { $k[$kv[0].Trim()] = $kv[1].Trim() }
        }
        $why = Test-KeySet $k
        if ($why) { throw $why }
        $prev = Read-UserSettings
        $cfg = ""; if ($prev -and $prev.configPro) { $cfg = [string]$prev.configPro }
        if (-not $cfg -or -not (Test-Path -LiteralPath $cfg)) { throw "This PC's config.pro isn't known yet. Run INSTALL.cmd once, then try again." }
        $own = Get-OwnMapkeys $cfg
        $clash = @($KEY_DEFAULTS.Keys | ForEach-Object { [string]$k[$_] } | Where-Object { ($own -ccontains $_) -and -not ($OUR_KEYS -ccontains $_) })
        if ($clash.Count) { throw "Your config.pro already has a mapkey of your own named " + ($clash -join ", ") + ". Choose another shortcut." }
        $block = Get-NewBlock (Get-PageUrl $here) $k
        $r = Update-ConfigPro $cfg $block (Get-PackageVersion)
        if ($r.Action -like "skipped*") { throw "config.pro was left unchanged ($($r.Action))." }
        Save-Keys $k
        Write-KeysFiles $k $cfg $block
        $keysOut = [ordered]@{}; foreach ($t in $KEY_DEFAULTS.Keys) { $keysOut[$t] = [string]$k[$t] }
        $res = [ordered]@{ ok = $true; keys = $keysOut; configPro = $cfg; liveFile = $KeysLive; action = $r.Action }
    } catch { $res = [ordered]@{ ok = $false; error = $_.Exception.Message } }
    if ($ResultFile) {
        $js = "window.__rp = window.__rp || {}; window.__rp['" + $Token + "'] = " + (ConvertTo-Json -InputObject $res -Compress -Depth 4) + ";"
        try { [System.IO.File]::WriteAllText($ResultFile, $js, (New-Object System.Text.UTF8Encoding($false))) } catch { }
    }
    exit 0
}

try {
    foreach ($f in @("release-package.html", "table-editor.html", "release_package.ps1", "release_package_step.dep_step", "release_package_mapkey.pro")) {
        if (-not (Test-Path -LiteralPath (Join-Path $here $f))) { throw "$f is missing next to the installer.`n`nUnzip the whole package first, then run INSTALL.cmd from the unzipped folder." }
    }
    $proSrc  = Join-Path $here "release_package_mapkey.pro"
    $version = Get-PackageVersion
    $src     = Resolve-UpdateSource $here
    $here    = New-Stage $here $src $version
    $proSrc  = Join-Path $here "release_package_mapkey.pro"
    $targets = @(Get-Targets)
    if ($targets.Count -eq 0) { throw "No Creo.js folder was found on this PC (looked for ...\PTC\Creo *\Common Files\apps\creojs\creojsweb\creojs.js under Program Files).`n`nIs Creo 9 or later installed? Nothing was changed." }

    $copy = Install-Files $targets
    $summary = @("Release Package v$version", "", "Tool files - $copy :") + @($targets | ForEach-Object { "  " + $_.Folder })

    # An update reuses the config.pro this user chose last time; a normal install asks.
    $cfg = $null
    $prev = Read-UserSettings
    if ($Update -and $prev -and $prev.configPro -and (Test-Path -LiteralPath ([string]$prev.configPro))) { $cfg = [string]$prev.configPro }
    else { $cfg = Select-ConfigPro }
    $r = $null
    if (-not $cfg) {
        $summary += "", "Mapkeys - skipped. Run INSTALL.cmd again to add them, or paste release_package_mapkey.pro (BEGIN line to END line) at the end of config.pro."
    } else {
        $keySet = Read-Keys
        $block = Get-NewBlock (Get-PageUrl $targets[0].Folder) $keySet
        $r = Update-ConfigPro $cfg $block $version
        if (-not ($r.Action -like "skipped*")) { Write-KeysFiles $keySet $cfg $block }
        Save-UserSettings $cfg $src $version
        $summary += "", "Mapkeys - $($r.Action) in:", "  $cfg"
        if ($r.Removed) { $summary += "  ($($r.Removed) older hand-pasted Release Package mapkeys were replaced by the new block)" }
        if ($r.Foreign) { $summary += "  (your own mapkey $($r.Foreign) is kept in the file but no longer used)" }
        if ($r.Backup) { $summary += "Backup of the previous file:", "  $($r.Backup)" }
        if ($targets.Count -gt 1) { $summary += "", "The mapkeys open the tool from $($targets[0].Name)." }
    }
    if ($src) { $summary += "", "Updates - checked in:", "  $src" }
    else { $summary += "", "Updates - not set up. Run INSTALL.cmd from the shared update folder (network or synced folder) to get update offers." }

    if ($Update) {
        # Short version: what the user has to do next.
        $short = @([char]0x2713 + "  Release Package is now v$version", "")
        if (-not $cfg) { $short += "Mapkeys weren't updated (no config.pro chosen)." }
        elseif ($r.Action -like "skipped*") { $short += "Mapkeys: $($r.Action)" }
        if ($cfg -and $r -and $r.MapkeysChanged -and -not ($r.Action -like "skipped*") -and $r.Action -ne "already up to date") { $short += "Restart Creo to load the new mapkeys." }
        else { $short += "Close and reopen the Release Package page to use it." }
        [void](Ask ($short -join "`n") $I_INFO)
    } else {
        $summary += "", "Next:", "  1. Restart Creo - it reads config.pro at start-up.", "  2. Add 'Release Package (All)' to the Quick Access Toolbar (see SETUP.md). Each tab shows its own shortcut, which you can change there."
        if (Get-Process -Name "xtop" -ErrorAction SilentlyContinue) { $summary += "", "Creo is running now - close and reopen it to load the new mapkeys." }
        [void](Ask ($summary -join "`n") $I_INFO)
    }
}
catch {
    $what = "Install"; if ($Update) { $what = "The update" }
    [void](Ask ("$what did not finish:`n`n" + $_.Exception.Message) $I_ERR)
}
