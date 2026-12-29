<#
Enkydu Holliday - repair after a game update or CompLock reinstall.

Double-click "Repair After Update.cmd" in this folder, or run:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\repair-enkydu-holiday.ps1

The script checks the saved mod files and the mod settings and changes only
what differs. Close Deadlock first.

It works with or without CompLock:
  - CompLock or a game update can reset gameinfo.gi, video.txt or the paks.
  - If CompLock is installed, the rest of its gameinfo.gi is kept and only the
    mod values are set (cloth_update=true fixes the stiff poncho).
  - If the game replaced gameinfo.gi with a stock file, the values are added
    to that file.

Optional arguments:
  -GameDir "D:\SteamLibrary\steamapps\common\Deadlock\game"  (or the Deadlock folder)
  -InstallDir "C:\path\to\Enkydu Holliday"  (default: the folder of this script)
#>
[CmdletBinding()]
param(
    [string]$GameDir = '',
    [string]$InstallDir = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Fixed values
# ---------------------------------------------------------------------------
$script:ModDir = ''
$script:BackupRoot = ''
$script:RunBackupDir = $null
$script:FixedCount = 0
$script:WarnCount = 0
$script:Failures = 0
$script:Citadel = ''
$script:Addons = ''
$script:ResolvedGameDir = ''
$script:GameInfoSettings = @(
    @('cloth_update', 'true'),
    @('r_texturefilteringquality', '4'),
    @('r_texture_budget_threshold', '0.9'),
    @('r_texture_stream_mip_bias', '0')
)
# The saved copies in Install\ must be these exact files. A damaged saved copy is
# never copied over a good addon file.
$script:SavedHashes = @{
    'pak14_dir.vpk' = 'f7871098f0faa884ff3b4d0c10a84f058002888d98d8ac156f8534f5e5c11341'
    'pak08_dir.vpk' = 'd1663988c11c6aaddfe9c8c31eb138e22cd688742a94a68164dece11a3ed77dd'
}

# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------
function Write-Item {
    param([string]$Status, [string]$Name, [string]$Message)
    $color = 'Gray'
    switch ($Status) {
        'OK'    { $color = 'Green' }
        'FIXED' { $color = 'Cyan';   $script:FixedCount++ }
        'WARN'  { $color = 'Yellow'; $script:WarnCount++ }
        'FAIL'  { $color = 'Red';    $script:Failures++ }
    }
    Write-Host ("[{0}] {1}: {2}" -f $Status, $Name, $Message) -ForegroundColor $color
}

function Write-Note {
    param([string]$Message)
    Write-Host ("  note: " + $Message) -ForegroundColor Yellow
}

function Get-PathHash {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-RunBackupDir {
    if ($script:RunBackupDir) { return $script:RunBackupDir }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $dir = Join-Path $script:BackupRoot $stamp
    $n = 2
    while (Test-Path -LiteralPath $dir) {
        $dir = Join-Path $script:BackupRoot ("$stamp-$n")
        $n++
    }
    $script:RunBackupDir = $dir
    return $dir
}

function Backup-File {
    param([string]$Source, [string]$Category, [string]$Name = '')
    if (-not $Name) { $Name = Split-Path -Leaf $Source }
    $dir = Join-Path (Get-RunBackupDir) $Category
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $dest = Join-Path $dir $Name
    $n = 2
    while (Test-Path -LiteralPath $dest) {
        $base = [IO.Path]::GetFileNameWithoutExtension($Name)
        $ext = [IO.Path]::GetExtension($Name)
        $dest = Join-Path $dir ("$base-$n$ext")
        $n++
    }
    Copy-Item -LiteralPath $Source -Destination $dest -Force
    if ((Get-PathHash $Source) -ne (Get-PathHash $dest)) {
        throw "Backup check failed for $Source"
    }
    return $dest
}

function Copy-IntoPlace {
    param([string]$Source, [string]$Destination, [string]$ExpectedHash)
    $parent = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    if (Test-Path -LiteralPath $Destination -PathType Container) {
        throw "Destination is a folder, not a file: $Destination"
    }
    $wasReadOnly = $false
    if (Test-Path -LiteralPath $Destination -PathType Leaf) {
        $item = Get-Item -LiteralPath $Destination -Force
        if ($item.IsReadOnly) {
            $wasReadOnly = $true
            $item.IsReadOnly = $false
        }
    }
    $tmp = "$Destination.repair_tmp"
    if (Test-Path -LiteralPath $tmp) {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    Copy-Item -LiteralPath $Source -Destination $tmp -Force
    if ((Get-PathHash $tmp) -ne $ExpectedHash) {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        throw "The copied file does not match the source: $Source"
    }
    if (Test-Path -LiteralPath $Destination -PathType Leaf) {
        try {
            Move-Item -LiteralPath $tmp -Destination $Destination -Force
        } catch {
            Copy-Item -LiteralPath $tmp -Destination $Destination -Force
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        }
    } else {
        Move-Item -LiteralPath $tmp -Destination $Destination
    }
    if ((Get-PathHash $Destination) -ne $ExpectedHash) {
        throw "The installed file does not match the source: $Destination"
    }
    if ($wasReadOnly) {
        try { (Get-Item -LiteralPath $Destination -Force).IsReadOnly = $true } catch { }
    }
}

function Read-TextFile {
    param([string]$Path)
    $bytes = [IO.File]::ReadAllBytes($Path)
    $offset = 0
    $bom = $false
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $bom = $true
        $offset = 3
    }
    $utf8 = [Text.UTF8Encoding]::new($false, $true)
    try {
        $text = $utf8.GetString($bytes, $offset, $bytes.Length - $offset)
        $encoding = 'utf8'
    } catch {
        $text = [Text.Encoding]::GetEncoding(1252).GetString($bytes, $offset, $bytes.Length - $offset)
        $encoding = '1252'
        $bom = $false
    }
    return [pscustomobject]@{ Text = $text; Bom = $bom; Encoding = $encoding }
}

function Write-TextAtomic {
    param([string]$Path, [string]$Text, [string]$EncodingName = 'utf8', [bool]$Bom = $false)
    $wasReadOnly = $false
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $item = Get-Item -LiteralPath $Path -Force
        if ($item.IsReadOnly) {
            $wasReadOnly = $true
            $item.IsReadOnly = $false
        }
    }
    $tmp = "$Path.repair_tmp"
    if (Test-Path -LiteralPath $tmp) {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    if ($EncodingName -eq '1252') {
        $enc = [Text.Encoding]::GetEncoding(1252)
    } else {
        $enc = [Text.UTF8Encoding]::new($false)
    }
    $body = $enc.GetBytes($Text)
    if ($Bom) {
        $out = New-Object byte[] ($body.Length + 3)
        $out[0] = 0xEF
        $out[1] = 0xBB
        $out[2] = 0xBF
        [Array]::Copy($body, 0, $out, 3, $body.Length)
        [IO.File]::WriteAllBytes($tmp, $out)
    } else {
        [IO.File]::WriteAllBytes($tmp, $body)
    }
    try {
        Move-Item -LiteralPath $tmp -Destination $Path -Force
    } catch {
        Copy-Item -LiteralPath $tmp -Destination $Path -Force
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    if ($wasReadOnly) {
        try { (Get-Item -LiteralPath $Path -Force).IsReadOnly = $true } catch { }
    }
}

# ---------------------------------------------------------------------------
# Mod paks
# ---------------------------------------------------------------------------
function Repair-AddonPak {
    param([string]$Name, [string]$Saved, [string]$Label)
    $dest = Join-Path $script:Addons $Name
    if (-not (Test-Path -LiteralPath $Saved -PathType Leaf)) {
        Write-Item 'FAIL' $Name "the saved copy is missing: $Saved. Run the installer again from https://github.com/earlybird-debug/Enkydu-Holiday"
        return
    }
    $srcHash = Get-PathHash $Saved
    if ($script:SavedHashes.ContainsKey($Name) -and ($srcHash -ne $script:SavedHashes[$Name])) {
        Write-Item 'FAIL' $Name "the saved copy in Install is damaged or different (sha256 $srcHash). Run the installer again from https://github.com/earlybird-debug/Enkydu-Holiday"
        return
    }
    if (Test-Path -LiteralPath $dest -PathType Leaf) {
        if ((Get-PathHash $dest) -eq $srcHash) {
            Write-Item 'OK' $Name "$Label is installed."
            return
        }
        try {
            $null = Backup-File -Source $dest -Category 'addons'
            Copy-IntoPlace -Source $Saved -Destination $dest -ExpectedHash $srcHash
            Write-Item 'FIXED' $Name "$Label was replaced or changed; restored the saved copy (old file is in Repair Backups)."
        } catch {
            Write-Item 'FAIL' $Name "could not restore: $($_.Exception.Message)"
        }
        return
    }
    try {
        Copy-IntoPlace -Source $Saved -Destination $dest -ExpectedHash $srcHash
        Write-Item 'FIXED' $Name "$Label was missing; installed the saved copy."
    } catch {
        Write-Item 'FAIL' $Name "could not install: $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------------------
# gameinfo.gi
# ---------------------------------------------------------------------------
function Get-BlockSpan {
    param([string]$Text, [string]$Name)
    $m = [regex]::Match($Text, '(?m)^[ \t]*' + [regex]::Escape($Name) + '[ \t]*\r?\n[ \t]*\{')
    if (-not $m.Success) { return $null }
    $i = $m.Index + $m.Length - 1
    $depth = 0
    $inString = $false
    $inComment = $false
    $escaped = $false
    $len = $Text.Length
    while ($i -lt $len) {
        $ch = $Text[$i]
        $nxt = [char]0
        if ($i + 1 -lt $len) { $nxt = $Text[$i + 1] }
        if ($inComment) {
            if ($ch -eq "`n") { $inComment = $false }
        } elseif ($inString) {
            if ($escaped) { $escaped = $false }
            elseif ($ch -eq '\') { $escaped = $true }
            elseif ($ch -eq '"') { $inString = $false }
        } elseif ($ch -eq '/' -and $nxt -eq '/') {
            $inComment = $true
            $i++
        } elseif ($ch -eq '"') {
            $inString = $true
        } elseif ($ch -eq '{') {
            $depth++
        } elseif ($ch -eq '}') {
            $depth--
            if ($depth -eq 0) {
                return [pscustomobject]@{ Start = ($m.Index + $m.Length); End = $i }
            }
        }
        $i++
    }
    return $null
}

function Set-GameInfoCvar {
    param([string]$Body, [string]$Name, [string]$Value, [string]$Eol)
    $pattern = '(?m)^([ \t]*"' + [regex]::Escape($Name) + '"[ \t]+)"[^"\r\n]*"'
    $new = [regex]::Replace($Body, $pattern, ('$1"' + $Value + '"'))
    if ([regex]::IsMatch($Body, $pattern)) { return $new }
    $stripped = $new.TrimEnd()
    $trailing = $new.Substring($stripped.Length)
    $line = "`t`t`"$Name`" `"$Value`""
    $nl = $trailing.LastIndexOf("`n")
    if ($nl -ge 0) {
        return $stripped + $Eol + $line + $Eol + $trailing.Substring($nl + 1)
    }
    return $stripped + $Eol + $line + $trailing
}

function Add-AddonsSearchPath {
    param([string]$Text, [string]$Eol)
    $span = Get-BlockSpan -Text $Text -Name 'SearchPaths'
    if (-not $span) { throw 'gameinfo.gi has no SearchPaths block.' }
    $body = $Text.Substring($span.Start, $span.End - $span.Start)
    if ($body -match '(?mi)^[ \t]*Game[ \t]+citadel/addons[ \t]*\r?$') { return $Text }
    $m = [regex]::Match($body, '(?mi)^([ \t]*)Game[ \t]+citadel[ \t]*\r?$')
    if ($m.Success) {
        $indent = $m.Groups[1].Value
        $line = $indent + "Game`t`t`t`tcitadel/addons" + $Eol
        $at = $span.Start + $m.Index
        return $Text.Substring(0, $at) + $line + $Text.Substring($at)
    }
    # No plain "Game citadel" line: add the addons path first in the block so it wins over the base paks.
    $line = "`t`t`tGame`t`t`t`tcitadel/addons" + $Eol
    if ($body.StartsWith("`r`n")) {
        return $Text.Substring(0, $span.Start + 2) + $line + $Text.Substring($span.Start + 2)
    }
    if ($body.StartsWith("`n")) {
        return $Text.Substring(0, $span.Start + 1) + $line + $Text.Substring($span.Start + 1)
    }
    return $Text.Substring(0, $span.Start) + $Eol + $line + $Text.Substring($span.Start)
}

function Repair-GameInfo {
    $name = 'gameinfo.gi'
    $path = Join-Path $script:Citadel 'gameinfo.gi'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Item 'FAIL' $name "not found at $path"
        return
    }

    $current = Read-TextFile -Path $path
    $currentText = $current.Text
    $isCompLock = ($currentText -match 'deadlockconfig\.com') -or ($currentText -match 'CompLock Pack Builder')
    $eol = "`n"
    if ($currentText.Contains("`r`n")) { $eol = "`r`n" }

    $text = $currentText
    $settingsChanged = $false
    $addonsAdded = $false
    try {
        $span = Get-BlockSpan -Text $text -Name 'ConVars'
        if (-not $span) { throw 'the ConVars block was not found.' }
        $body = $text.Substring($span.Start, $span.End - $span.Start)
        foreach ($pair in $script:GameInfoSettings) {
            $body = Set-GameInfoCvar -Body $body -Name $pair[0] -Value $pair[1] -Eol $eol
        }
        $text = $text.Substring(0, $span.Start) + $body + $text.Substring($span.End)
        if ($text -ne $currentText) { $settingsChanged = $true }
        $beforeAddons = $text
        $text = Add-AddonsSearchPath -Text $text -Eol $eol
        if ($text -ne $beforeAddons) { $addonsAdded = $true }
    } catch {
        Write-Item 'FAIL' $name "could not be patched: $($_.Exception.Message)"
        return
    }

    $fixed = $false
    if ($text -ne $currentText) {
        try {
            $null = Backup-File -Source $path -Category 'citadel'
            Write-TextAtomic -Path $path -Text $text -EncodingName $current.Encoding -Bom $current.Bom
            $fixed = $true
        } catch {
            Write-Item 'FAIL' $name "could not be written: $($_.Exception.Message)"
            return
        }
    }

    # Read the file back and check the values.
    try {
        $finalText = (Read-TextFile -Path $path).Text
        $vspan = Get-BlockSpan -Text $finalText -Name 'ConVars'
        if (-not $vspan) { throw 'the ConVars block is missing.' }
        $vbody = $finalText.Substring($vspan.Start, $vspan.End - $vspan.Start)
        foreach ($pair in $script:GameInfoSettings) {
            $pat = '(?m)^[ \t]*"' + [regex]::Escape($pair[0]) + '"[ \t]+"' + [regex]::Escape($pair[1]) + '"'
            if (-not [regex]::IsMatch($vbody, $pat)) {
                throw "the value was not set: $($pair[0]) = $($pair[1])"
            }
        }
        $sspan = Get-BlockSpan -Text $finalText -Name 'SearchPaths'
        if (-not $sspan) { throw 'the SearchPaths block is missing.' }
        $sbody = $finalText.Substring($sspan.Start, $sspan.End - $sspan.Start)
        if ($sbody -notmatch '(?mi)^[ \t]*Game[ \t]+citadel/addons[ \t]*\r?$') {
            throw 'the Game citadel/addons search path was not written.'
        }
    } catch {
        Write-Item 'FAIL' $name "the check after writing failed: $($_.Exception.Message)"
        return
    }

    $values = 'cloth_update=true, r_texturefilteringquality=4, r_texture_budget_threshold=0.9, r_texture_stream_mip_bias=0'
    if ($fixed) {
        $rest = 'gameinfo.gi'
        if ($isCompLock) { $rest = 'the CompLock gameinfo' }
        if ($settingsChanged -and $addonsAdded) {
            Write-Item 'FIXED' $name "set the mod values ($values), added the missing Game citadel/addons search path and kept the rest of $rest (old file is in Repair Backups)."
        } elseif ($settingsChanged) {
            Write-Item 'FIXED' $name "set the mod values ($values) and kept the rest of $rest (old file is in Repair Backups)."
        } else {
            Write-Item 'FIXED' $name "added the missing Game citadel/addons search path and kept the rest of $rest (old file is in Repair Backups)."
        }
        if (-not $isCompLock) {
            Write-Note 'no CompLock config was found in gameinfo.gi. That is fine for this mod; the values were added to your current gameinfo.gi.'
        }
    } else {
        if ($isCompLock) {
            Write-Item 'OK' $name "CompLock gameinfo and mod values are in place ($values)."
        } else {
            Write-Item 'OK' $name "mod values are in place ($values)."
        }
    }
}

# ---------------------------------------------------------------------------
# video.txt (texture quality)
# ---------------------------------------------------------------------------
function Get-SteamRegistryPaths {
    $list = @()
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
        try {
            $props = Get-ItemProperty -Path $key -ErrorAction Stop
            $steamPath = $null
            if ($props.PSObject.Properties.Name -contains 'SteamPath') { $steamPath = $props.SteamPath }
            if (-not $steamPath -and ($props.PSObject.Properties.Name -contains 'InstallPath')) { $steamPath = $props.InstallPath }
            if ($steamPath) { $list += $steamPath.Replace('/', '\') }
        } catch { }
    }
    return $list
}

function Get-SteamRoot {
    $shapeRoot = $null
    $g = $script:ResolvedGameDir
    if ($g) {
        $d1 = Split-Path -Parent $g
        $d2 = Split-Path -Parent $d1
        $d3 = Split-Path -Parent $d2
        $root = Split-Path -Parent $d3
        if ($root -and (Split-Path -Leaf $d1) -ieq 'Deadlock' -and (Split-Path -Leaf $d2) -ieq 'common' -and (Split-Path -Leaf $d3) -ieq 'steamapps') {
            if (Test-Path -LiteralPath (Join-Path $root 'userdata') -PathType Container) { return $root }
            $shapeRoot = $root
        }
    }
    foreach ($s in @(Get-SteamRegistryPaths)) {
        if (Test-Path -LiteralPath (Join-Path $s 'userdata') -PathType Container) { return $s }
    }
    if ($shapeRoot) { return $shapeRoot }
    return $null
}

function Find-VideoTxtFiles {
    $steam = Get-SteamRoot
    $files = @()
    if ($steam) {
        $userdata = Join-Path $steam 'userdata'
        if (Test-Path -LiteralPath $userdata -PathType Container) {
            $dirs = @(Get-ChildItem -LiteralPath $userdata -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
            foreach ($d in $dirs) {
                $p = Join-Path $d.FullName '1422450\local\cfg\video.txt'
                if (Test-Path -LiteralPath $p -PathType Leaf) {
                    $files += [pscustomobject]@{ Account = $d.Name; Path = $p }
                }
            }
        }
    }
    return [pscustomobject]@{ Steam = $steam; Files = $files }
}

function Repair-VideoTxt {
    $name = 'video.txt'
    $found = Find-VideoTxtFiles
    $files = @($found.Files)
    if ($files.Count -eq 0) {
        if ($found.Steam) {
            Write-Item 'WARN' $name "no Deadlock video.txt found under $(Join-Path $found.Steam 'userdata'). Start Deadlock once, then run this script again."
        } else {
            Write-Item 'WARN' $name 'no Deadlock video.txt found (Steam folder not found). If the back image looks blurry, set Texture quality to High in the Deadlock video menu.'
        }
        return
    }
    $multiple = ($files.Count -gt 1)
    foreach ($entry in $files) {
        $path = $entry.Path
        try {
            $info = Read-TextFile -Path $path
            $text = $info.Text
            $pattern = '("setting\.r_texture_stream_mip_bias"[ \t]+)"[^"\r\n]*"'
            $new = [regex]::Replace($text, $pattern, '$1"0"')
            if (-not [regex]::IsMatch($text, $pattern)) {
                $eol = "`n"
                if ($text.Contains("`r`n")) { $eol = "`r`n" }
                $close = $new.LastIndexOf('}')
                if ($close -lt 0) { throw 'the closing brace was not found.' }
                $before = $new.Substring(0, $close).TrimEnd()
                $after = $new.Substring($close)
                $line = "`t`"setting.r_texture_stream_mip_bias`"`t`t`"0`"" + $eol
                $new = $before + $eol + $line + $after
            }
            if ($new -ne $text) {
                $backupName = 'video.txt'
                if ($multiple) { $backupName = "video-$($entry.Account).txt" }
                $null = Backup-File -Source $path -Category 'video' -Name $backupName
                Write-TextAtomic -Path $path -Text $new -EncodingName $info.Encoding -Bom $info.Bom
                $check = (Read-TextFile -Path $path).Text
                if ($check -notmatch '"setting\.r_texture_stream_mip_bias"[ \t]+"0"') {
                    throw 'the value was not set after writing.'
                }
                Write-Item 'FIXED' $name "set Texture quality to High (r_texture_stream_mip_bias 0) in $path"
            } else {
                Write-Item 'OK' $name 'Texture quality is High (r_texture_stream_mip_bias 0).'
            }
        } catch {
            Write-Item 'FAIL' $name "could not update $path : $($_.Exception.Message)"
        }
    }
}

# ---------------------------------------------------------------------------
# Game folder and process checks
# ---------------------------------------------------------------------------
function Resolve-GameDir {
    param([string]$Explicit)
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($Explicit) {
        $candidates.Add($Explicit)
    } else {
        foreach ($s in @(Get-SteamRegistryPaths)) {
            $candidates.Add((Join-Path $s 'steamapps\common\Deadlock'))
            $vdf = Join-Path $s 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf -PathType Leaf) {
                try {
                    $vdfText = [IO.File]::ReadAllText($vdf)
                    foreach ($m in [regex]::Matches($vdfText, '(?m)^[ \t]*"path"[ \t]+"([^"]+)"')) {
                        $lib = $m.Groups[1].Value.Replace('\\', '\')
                        if ($lib) { $candidates.Add((Join-Path $lib 'steamapps\common\Deadlock')) }
                    }
                } catch { }
            }
        }
        foreach ($p in @(
            'C:\Program Files (x86)\Steam\steamapps\common\Deadlock',
            'C:\Program Files\Steam\steamapps\common\Deadlock',
            'C:\SteamLibrary\steamapps\common\Deadlock',
            'D:\Steam\steamapps\common\Deadlock',
            'D:\SteamLibrary\steamapps\common\Deadlock',
            'E:\Steam\steamapps\common\Deadlock',
            'E:\SteamLibrary\steamapps\common\Deadlock'
        )) { $candidates.Add($p) }
    }

    $normalized = New-Object System.Collections.Generic.List[string]
    foreach ($c in $candidates) {
        if (-not $c) { continue }
        $p = $c.Trim().Trim('"').TrimEnd('\', '/')
        if (-not $p) { continue }
        if ((Split-Path -Leaf $p) -ieq 'citadel') { $p = Split-Path -Parent $p }
        if ((Split-Path -Leaf $p) -ieq 'addons') {
            $parent = Split-Path -Parent $p
            if ((Split-Path -Leaf $parent) -ieq 'citadel') { $p = Split-Path -Parent $parent }
        }
        if (-not $normalized.Contains($p)) { $normalized.Add($p) }
    }

    # First look for a game folder that already has citadel\addons, then accept one with citadel.
    foreach ($wantAddons in @($true, $false)) {
        foreach ($p in $normalized) {
            $g = $null
            if (Test-Path -LiteralPath (Join-Path $p 'citadel') -PathType Container) {
                $g = $p
            } elseif (Test-Path -LiteralPath (Join-Path $p 'game\citadel') -PathType Container) {
                $g = Join-Path $p 'game'
            }
            if (-not $g) { continue }
            if ($wantAddons) {
                if (Test-Path -LiteralPath (Join-Path $g 'citadel\addons') -PathType Container) { return $g }
            } else {
                return $g
            }
        }
    }
    return $null
}

function Test-GameRunning {
    $procs = @(Get-Process -Name 'deadlock' -ErrorAction SilentlyContinue)
    if ($procs.Count -gt 0) { return $true }
    try {
        $cim = @(Get-CimInstance Win32_Process -ErrorAction Stop | Where-Object { $_.Name -ieq 'deadlock.exe' })
        if ($cim.Count -gt 0) { return $true }
    } catch { }
    return $false
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
function Invoke-Repair {
    Write-Host ''
    Write-Host 'Enkydu Holliday - repair after an update' -ForegroundColor Cyan
    Write-Host '=========================================' -ForegroundColor Cyan
    Write-Host ''

    if (Test-GameRunning) {
        Write-Host '[FAIL] Deadlock is running. Close the game completely, then run this script again.' -ForegroundColor Red
        return 1
    }

    $modDir = $InstallDir
    if (-not $modDir) { $modDir = $PSScriptRoot }
    $modDir = $modDir.Trim().Trim('"').TrimEnd('\', '/')
    if ($modDir) { $modDir = [IO.Path]::GetFullPath($modDir) }
    $script:ModDir = $modDir
    $script:BackupRoot = Join-Path $modDir 'Repair Backups'

    $resolved = Resolve-GameDir -Explicit $GameDir
    if (-not $resolved) {
        if ($GameDir) {
            Write-Host ("[FAIL] Deadlock game folder not found: {0}. It must contain citadel\gameinfo.gi." -f $GameDir) -ForegroundColor Red
        } else {
            Write-Host '[FAIL] Deadlock game folder was not found. If Deadlock is in a custom folder, run: powershell -ExecutionPolicy Bypass -File .\repair-enkydu-holiday.ps1 -GameDir "D:\SteamLibrary\steamapps\common\Deadlock\game"' -ForegroundColor Red
        }
        return 1
    }
    $script:ResolvedGameDir = $resolved
    $script:Citadel = Join-Path $resolved 'citadel'
    $script:Addons = Join-Path $script:Citadel 'addons'

    Write-Host ("Game folder: {0}" -f $resolved)
    Write-Host ("Mods folder: {0}" -f $modDir)

    if (-not (Test-Path -LiteralPath $script:Addons -PathType Container)) {
        try {
            New-Item -ItemType Directory -Force -Path $script:Addons | Out-Null
        } catch {
            Write-Host ("[FAIL] Deadlock addons folder not found and could not be created: {0}" -f $script:Addons) -ForegroundColor Red
            return 1
        }
        Write-Host ''
        Write-Item 'WARN' 'addons folder' "was missing; the script created it at $($script:Addons)."
    }
    Write-Host ''

    Write-Host 'Mod paks' -ForegroundColor White
    Repair-AddonPak -Name 'pak14_dir.vpk' -Saved (Join-Path $modDir 'Install\pak14_dir.vpk') -Label 'White Holliday + Poncho Holliday, with the back image'
    Repair-AddonPak -Name 'pak08_dir.vpk' -Saved (Join-Path $modDir 'Install\pak08_dir.vpk') -Label 'Poncho Holliday model'
    Write-Host ''
    Write-Host 'Game settings' -ForegroundColor White
    Repair-GameInfo
    Repair-VideoTxt
    Write-Host ''

    if ($script:Failures -gt 0) {
        Write-Host ("Finished with {0} problem(s). Read the [FAIL] lines above." -f $script:Failures) -ForegroundColor Red
        if ($script:WarnCount -gt 0) {
            Write-Host ("Read the {0} [WARN] message(s) above." -f $script:WarnCount) -ForegroundColor Yellow
        }
        if ($script:RunBackupDir) {
            Write-Host ("Old files that were replaced are saved in: {0}" -f $script:RunBackupDir) -ForegroundColor Yellow
        }
        Write-Host 'If you install or update CompLock later, run "Repair After Update.cmd" again.'
        return 1
    }
    if ($script:FixedCount -gt 0) {
        Write-Host ("Done. Repaired {0} item(s). Start Deadlock from Steam." -f $script:FixedCount) -ForegroundColor Cyan
    } else {
        Write-Host 'Done. Everything already matches; nothing was changed.' -ForegroundColor Green
    }
    if ($script:RunBackupDir) {
        Write-Host ("Old files that were replaced are saved in: {0}" -f $script:RunBackupDir)
    }
    if ($script:WarnCount -gt 0) {
        Write-Host ("Read the {0} [WARN] message(s) above." -f $script:WarnCount) -ForegroundColor Yellow
    }
    Write-Host 'If you install or update CompLock later, run "Repair After Update.cmd" again.'
    return 0
}

$exitCode = 1
try {
    $exitCode = Invoke-Repair
} catch {
    Write-Host ''
    Write-Host ("[FAIL] " + $_.Exception.Message) -ForegroundColor Red
    $exitCode = 1
}
exit $exitCode
