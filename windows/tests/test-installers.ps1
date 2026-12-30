[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'Iso')][string]$SourceIso,
    [Parameter(Mandatory = $true, ParameterSetName = 'Directory')][string]$SourceDirectory,
    [string]$SourceInstaller = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'dist\windows\Pilots2-Setup-Source.exe'),
    [string]$FullInstaller = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'dist\windows\Pilots2-Setup-Full.exe'),
    [switch]$TestLaunch
)

$ErrorActionPreference = 'Stop'
Import-Module Microsoft.PowerShell.Utility -ErrorAction Stop

$repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$appIdKey = '{8F2C5A41-6D0E-4B7A-9C33-2E5B7D1A9F64}_is1'
$uninstallKeys = @(
    "Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Uninstall\$appIdKey",
    "Registry::HKEY_LOCAL_MACHINE\Software\Microsoft\Windows\CurrentVersion\Uninstall\$appIdKey",
    "Registry::HKEY_LOCAL_MACHINE\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$appIdKey"
)
$startMenuGroup = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Pilots 2'
$gameFiles = @(
    'PILOTS2.EXE',
    'MOVIES2\INTRO.AVI', 'MOVIES2\INTRO.BMP',
    'MOVIES2\START.AVI', 'MOVIES2\START.BMP',
    'MOVIES2\FINAL.AVI', 'MOVIES2\FINAL.BMP',
    'MOVIES2\NAVI.AVI', 'MOVIES2\OAVI.AVI', 'MOVIES2\PAVI.AVI', 'MOVIES2\RAVI.AVI'
)

foreach ($key in $uninstallKeys) {
    if (Test-Path -LiteralPath $key) {
        throw "An existing Pilots 2 installation was found ($key). Run this destructive integration test in an isolated user/VM."
    }
}
if (Test-Path -LiteralPath $startMenuGroup) {
    throw "The Start menu group already exists: $startMenuGroup. Remove the old installation or use an isolated user/VM."
}
$runningGame = @(Get-Process -Name 'PILOTS2_RE_x64' -ErrorAction SilentlyContinue)
if ($runningGame.Count -gt 0) { throw 'PILOTS2_RE_x64 is already running; close it before the integration test.' }
if ($PSCmdlet.ParameterSetName -eq 'Iso') {
    if (-not (Test-Path -LiteralPath $SourceIso -PathType Leaf)) { throw "ISO not found: $SourceIso" }
    $SourceIso = (Resolve-Path -LiteralPath $SourceIso).Path
}
else {
    if (-not (Test-Path -LiteralPath $SourceDirectory -PathType Container)) { throw "Game directory not found: $SourceDirectory" }
    $SourceDirectory = (Resolve-Path -LiteralPath $SourceDirectory).Path
}
if (-not (Test-Path -LiteralPath $SourceInstaller -PathType Leaf)) { throw "Source installer not found: $SourceInstaller" }
if (-not (Test-Path -LiteralPath $FullInstaller -PathType Leaf)) { throw "Full installer not found: $FullInstaller" }

$isoPath = ''
$sourceOption = ''
$sourceFingerprintBefore = ''
$testRoot = Join-Path $env:TEMP ('Pilots 2 integration тест ' + [guid]::NewGuid().ToString('N'))
$sourceApp = Join-Path $testRoot 'Каталог Source Pilots'
$fullApp = Join-Path $testRoot 'Каталог Full Pilots'
$script:ActiveApp = ''
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "FAIL: $Message" }
    Write-Output "PASS: $Message"
}

function Quote-Argument {
    param([string]$Value)
    return '"' + $Value + '"'
}

function Get-GamePayloadHashes {
    param([string]$Directory)
    $hashes = @{}
    foreach ($relativePath in $gameFiles) {
        $path = Join-Path $Directory $relativePath
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing game file: $relativePath" }
        $hashes[$relativePath] = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    return ,$hashes
}

function Start-Installer {
    param([string]$Installer, [string]$Arguments, [string]$AppDirectory, [string]$LogName)

    $script:ActiveApp = $AppDirectory
    $log = Join-Path $testRoot $LogName
    $argumentsWithLog = $Arguments + ' /LOG=' + (Quote-Argument $log)
    $process = Start-Process -FilePath $Installer -ArgumentList $argumentsWithLog -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        $detail = if (Test-Path -LiteralPath $log) { (Get-Content -LiteralPath $log -Tail 30) -join "`n" } else { '' }
        throw "Installer failed with exit code $($process.ExitCode). $detail"
    }
}

function Start-Uninstaller {
    param([string]$AppDirectory, [string]$Arguments, [string]$LogName)

    $uninstaller = Join-Path $AppDirectory 'unins000.exe'
    if (-not (Test-Path -LiteralPath $uninstaller -PathType Leaf)) { throw "Uninstaller not found: $uninstaller" }
    $log = Join-Path $testRoot $LogName
    $process = Start-Process -FilePath $uninstaller -ArgumentList ($Arguments + ' /LOG=' + (Quote-Argument $log)) -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Uninstaller failed with exit code $($process.ExitCode)." }
    $script:ActiveApp = ''
}

function Get-ShortcutRecords {
    if (-not (Test-Path -LiteralPath $startMenuGroup)) { throw 'Start menu shortcut group was not created.' }
    $shell = New-Object -ComObject WScript.Shell
    $records = @()
    foreach ($file in Get-ChildItem -LiteralPath $startMenuGroup -Filter '*.lnk' -File) {
        $shortcut = $shell.CreateShortcut($file.FullName)
        $records += [pscustomobject]@{
            Name = $file.Name
            Target = $shortcut.TargetPath
            Arguments = $shortcut.Arguments
            WorkingDirectory = $shortcut.WorkingDirectory
        }
    }
    return $records
}

function Test-LaunchModes {
    param([object[]]$Shortcuts, [string]$AppDirectory)

    $normal = @($Shortcuts | Where-Object { $_.Arguments -match '^-datapath\s' -and $_.Arguments -notmatch '(?i)-fullscreen' })
    $fullscreen = @($Shortcuts | Where-Object { $_.Arguments -match '(?i)-fullscreen' -and $_.Arguments -match '(?i)-datapath\s' })
    Assert-True ($normal.Count -eq 1 -and $fullscreen.Count -eq 1) 'Start menu contains normal and fullscreen shortcuts with independent parameters.'

    Add-Type -AssemblyName System.Windows.Forms
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    foreach ($mode in @(@{ Name = 'normal'; Shortcut = $normal[0]; Fullscreen = $false }, @{ Name = 'fullscreen'; Shortcut = $fullscreen[0]; Fullscreen = $true })) {
        if ([IO.Path]::GetFileName($mode.Shortcut.Target) -ne 'PILOTS2_RE_x64.EXE') { throw "Unexpected shortcut target: $($mode.Shortcut.Target)" }
        if (-not (Test-Path -LiteralPath $mode.Shortcut.WorkingDirectory -PathType Container)) { throw "Invalid shortcut working directory: $($mode.Shortcut.WorkingDirectory)" }
        $log = Join-Path $AppDirectory 'PILOTS2_RE_x64_debug.log'
        Remove-Item -LiteralPath $log -Force -ErrorAction SilentlyContinue
        $arguments = '-log ' + $mode.Shortcut.Arguments
        $process = Start-Process -FilePath $mode.Shortcut.Target -ArgumentList $arguments -WorkingDirectory $mode.Shortcut.WorkingDirectory -PassThru
        try {
            $text = ''
            for ($attempt = 0; $attempt -lt 20; $attempt++) {
                Start-Sleep -Seconds 1
                $process.Refresh()
                if (Test-Path -LiteralPath $log -PathType Leaf) { $text = Get-Content -LiteralPath $log -Raw }
                if ($process.HasExited -or $text.Contains('PlayAvi: MCI device')) { break }
            }
            Assert-True (-not $process.HasExited) "$($mode.Name) launch remains running during startup."
            if (-not (Test-Path -LiteralPath $log -PathType Leaf)) { throw "$($mode.Name) launch did not create its log." }
            Assert-True ($text.Contains('PlayAvi: MCI device')) "$($mode.Name) launch opened the original AVI through MCI."
            if ($mode.Fullscreen) {
                Assert-True ($text.Contains('SdlBackendParseCmdLine: -fullscreen')) 'Fullscreen shortcut enables the engine fullscreen flag.'
                $fullscreenLayout = $false
                $layoutMatches = [regex]::Matches($text, 'SdlUpdateLayout: window (\d+)x(\d+) -> picture (\d+)x(\d+) at \((-?\d+),(-?\d+)\)')
                foreach ($match in $layoutMatches) {
                    $windowWidth = [int]$match.Groups[1].Value
                    $windowHeight = [int]$match.Groups[2].Value
                    $pictureWidth = [int]$match.Groups[3].Value
                    $pictureHeight = [int]$match.Groups[4].Value
                    if ($windowWidth -eq $screen.Width -and $windowHeight -eq $screen.Height -and $pictureHeight -gt 0 -and
                        [Math]::Abs(($pictureWidth / [double]$pictureHeight) - (4.0 / 3.0)) -lt 0.02) {
                        $fullscreenLayout = $true
                    }
                }
                Assert-True $fullscreenLayout 'Fullscreen window matches the current desktop and keeps the game image at 4:3.'
            }
            else {
                Assert-True (-not $text.Contains('SdlBackendParseCmdLine: -fullscreen')) 'Normal shortcut does not enable fullscreen.'
            }
        }
        finally {
            if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue }
            try { $null = $process.WaitForExit(15000) } catch { }
        }
    }
}

if ($PSCmdlet.ParameterSetName -eq 'Iso') {
    $isoPath = (Resolve-Path -LiteralPath $SourceIso).Path
    $sourceOption = '/SOURCEISO=' + (Quote-Argument $isoPath)
    $sourceFingerprintBefore = (Get-FileHash -LiteralPath $isoPath -Algorithm SHA256).Hash.ToLowerInvariant()
}
else {
    $sourceOption = '/SOURCEDIRECTORY=' + (Quote-Argument $SourceDirectory)
    $payload = Get-GamePayloadHashes -Directory $SourceDirectory
    $sourceFingerprintBefore = ($gameFiles | ForEach-Object { $_ + ':' + $payload[$_] }) -join '|'
}

try {
    $sourceArgs = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART ' + $sourceOption + ' /DIR=' + (Quote-Argument $sourceApp)
    Start-Installer -Installer $SourceInstaller -Arguments $sourceArgs -AppDirectory $sourceApp -LogName 'source-install.log'
    $sourceHashes = Get-GamePayloadHashes -Directory $sourceApp
    if ($PSCmdlet.ParameterSetName -eq 'Iso') {
        Assert-True ((Get-FileHash -LiteralPath $isoPath -Algorithm SHA256).Hash.ToLowerInvariant() -eq $sourceFingerprintBefore) 'Source installation did not modify the original ISO.'
    }
    $shortSave = Join-Path $sourceApp 'PILOTS21.SAV'
    Set-Content -LiteralPath $shortSave -Value 'recognized save' -NoNewline
    Set-Content -LiteralPath (Join-Path $sourceApp 'PILOTS20.230') -Value 'autosave' -NoNewline
    Set-Content -LiteralPath (Join-Path $sourceApp 'PILOTS2-not-a-slot.SAV') -Value 'unrecognized' -NoNewline
    Set-Content -LiteralPath (Join-Path $sourceApp 'user-custom.txt') -Value 'user data' -NoNewline

    $shortcuts = @(Get-ShortcutRecords)
    Assert-True ($shortcuts.Count -eq 2) 'Installer creates exactly two Start menu shortcuts.'
    if ($TestLaunch) { Test-LaunchModes -Shortcuts $shortcuts -AppDirectory $sourceApp }

    # Prove that a Source-to-Full update does not overwrite an existing original
    # resource, save, or unknown user file.
    $modifiedPilots = Join-Path $sourceApp 'PILOTS2.EXE'
    $fileUnlocked = $false
    for ($attempt = 0; $attempt -lt 20 -and -not $fileUnlocked; $attempt++) {
        try {
            $fileStream = [IO.File]::Open($modifiedPilots, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
            $fileStream.Dispose()
            $fileUnlocked = $true
        }
        catch { Start-Sleep -Milliseconds 250 }
    }
    if (-not $fileUnlocked) { throw 'The game-data file remained locked after the launch smoke tests.' }
    [IO.File]::SetAttributes($modifiedPilots, [IO.FileAttributes]::Normal)
    Set-Content -LiteralPath $modifiedPilots -Value 'user-modified original copy' -NoNewline
    $modifiedHash = (Get-FileHash -LiteralPath $modifiedPilots -Algorithm SHA256).Hash.ToLowerInvariant()
    $fullUpdateArgs = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=' + (Quote-Argument $sourceApp)
    Start-Installer -Installer $FullInstaller -Arguments $fullUpdateArgs -AppDirectory $sourceApp -LogName 'source-to-full-update.log'
    Assert-True ((Get-FileHash -LiteralPath $modifiedPilots -Algorithm SHA256).Hash.ToLowerInvariant() -eq $modifiedHash) 'Source-to-Full update does not overwrite original PILOTS2.EXE.'
    foreach ($file in @('PILOTS21.SAV', 'PILOTS20.230', 'PILOTS2-not-a-slot.SAV', 'user-custom.txt')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $sourceApp $file) -PathType Leaf) "Update preserves $file."
    }

    Start-Uninstaller -AppDirectory $sourceApp -Arguments '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -LogName 'source-uninstall-keep.log'
    foreach ($file in @('PILOTS2.EXE', 'MOVIES2\INTRO.AVI', 'PILOTS21.SAV', 'PILOTS20.230', 'PILOTS2-not-a-slot.SAV', 'user-custom.txt')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $sourceApp $file) -PathType Leaf) "Default uninstall preserves $file."
    }
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $sourceApp 'PILOTS2_RE_x64.EXE'))) 'Default uninstall removes engine executable.'
    Assert-True (-not (Test-Path -LiteralPath $startMenuGroup)) 'Default uninstall removes Start menu shortcuts.'

    $sourceAgainArgs = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART ' + $sourceOption + ' /DIR=' + (Quote-Argument $sourceApp)
    Start-Installer -Installer $SourceInstaller -Arguments $sourceAgainArgs -AppDirectory $sourceApp -LogName 'source-reinstall.log'
    Set-Content -LiteralPath (Join-Path $sourceApp 'PILOTS21.SAV') -Value 'slot save' -NoNewline
    Set-Content -LiteralPath (Join-Path $sourceApp 'PILOTS20.230') -Value 'autosave' -NoNewline
    Set-Content -LiteralPath (Join-Path $sourceApp 'PILOTS2-not-a-slot.SAV') -Value 'keep this' -NoNewline
    Start-Uninstaller -AppDirectory $sourceApp -Arguments '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DELETEPILOTSSAVES=1' -LogName 'source-uninstall-delete-saves.log'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $sourceApp 'PILOTS21.SAV'))) 'Delete-saves mode removes numeric slot SAV files.'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $sourceApp 'PILOTS20.230'))) 'Delete-saves mode removes exact autosave filename.'
    Assert-True (Test-Path -LiteralPath (Join-Path $sourceApp 'PILOTS2-not-a-slot.SAV')) 'Delete-saves mode leaves unrecognized SAV names alone.'
    Assert-True (Test-Path -LiteralPath (Join-Path $sourceApp 'PILOTS2.EXE')) 'Delete-saves mode preserves original game resources.'
    Assert-True (-not (Test-Path -LiteralPath $startMenuGroup)) 'Delete-saves uninstall removes Start menu shortcuts.'

    Start-Installer -Installer $FullInstaller -Arguments ('/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=' + (Quote-Argument $fullApp)) -AppDirectory $fullApp -LogName 'full-install.log'
    $fullHashes = Get-GamePayloadHashes -Directory $fullApp
    foreach ($relativePath in $gameFiles) {
        Assert-True ($fullHashes[$relativePath] -eq $sourceHashes[$relativePath]) "Source and Full payload hash match: $relativePath."
    }
    Start-Uninstaller -AppDirectory $fullApp -Arguments '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -LogName 'full-uninstall.log'
    Assert-True (Test-Path -LiteralPath (Join-Path $fullApp 'PILOTS2.EXE')) 'Full uninstall preserves original game data.'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $fullApp 'PILOTS2_RE_x64.EXE'))) 'Full uninstall removes owned engine binary.'
    Assert-True (-not (Test-Path -LiteralPath $startMenuGroup)) 'Full uninstall removes Start menu shortcuts.'

    if ($PSCmdlet.ParameterSetName -eq 'Iso') {
        if ((Get-FileHash -LiteralPath $isoPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $sourceFingerprintBefore) {
            throw 'The original ISO changed during the integration tests.'
        }
    }
    else {
        $payloadAfter = Get-GamePayloadHashes -Directory $SourceDirectory
        $fingerprintAfter = ($gameFiles | ForEach-Object { $_ + ':' + $payloadAfter[$_] }) -join '|'
        if ($fingerprintAfter -ne $sourceFingerprintBefore) { throw 'The installed original game directory changed during the integration tests.' }
    }
    Write-Output 'All installer integration checks passed.'
}
finally {
    if ($script:ActiveApp -and (Test-Path -LiteralPath (Join-Path $script:ActiveApp 'unins000.exe'))) {
        try { Start-Uninstaller -AppDirectory $script:ActiveApp -Arguments '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -LogName 'cleanup-uninstall.log' } catch { }
    }
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
