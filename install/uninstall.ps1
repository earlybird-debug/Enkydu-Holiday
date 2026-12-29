<#
Enkydu Holliday - uninstall.

Double-click "Uninstall Enkydu Holliday.cmd" in the mod folder, or run:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1

The script removes this mod's pak files and puts the files that were there
before the install back (pak14, pak08, gameinfo.gi, video.txt). It changes a
file only when the file is still the same file the installer left behind.
Close Deadlock first.

Optional arguments:
  -InstallDir "C:\Users\<you>\Documents\Deadlock Mods\Enkydu Holliday"
  -GameDir "D:\SteamLibrary\steamapps\common\Deadlock\game"  (or the Deadlock folder)
#>
[CmdletBinding()]
param(
    [string]$GameDir = '',
    [string]$InstallDir = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Pak14Sha256 = 'f7871098f0faa884ff3b4d0c10a84f058002888d98d8ac156f8534f5e5c11341'
$Pak08Sha256 = 'd1663988c11c6aaddfe9c8c31eb138e22cd688742a94a68164dece11a3ed77dd'

$script:Citadel = ''
$script:Addons = ''
$script:Failures = 0
$script:Changed = 0

# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------
function Write-Item {
    param([string]$Status, [string]$Name, [string]$Message)
    $color = 'Gray'
    switch ($Status) {
        'OK'       { $color = 'Green' }
        'RESTORED' { $color = 'Cyan';   $script:Changed++ }
        'REMOVED'  { $color = 'Cyan';   $script:Changed++ }
        'SKIP'     { $color = 'Yellow' }
        'FAIL'     { $color = 'Red';    $script:Failures++ }
    }
    Write-Host (("[{0}] {1}: {2}") -f $Status, $Name, $Message) -ForegroundColor $color
}

function Write-Note {
    param([string]$Message)
    Write-Host ('  ' + $Message) -ForegroundColor Yellow
}

function Get-PathHash {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Copy-FileIntoPlace {
    param([string]$Source, [string]$Destination)
    $srcHash = Get-PathHash $Source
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
    $tmp = "$Destination.uninstall_tmp"
    if (Test-Path -LiteralPath $tmp) {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
    Copy-Item -LiteralPath $Source -Destination $tmp -Force
    if ((Get-PathHash $tmp) -ne $srcHash) {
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
    if ((Get-PathHash $Destination) -ne $srcHash) {
        throw "The restored file does not match the backup: $Destination"
    }
    if ($wasReadOnly) {
        try { (Get-Item -LiteralPath $Destination -Force).IsReadOnly = $true } catch { }
    }
}

# ---------------------------------------------------------------------------
# Install state and saved originals (written by install.ps1)
# ---------------------------------------------------------------------------
function Read-InstallState {
    param([string]$Dir)
    $path = Join-Path $Dir 'Backups\install-state.json'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    try {
        $raw = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        if (-not $raw) { return $null }
        return ($raw | ConvertFrom-Json)
    } catch {
        Write-Note "could not read $path : $($_.Exception.Message)"
        return $null
    }
}

function Get-StateValue {
    param($State, [string]$Name)
    if ($null -eq $State) { return '' }
    if ($State.PSObject.Properties.Name -contains $Name) {
        $value = $State.PSObject.Properties[$Name].Value
        if ($null -eq $value) { return '' }
        return ([string]$value)
    }
    return ''
}

function Read-Originals {
    param([string]$Dir)
    $map = @{}
    $path = Join-Path $Dir 'Backups\install-originals\originals.txt'
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $map }
    try {
        foreach ($raw in Get-Content -LiteralPath $path -ErrorAction Stop) {
            $line = "$raw".Trim()
            if (-not $line -or $line.StartsWith('#')) { continue }
            if ($line -match '^([A-Za-z0-9]+)\s*=\s*(.+)$') {
                $map[$Matches[1].ToLowerInvariant()] = $Matches[2].Trim()
            }
        }
    } catch {
        Write-Note "could not read $path : $($_.Exception.Message)"
    }
    return $map
}

function Get-OriginalFile {
    param([string]$Dir, [hashtable]$Originals, [string]$Key)
    if (-not $Originals.ContainsKey($Key)) { return $null }
    $name = [string]$Originals[$Key]
    if (-not $name -or $name -ieq 'none') { return $null }
    if ($name.IndexOfAny([char[]]@('\', '/')) -ge 0) { return $null }
    $path = Join-Path (Join-Path $Dir 'Backups\install-originals') $name
    if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    Write-Note "the saved original $path is missing."
    return $null
}

# ---------------------------------------------------------------------------
# Game folder, Steam folder, video.txt
# ---------------------------------------------------------------------------
function Get-SteamRoots {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
        try {
            $props = Get-ItemProperty -Path $key -ErrorAction Stop
            $steamPath = $null
            if ($props.PSObject.Properties.Name -contains 'SteamPath') { $steamPath = $props.SteamPath }
            if (-not $steamPath -and ($props.PSObject.Properties.Name -contains 'InstallPath')) { $steamPath = $props.InstallPath }
            if (-not $steamPath) { continue }
            $fixed = ([string]$steamPath).Replace('/', '\').TrimEnd('\')
            if ($fixed -and -not $roots.Contains($fixed)) { $roots.Add($fixed) }
            $vdf = Join-Path $fixed 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf -PathType Leaf) {
                $text = Get-Content -LiteralPath $vdf -Raw -ErrorAction SilentlyContinue
                if ($text) {
                    foreach ($m in [regex]::Matches($text, '"path"\s+"([^"]+)"')) {
                        $lib = $m.Groups[1].Value.Replace('\\', '\').TrimEnd('\')
                        if ($lib -and -not $roots.Contains($lib)) { $roots.Add($lib) }
                    }
                }
            }
        } catch { }
    }
    return @($roots.ToArray())
}

function Resolve-GameDir {
    param([string]$Explicit)
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($Explicit) {
        $candidates.Add($Explicit)
    } else {
        foreach ($root in @(Get-SteamRoots)) {
            $candidates.Add((Join-Path $root 'steamapps\common\Deadlock'))
        }
        foreach ($p in @(
            'C:\Program Files (x86)\Steam\steamapps\common\Deadlock',
            'C:\Program Files\Steam\steamapps\common\Deadlock',
            'C:\SteamLibrary\steamapps\common\Deadlock',
            'D:\Steam\steamapps\common\Deadlock',
            'D:\SteamLibrary\steamapps\common\Deadlock',
            'E:\Steam\steamapps\common\Deadlock',
            'E:\SteamLibrary\steamapps\common\Deadlock',
            'F:\Steam\steamapps\common\Deadlock',
            'F:\SteamLibrary\steamapps\common\Deadlock'
        )) { $candidates.Add($p) }
    }
    foreach ($c in $candidates) {
        if (-not $c) { continue }
        $p = ([string]$c).Trim().Trim('"').TrimEnd('\', '/')
        if (-not $p) { continue }
        if ((Split-Path -Leaf $p) -ieq 'citadel') { $p = Split-Path -Parent $p }
        if (Test-Path -LiteralPath (Join-Path $p 'citadel') -PathType Container) { return $p }
        $g = Join-Path $p 'game'
        if (Test-Path -LiteralPath (Join-Path $g 'citadel') -PathType Container) { return $g }
    }
    return $null
}

function Find-VideoTxtFiles {
    $results = @()
    $steam = $null
    try {
        $common = Split-Path -Parent (Split-Path -Parent $script:GameDir)
        $steamapps = Split-Path -Parent $common
        $candidate = Split-Path -Parent $steamapps
        if ($candidate -and (Test-Path -LiteralPath (Join-Path $candidate 'userdata') -PathType Container)) {
            $steam = $candidate
        }
    } catch { }
    if (-not $steam) {
        foreach ($root in @(Get-SteamRoots)) {
            if (Test-Path -LiteralPath (Join-Path $root 'userdata') -PathType Container) {
                $steam = $root
                break
            }
        }
    }
    if ($steam) {
        $userdata = Join-Path $steam 'userdata'
        if (Test-Path -LiteralPath $userdata -PathType Container) {
            $results = @(Get-ChildItem -LiteralPath $userdata -Directory -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
                Join-Path $_.FullName '1422450\local\cfg\video.txt'
            } | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
        }
    }
    return $results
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
# Item removal / restore
# ---------------------------------------------------------------------------
function Remove-Pak {
    param([string]$Name, [string]$Key, [string]$ConstantHash)
    $dest = Join-Path $script:Addons $Name
    $modHashes = @($ConstantHash)
    $saved = Join-Path $InstallDir "Install\$Name"
    if (Test-Path -LiteralPath $saved -PathType Leaf) {
        $savedHash = Get-PathHash $saved
        if ($modHashes -notcontains $savedHash) { $modHashes += $savedHash }
    }
    if (-not (Test-Path -LiteralPath $dest -PathType Leaf)) {
        Write-Item 'OK' $Name 'not installed.'
        return
    }
    $installedHash = Get-PathHash $dest
    if ($modHashes -notcontains $installedHash) {
        Write-Item 'SKIP' $Name "it is not this mod's file; left unchanged."
        return
    }
    $original = Get-OriginalFile -Dir $InstallDir -Originals $script:Originals -Key $Key
    try {
        if ($original) {
            Copy-FileIntoPlace -Source $original -Destination $dest
            Write-Item 'RESTORED' $Name 'put the previous file back.'
        } else {
            $item = Get-Item -LiteralPath $dest -Force
            if ($item.IsReadOnly) { $item.IsReadOnly = $false }
            Remove-Item -LiteralPath $dest -Force
            Write-Item 'REMOVED' $Name 'removed (no earlier file was there).'
        }
    } catch {
        Write-Item 'FAIL' $Name "could not remove: $($_.Exception.Message)"
    }
}

function Restore-GameInfo {
    $name = 'gameinfo.gi'
    $path = Join-Path $script:Citadel $name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Item 'SKIP' $name "not found at $path; left unchanged."
        return
    }
    $stateHash = Get-StateValue $script:State 'gameinfo_sha256'
    $original = Get-OriginalFile -Dir $InstallDir -Originals $script:Originals -Key 'gameinfo'
    if ($stateHash -and ((Get-PathHash $path) -eq $stateHash)) {
        if ($original) {
            try {
                Copy-FileIntoPlace -Source $original -Destination $path
                Write-Item 'RESTORED' $name 'put the previous file back.'
            } catch {
                Write-Item 'FAIL' $name "could not restore: $($_.Exception.Message)"
            }
        } else {
            Write-Item 'SKIP' $name 'left unchanged.'
        }
        return
    }
    if (-not $script:State) {
        Write-Item 'SKIP' $name 'left unchanged: there is no install record, so the script cannot check whether the file changed since install.'
    } else {
        Write-Item 'SKIP' $name 'it changed since install (game update or CompLock), so it was left unchanged.'
    }
    Write-Note 'To remove the mod settings by hand, delete or change these in gameinfo.gi:'
    foreach ($cvar in @('"cloth_update" "true"', '"r_texturefilteringquality" "4"', '"r_texture_budget_threshold" "0.9"', '"r_texture_stream_mip_bias" "0"')) {
        Write-Host ('    ' + $cvar) -ForegroundColor Yellow
    }
    Write-Note 'Also remove the "Game citadel/addons" line if you do not use other addon mods.'
}

function Restore-OneVideoTxt {
    param([string]$Path, [string]$StateHash, [string]$BackupName)
    $name = 'video.txt'
    $manualHint = 'To undo the texture setting by hand, set "setting.r_texture_stream_mip_bias" back to your old value in video.txt (for example "4" for Low).'
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        Write-Item 'SKIP' $name "not found at $Path; left unchanged."
        return
    }
    if (-not $StateHash -or ((Get-PathHash $Path) -ne $StateHash)) {
        Write-Item 'SKIP' $name "it changed since install, so it was left unchanged ($Path)."
        Write-Note $manualHint
        Write-Host ('    ' + $Path) -ForegroundColor Yellow
        return
    }
    $original = $null
    if ($BackupName -and ($BackupName -ine 'none') -and ($BackupName.IndexOfAny([char[]]@('\', '/')) -lt 0)) {
        $candidate = Join-Path (Join-Path $InstallDir 'Backups\\install-originals') $BackupName
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { $original = $candidate }
    }
    if ($original) {
        try {
            Copy-FileIntoPlace -Source $original -Destination $Path
            Write-Item 'RESTORED' $name "put the previous file back ($Path)."
        } catch {
            Write-Item 'FAIL' $name "could not restore: $($_.Exception.Message)"
        }
    } else {
        Write-Item 'SKIP' $name "left unchanged ($Path)."
        Write-Note $manualHint
        Write-Host ('    ' + $Path) -ForegroundColor Yellow
    }
}

function Restore-VideoTxt {
    $name = 'video.txt'
    $manualHint = 'To undo the texture setting by hand, set "setting.r_texture_stream_mip_bias" back to your old value in video.txt (for example "4" for Low).'
    $entries = @()
    if ($script:State -and ($script:State.PSObject.Properties.Name -contains 'videos') -and $script:State.videos) {
        $entries = @($script:State.videos)
    }
    if ($entries.Count -gt 0) {
        foreach ($e in $entries) {
            $p = ''
            $h = ''
            $b = ''
            if ($e.PSObject.Properties.Name -contains 'path') { $p = [string]$e.path }
            if ($e.PSObject.Properties.Name -contains 'sha256') { $h = [string]$e.sha256 }
            if ($e.PSObject.Properties.Name -contains 'backup') { $b = [string]$e.backup }
            if ($p) { Restore-OneVideoTxt -Path $p -StateHash $h -BackupName $b }
        }
        return
    }
    $statePath = Get-StateValue $script:State 'video_path'
    $stateHash = Get-StateValue $script:State 'video_sha256'
    if (-not $statePath -or -not (Test-Path -LiteralPath $statePath -PathType Leaf)) {
        $found = @(Find-VideoTxtFiles)
        if ($statePath) {
            Write-Item 'SKIP' $name "not found at $statePath; left unchanged."
        } elseif ($found.Count -eq 0) {
            Write-Item 'OK' $name 'not found; nothing to undo.'
        } else {
            Write-Item 'SKIP' $name "left unchanged (no install record of it)."
            Write-Note $manualHint
            foreach ($p in $found) { Write-Host ('    ' + $p) -ForegroundColor Yellow }
        }
        return
    }
    $origName = ''
    if ($script:Originals.ContainsKey('video')) { $origName = [string]$script:Originals['video'] }
    Restore-OneVideoTxt -Path $statePath -StateHash $stateHash -BackupName $origName
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
function Invoke-Uninstall {
    Write-Host ''
    Write-Host 'Enkydu Holliday - uninstall' -ForegroundColor Cyan
    Write-Host '===========================' -ForegroundColor Cyan
    Write-Host ''

    if (Test-GameRunning) {
        Write-Host '[FAIL] Deadlock is running. Close the game completely, then run this script again.' -ForegroundColor Red
        return 1
    }

    if (-not $InstallDir) { $InstallDir = $PSScriptRoot }
    $InstallDir = $InstallDir.Trim().Trim('"').TrimEnd('\')
    if (-not (Test-Path -LiteralPath $InstallDir -PathType Container)) {
        Write-Host ("[FAIL] Mod folder not found: {0}" -f $InstallDir) -ForegroundColor Red
        Write-Host 'Keep uninstall.ps1 in the "Enkydu Holliday" mod folder, or pass -InstallDir.'
        return 1
    }

    $resolved = Resolve-GameDir -Explicit $GameDir
    if (-not $resolved) {
        Write-Host '[FAIL] Deadlock was not found.' -ForegroundColor Red
        Write-Host 'Install Deadlock with Steam first, or run the script again with -GameDir "D:\SteamLibrary\steamapps\common\Deadlock".'
        return 1
    }
    $script:GameDir = $resolved
    $script:Citadel = Join-Path $resolved 'citadel'
    $script:Addons = Join-Path $script:Citadel 'addons'
    Write-Host ("Game folder: {0}" -f $resolved)
    Write-Host ("Mod folder: {0}" -f $InstallDir)
    Write-Host ''

    $script:State = Read-InstallState -Dir $InstallDir
    $script:Originals = Read-Originals -Dir $InstallDir
    if (-not $script:State) {
        Write-Note 'No install record was found (Backups\install-state.json). Files are only removed when they match this mod.'
    }

    Write-Host 'Mod paks' -ForegroundColor White
    Remove-Pak -Name 'pak14_dir.vpk' -Key 'pak14' -ConstantHash $Pak14Sha256
    Remove-Pak -Name 'pak08_dir.vpk' -Key 'pak08' -ConstantHash $Pak08Sha256
    Write-Host ''
    Write-Host 'Game settings' -ForegroundColor White
    Restore-GameInfo
    Restore-VideoTxt
    Write-Host ''

    if ($script:Failures -gt 0) {
        Write-Host ("Finished with {0} problem(s). Read the [FAIL] lines above." -f $script:Failures) -ForegroundColor Red
        return 1
    }
    if ($script:Changed -gt 0) {
        if (-not $script:State) {
            Write-Host 'The mod paks were removed. gameinfo.gi and video.txt were not changed (there is no install record). Start Deadlock from Steam.' -ForegroundColor Cyan
        } else {
            Write-Host 'Enkydu Holliday files are removed. Start Deadlock from Steam.' -ForegroundColor Cyan
        }
    } else {
        Write-Host 'Nothing was changed. Enkydu Holliday is not installed, or its files were already removed.' -ForegroundColor Green
    }
    Write-Host ("The mod files and backups are still in {0}; you can delete that folder if you do not need them." -f $InstallDir)
    return 0
}

$exitCode = 1
try {
    $exitCode = Invoke-Uninstall
} catch {
    Write-Host ''
    Write-Host ('[FAIL] ' + $_.Exception.Message) -ForegroundColor Red
    $exitCode = 1
}
exit $exitCode
