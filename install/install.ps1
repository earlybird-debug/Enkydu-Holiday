<#
Enkydu Holliday - installer

Installs the Enkydu Holliday mod (plain white Holliday + Poncho Holliday
model + back image + cloth physics fix) into Deadlock.

Double-click "Install.cmd", or run:
  powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1

The installer:
  1. Checks that Deadlock is closed and finds the Deadlock folder.
  2. Downloads pak14_dir.vpk (432 MB) and pak08_dir.vpk (2 MB) and checks them.
  3. Saves the files that were in the addons folder before this install.
  4. Copies the mod paks into the addons folder and sets the mod values in
     gameinfo.gi and video.txt (the repair script does this step).
  5. Saves an install record for "Uninstall Enkydu Holliday.cmd".

Optional arguments (for advanced use and tests):
  -GameDir "D:\SteamLibrary\steamapps\common\Deadlock\game"   (or the Deadlock folder)
  -InstallDir "C:\Users\me\Documents\Deadlock Mods\Enkydu Holliday"
  -BaseUrl "https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest/download"
  -RawBase "https://raw.githubusercontent.com/earlybird-debug/Enkydu-Holiday/main/install"
#>
[CmdletBinding()]
param(
    [string]$GameDir = '',
    [string]$InstallDir = '',
    [string]$BaseUrl = 'https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest/download',
    [string]$RawBase = 'https://raw.githubusercontent.com/earlybird-debug/Enkydu-Holiday/main/install'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Mod paks. These must match the release assets.
$PakSpecs = @(
    [pscustomobject]@{ Key = 'pak14'; Name = 'pak14_dir.vpk'; Sha256 = 'f7871098f0faa884ff3b4d0c10a84f058002888d98d8ac156f8534f5e5c11341'; Size = 453524267; Label = '432 MB' },
    [pscustomobject]@{ Key = 'pak08'; Name = 'pak08_dir.vpk'; Sha256 = 'd1663988c11c6aaddfe9c8c31eb138e22cd688742a94a68164dece11a3ed77dd'; Size = 2126080; Label = '2 MB' }
)
$RepoUrl = 'https://github.com/earlybird-debug/Enkydu-Holiday'

function Write-Step {
    param([string]$Text)
    Write-Host ("==> " + $Text) -ForegroundColor Cyan
}

function Write-Err {
    param([string]$Text)
    Write-Host $Text -ForegroundColor Red
}

function Get-PathHash {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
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

function Get-RegistrySteamPaths {
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($key in @('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam')) {
        try {
            $props = Get-ItemProperty -Path $key -ErrorAction Stop
            $steamPath = $null
            if ($props.PSObject.Properties.Name -contains 'SteamPath') { $steamPath = [string]$props.SteamPath }
            if (-not $steamPath -and ($props.PSObject.Properties.Name -contains 'InstallPath')) { $steamPath = [string]$props.InstallPath }
            if ($steamPath) {
                $fixed = $steamPath.Replace('/', '\').Trim().Trim('"').TrimEnd('\')
                if ($fixed -and ($list -notcontains $fixed)) { $list.Add($fixed) }
            }
        } catch { }
    }
    return $list
}

function Resolve-GameDir {
    param([string]$Explicit)
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($Explicit) {
        $candidates.Add($Explicit)
    } else {
        foreach ($steamPath in @(Get-RegistrySteamPaths)) {
            $candidates.Add((Join-Path $steamPath 'steamapps\common\Deadlock'))
            $vdf = Join-Path $steamPath 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf -PathType Leaf) {
                try {
                    $vdfText = [IO.File]::ReadAllText($vdf)
                    foreach ($m in [regex]::Matches($vdfText, '"path"\s+"([^"]+)"')) {
                        $lib = $m.Groups[1].Value.Replace('\\', '\').TrimEnd('\')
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
            'E:\SteamLibrary\steamapps\common\Deadlock',
            'F:\Steam\steamapps\common\Deadlock',
            'F:\SteamLibrary\steamapps\common\Deadlock'
        )) { $candidates.Add($p) }
    }
    foreach ($c in $candidates) {
        if (-not $c) { continue }
        $p = $c.Trim().Trim('"').TrimEnd('\', '/')
        if (-not $p) { continue }
        if ((Split-Path -Leaf $p) -ieq 'citadel') { $p = Split-Path -Parent $p }
        if (Test-Path -LiteralPath (Join-Path $p 'citadel\gameinfo.gi') -PathType Leaf) { return $p }
        $g = Join-Path $p 'game'
        if (Test-Path -LiteralPath (Join-Path $g 'citadel\gameinfo.gi') -PathType Leaf) { return $g }
    }
    return $null
}

function Get-SteamRoot {
    param([string]$ResolvedGameDir)
    $g = $ResolvedGameDir.TrimEnd('\')
    if ((Split-Path -Leaf $g) -ieq 'game') {
        $common = Split-Path -Parent (Split-Path -Parent $g)
        $steamapps = Split-Path -Parent $common
        if ((Split-Path -Leaf $steamapps) -ieq 'steamapps') {
            $root = Split-Path -Parent $steamapps
            if ($root -and (Test-Path -LiteralPath (Join-Path $root 'userdata') -PathType Container)) { return $root }
        }
    }
    $regs = @(Get-RegistrySteamPaths)
    foreach ($sp in $regs) {
        if (Test-Path -LiteralPath (Join-Path $sp 'userdata') -PathType Container) { return $sp }
    }
    if ($regs.Count -gt 0) { return $regs[0] }
    if ((Split-Path -Leaf $g) -ieq 'game') {
        $common = Split-Path -Parent (Split-Path -Parent $g)
        $steamapps = Split-Path -Parent $common
        if ((Split-Path -Leaf $steamapps) -ieq 'steamapps') { return (Split-Path -Parent $steamapps) }
    }
    return $null
}

function Find-VideoTxtFiles {
    param([string]$SteamRoot)
    $results = @()
    if ($SteamRoot) {
        $userdata = Join-Path $SteamRoot 'userdata'
        if (Test-Path -LiteralPath $userdata -PathType Container) {
            $results = @(Get-ChildItem -LiteralPath $userdata -Directory -ErrorAction SilentlyContinue |
                Sort-Object -Property Name |
                ForEach-Object { Join-Path $_.FullName '1422450\local\cfg\video.txt' } |
                Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
        }
    }
    return $results
}

function Save-Url {
    param([string]$Url, [string]$Destination)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $client = New-Object System.Net.WebClient
    try {
        $client.Headers.Add('User-Agent', 'Enkydu-Holliday-Installer')
        $client.DownloadFile($Url, $Destination)
    } finally {
        $client.Dispose()
    }
}

function Invoke-Install {
    Write-Host ''
    Write-Host 'Enkydu Holliday - installer' -ForegroundColor Cyan
    Write-Host '===========================' -ForegroundColor Cyan
    Write-Host ''

    if (Test-GameRunning) {
        Write-Err '[FAIL] Deadlock is running. Close the game completely, then run this script again.'
        $script:ExitCode = 1
        return
    }

    $game = Resolve-GameDir $GameDir
    if (-not $game) {
        if ($GameDir) {
            Write-Err ("[FAIL] That is not a Deadlock game folder: " + $GameDir)
            Write-Err '       The folder must contain citadel\gameinfo.gi (usually ...\Deadlock\game).'
        } else {
            Write-Err '[FAIL] Deadlock was not found in the Steam library folders.'
            Write-Err '       If Deadlock is in a custom folder, run the installer with -GameDir "D:\...\Deadlock\game".'
        }
        $script:ExitCode = 1
        return
    }
    $game = $game.TrimEnd('\')
    $citadel = Join-Path $game 'citadel'
    $addons = Join-Path $citadel 'addons'
    $giPath = Join-Path $citadel 'gameinfo.gi'
    Write-Host ("Deadlock folder: " + $game)

    if (-not (Test-Path -LiteralPath $addons -PathType Container)) {
        try {
            New-Item -ItemType Directory -Force -Path $addons | Out-Null
        } catch {
            Write-Err ("[FAIL] Cannot create the addons folder: " + $addons + " (" + $_.Exception.Message + ")")
            Write-Err '       Close Deadlock, or run Install.cmd as administrator, then try again.'
            $script:ExitCode = 1
            return
        }
    }
    try {
        $probe = Join-Path $addons ('enkydu-write-test-' + [Guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::WriteAllText($probe, 'x')
        Remove-Item -LiteralPath $probe -Force
    } catch {
        Write-Err ("[FAIL] Cannot write to " + $addons + ". Close Deadlock, or run this file as administrator.")
        $script:ExitCode = 1
        return
    }
    try {
        $giItem = Get-Item -LiteralPath $giPath -Force
        if ($giItem.IsReadOnly) {
            # A read-only gameinfo.gi is fine: the repair script clears and restores the flag.
            $probe2 = Join-Path $citadel ('enkydu-write-test-' + [Guid]::NewGuid().ToString('N') + '.tmp')
            [IO.File]::WriteAllText($probe2, 'x')
            Remove-Item -LiteralPath $probe2 -Force
        } else {
            $stream = [IO.File]::Open($giPath, [IO.FileMode]::Open, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite)
            $stream.Close()
        }
    } catch {
        Write-Err ("[FAIL] Cannot write to " + $giPath + ". Close Deadlock, or run this file as administrator.")
        $script:ExitCode = 1
        return
    }

    if ($InstallDir) {
        $installRoot = $InstallDir
    } else {
        $docs = [Environment]::GetFolderPath('MyDocuments')
        if (-not $docs) { $docs = Join-Path $env:USERPROFILE 'Documents' }
        $installRoot = Join-Path $docs 'Deadlock Mods\Enkydu Holliday'
    }
    $installRoot = [IO.Path]::GetFullPath($installRoot).TrimEnd('\')
    $installSub = Join-Path $installRoot 'Install'
    New-Item -ItemType Directory -Force -Path $installSub | Out-Null
    Write-Host ("Mod folder: " + $installRoot)
    Write-Host ''

    $steamRoot = Get-SteamRoot $game
    $videoFiles = @(Find-VideoTxtFiles $steamRoot)

    # --- 1. Mod paks (download, verify, save good copies in Install\) ---
    $tempDir = Join-Path $env:TEMP ('enkydu-holliday-install-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tempDir | Out-Null
    $rc = 0
    try {
        foreach ($spec in $PakSpecs) {
            $dest = Join-Path $installSub $spec.Name
            $have = $false
            if (Test-Path -LiteralPath $dest -PathType Leaf) {
                $fi = Get-Item -LiteralPath $dest -Force
                if (($fi.Length -eq $spec.Size) -and ((Get-PathHash $dest) -eq $spec.Sha256)) { $have = $true }
            }
            if ($have) {
                Write-Host ("[OK] " + $spec.Name + " is already downloaded.") -ForegroundColor Green
                continue
            }
            $tmp = Join-Path $tempDir $spec.Name
            Write-Step ("Downloading " + $spec.Name + " (" + $spec.Label + "). This can take a few minutes...")
            $url = $BaseUrl.TrimEnd('/') + '/' + $spec.Name
            try {
                Save-Url $url $tmp
            } catch {
                Write-Err ("[FAIL] Download failed: " + $spec.Name + ": " + $_.Exception.Message)
                Write-Err '       Check your internet connection and run the installer again.'
                $rc = 1
                break
            }
            $fi = $null
            if (Test-Path -LiteralPath $tmp -PathType Leaf) { $fi = Get-Item -LiteralPath $tmp -Force }
            if ((-not $fi) -or ($fi.Length -ne $spec.Size)) {
                $got = 'nothing'
                if ($fi) { $got = [string]$fi.Length + ' bytes' }
                Write-Err ("[FAIL] Download failed: " + $spec.Name + " has the wrong size (" + $got + "; expected " + $spec.Size + ").")
                Write-Err '       Run the installer again.'
                $rc = 1
                break
            }
            $hash = Get-PathHash $tmp
            if ($hash -ne $spec.Sha256) {
                Write-Err ("[FAIL] Download failed: " + $spec.Name + " failed the integrity check (sha256 " + $hash + ").")
                Write-Err '       Run the installer again. If it keeps failing, download the files by hand from the GitHub page.'
                $rc = 1
                break
            }
            if (Test-Path -LiteralPath $dest -PathType Leaf) {
                try { (Get-Item -LiteralPath $dest -Force).IsReadOnly = $false } catch { }
            }
            Move-Item -LiteralPath $tmp -Destination $dest -Force
            Write-Host ("[OK] " + $spec.Name + " downloaded and checked.") -ForegroundColor Green
        }
    } finally {
        Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ($rc -ne 0) {
        $script:ExitCode = $rc
        return
    }

    # --- 2. Helper scripts and README from the repository ---
    $scriptFiles = @(
        @('repair-enkydu-holiday.ps1', 'repair-enkydu-holiday.ps1'),
        @('Repair%20After%20Update.cmd', 'Repair After Update.cmd'),
        @('uninstall.ps1', 'uninstall.ps1'),
        @('Uninstall%20Enkydu%20Holliday.cmd', 'Uninstall Enkydu Holliday.cmd'),
        @('README-local.txt', 'README.txt')
    )
    foreach ($pair in $scriptFiles) {
        $url = $RawBase.TrimEnd('/') + '/' + $pair[0]
        $dest = Join-Path $installRoot $pair[1]
        try {
            Save-Url $url $dest
        } catch {
            Write-Err ("[FAIL] Could not download " + $pair[1] + ": " + $_.Exception.Message)
            Write-Err '       Check your internet connection and run the installer again.'
            $script:ExitCode = 1
            return
        }
    }
    Write-Host '[OK] Helper scripts downloaded.' -ForegroundColor Green

    # --- 3. Save the pre-install files (first install only) ---
    $backupsDir = Join-Path $installRoot 'Backups'
    $origDir = Join-Path $backupsDir 'install-originals'
    $origTxt = Join-Path $origDir 'originals.txt'
    if (-not (Test-Path -LiteralPath $origTxt -PathType Leaf)) {
        New-Item -ItemType Directory -Force -Path $origDir | Out-Null
        $lines = New-Object System.Collections.Generic.List[string]
        foreach ($spec in $PakSpecs) {
            $src = Join-Path $addons $spec.Name
            if ((Test-Path -LiteralPath $src -PathType Leaf) -and ((Get-PathHash $src) -ne $spec.Sha256)) {
                Copy-Item -LiteralPath $src -Destination (Join-Path $origDir $spec.Name) -Force
                $lines.Add($spec.Key + '=' + $spec.Name)
            } else {
                $lines.Add($spec.Key + '=none')
            }
        }
        Copy-Item -LiteralPath $giPath -Destination (Join-Path $origDir 'gameinfo.gi') -Force
        $lines.Add('gameinfo=gameinfo.gi')
        if ($videoFiles.Count -gt 0) {
            $lines.Add('video=video.txt')
            Copy-Item -LiteralPath $videoFiles[0] -Destination (Join-Path $origDir 'video.txt') -Force
            $vi = 0
            foreach ($vf in $videoFiles) {
                $vi++
                if ($vi -eq 1) { continue }
                $acct = ''
                $m = [regex]::Match([string]$vf, '(?i)\\userdata\\([^\\]+)\\1422450\\')
                if ($m.Success) { $acct = $m.Groups[1].Value }
                if (-not $acct) { $acct = [string]$vi }
                Copy-Item -LiteralPath $vf -Destination (Join-Path $origDir ('video-' + $acct + '.txt')) -Force
            }
        } else {
            $lines.Add('video=none')
        }
        [IO.File]::WriteAllLines($origTxt, $lines.ToArray(), (New-Object System.Text.ASCIIEncoding))
        Write-Host '[OK] Saved your current files in Backups\install-originals.' -ForegroundColor Green
    }

    # --- 4. Install the paks and set the mod values (repair script) ---
    $repair = Join-Path $installRoot 'repair-enkydu-holiday.ps1'
    Write-Host ''
    Write-Step 'Installing the paks and setting the mod values'
    $psExe = 'powershell.exe'
    try { $psExe = (Get-Process -Id $PID).Path } catch { }
    $global:LASTEXITCODE = 0
    & $psExe -NoProfile -ExecutionPolicy Bypass -File $repair -GameDir $game -InstallDir $installRoot
    $repairCode = $LASTEXITCODE
    if ($repairCode -ne 0) {
        Write-Host ''
        Write-Err '[FAIL] The repair step reported a problem. Read the message above.'
        $script:ExitCode = 1
        return
    }

    # --- 5. Install record (for the uninstaller) ---
    $videoPath = ''
    $videoSha = ''
    $videoFiles = @(Find-VideoTxtFiles $steamRoot)
    $videos = @()
    $vi = 0
    foreach ($vf in $videoFiles) {
        $vi++
        $bk = 'video.txt'
        if ($vi -gt 1) {
            $acct = ''
            $m = [regex]::Match([string]$vf, '(?i)\\userdata\\([^\\]+)\\1422450\\')
            if ($m.Success) { $acct = $m.Groups[1].Value }
            if (-not $acct) { $acct = [string]$vi }
            $bk = 'video-' + $acct + '.txt'
        }
        if (-not (Test-Path -LiteralPath (Join-Path $origDir $bk) -PathType Leaf)) { $bk = '' }
        $vh = Get-PathHash $vf
        if ($vi -eq 1) { $videoPath = $vf; $videoSha = $vh }
        $videos += [ordered]@{ path = $vf; sha256 = $vh; backup = $bk }
    }
    $state = [ordered]@{
        installed_at = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
        install_dir = $installRoot
        game_dir = $game
        pak14_sha256 = $PakSpecs[0].Sha256
        pak08_sha256 = $PakSpecs[1].Sha256
        gameinfo_path = $giPath
        gameinfo_sha256 = (Get-PathHash $giPath)
        video_path = $videoPath
        video_sha256 = $videoSha
        videos = @($videos)
    }
    $stateJson = $state | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText((Join-Path $backupsDir 'install-state.json'), $stateJson, (New-Object System.Text.UTF8Encoding($false)))

    Write-Host ''
    Write-Host 'Enkydu Holliday is installed. Start Deadlock from Steam.' -ForegroundColor Green
    Write-Host ("Mod folder: " + $installRoot)
    Write-Host 'After a game update or CompLock reinstall, double-click "Repair After Update.cmd" in that folder.'
    Write-Host 'To remove the mod, run "Uninstall Enkydu Holliday.cmd" in that folder.'
    $script:ExitCode = 0
}

# Invoke-Install writes to the console only. The exit code goes through a
# script variable so nothing is captured from the repair script's output.
$script:ExitCode = 1
try {
    Invoke-Install
} catch {
    Write-Host ''
    Write-Err ("[FAIL] Unexpected error: " + $_.Exception.Message)
    $script:ExitCode = 1
}
exit $script:ExitCode
