[CmdletBinding(DefaultParameterSetName = 'Directory')]
param(
    [Parameter(Mandatory = $true)][string]$Destination,
    [Parameter(Mandatory = $true, ParameterSetName = 'Iso')][string]$SourceIso,
    [Parameter(Mandatory = $true, ParameterSetName = 'Directory')][string]$SourceDirectory,
    [string]$ErrorFile = ''
)

$ErrorActionPreference = 'Stop'
$utilityModule = Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1'
if (-not (Test-Path -LiteralPath $utilityModule -PathType Leaf)) { throw "PowerShell utility module not found: $utilityModule" }
Import-Module -Name $utilityModule -Force -ErrorAction Stop

# Комплект MOVIES2 с оригинального диска: семь AVI и три BMP. Перечень закреплён
# тем же списком, что и [Files] в installer/pilots2.iss, — staging обязан дать ровно
# те файлы, которые установщик потом спрашивает у внешнего источника.
$script:RequiredMovieFiles = @(
    'INTRO.AVI', 'START.AVI', 'FINAL.AVI',
    'NAVI.AVI', 'OAVI.AVI', 'PAVI.AVI', 'RAVI.AVI',
    'INTRO.BMP', 'START.BMP', 'FINAL.BMP'
)

function Test-Pilots2DataFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        if ($stream.Length -lt 12) { return $false }
        $dos = New-Object byte[] 2
        if ($stream.Read($dos, 0, 2) -ne 2 -or [Text.Encoding]::ASCII.GetString($dos) -ne 'MZ') { return $false }

        $stream.Position = $stream.Length - 12
        $trailer = New-Object byte[] 12
        if ($stream.Read($trailer, 0, 12) -ne 12) { return $false }

        $indexSize = [BitConverter]::ToUInt32($trailer, 0)
        $formatVersion = $trailer[7]
        $magic = [Text.Encoding]::ASCII.GetString($trailer, 8, 4)
        return ($indexSize -gt 0 -and $indexSize -le ($stream.Length - 12) -and
                $formatVersion -eq 4 -and $magic -eq '=VS=')
    }
    finally {
        $stream.Dispose()
    }
}

function Test-AviFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    $stream = [IO.File]::OpenRead($Path)
    try {
        if ($stream.Length -lt 12 -or $stream.Length -gt [uint32]::MaxValue) { return $false }
        $header = New-Object byte[] 12
        if ($stream.Read($header, 0, 12) -ne 12) { return $false }
        $declaredSize = [BitConverter]::ToUInt32($header, 4)
        return ([Text.Encoding]::ASCII.GetString($header, 0, 4) -eq 'RIFF' -and
                [Text.Encoding]::ASCII.GetString($header, 8, 4) -eq 'AVI ' -and
                $declaredSize -ge 12 -and $declaredSize -le ($stream.Length - 8))
    }
    finally {
        $stream.Dispose()
    }
}

function Test-BackdropFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    $stream = [IO.File]::OpenRead($Path)
    try {
        if ($stream.Length -lt 1078 -or $stream.Length -gt [uint32]::MaxValue) { return $false }
        $header = New-Object byte[] 54
        if ($stream.Read($header, 0, 54) -ne 54) { return $false }
        return ([Text.Encoding]::ASCII.GetString($header, 0, 2) -eq 'BM' -and
                [BitConverter]::ToUInt32($header, 2) -eq $stream.Length -and
                [BitConverter]::ToUInt32($header, 10) -eq 1078 -and
                [BitConverter]::ToUInt32($header, 14) -eq 40 -and
                [BitConverter]::ToInt32($header, 18) -eq 640 -and
                [BitConverter]::ToInt32($header, 22) -eq 480 -and
                [BitConverter]::ToUInt16($header, 26) -eq 1 -and
                [BitConverter]::ToUInt16($header, 28) -eq 8 -and
                [BitConverter]::ToUInt32($header, 30) -eq 0)
    }
    finally {
        $stream.Dispose()
    }
}

function Test-Iso9660Image {
    param([Parameter(Mandatory = $true)][string]$Path)

    $stream = [IO.File]::OpenRead($Path)
    try {
        if ($stream.Length -lt 32775) { return $false }
        $stream.Position = 32768
        $descriptor = New-Object byte[] 7
        if ($stream.Read($descriptor, 0, 7) -ne 7) { return $false }
        return ($descriptor[0] -eq 1 -and
                [Text.Encoding]::ASCII.GetString($descriptor, 1, 5) -eq 'CD001' -and
                $descriptor[6] -eq 1)
    }
    finally {
        $stream.Dispose()
    }
}

function Get-CompleteGameRoot {
    param([Parameter(Mandatory = $true)][string]$Root)

    $executables = @(Get-ChildItem -LiteralPath $Root -Filter 'PILOTS2.EXE' -File -Recurse -Force -ErrorAction Stop)
    if ($executables.Count -eq 0) {
        throw 'Источник не содержит PILOTS2.EXE.'
    }

    $complete = @()
    $hasValidDataFile = $false
    foreach ($exe in $executables) {
        if (-not (Test-Pilots2DataFile -Path $exe.FullName)) { continue }
        $hasValidDataFile = $true
        $movies = Join-Path $exe.DirectoryName 'MOVIES2'
        $missing = @()
        foreach ($name in $script:RequiredMovieFiles) {
            $file = Join-Path $movies $name
            if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
                $missing += ('MOVIES2\' + $name)
                continue
            }
            $extension = [IO.Path]::GetExtension($file).TrimStart('.').ToUpperInvariant()
            $valid = if ($extension -eq 'AVI') { Test-AviFile -Path $file } else { Test-BackdropFile -Path $file }
            if (-not $valid) { $missing += ('повреждён или имеет неподдерживаемый формат: MOVIES2\' + $name) }
        }
        if ($missing.Count -eq 0) {
            $complete += [pscustomobject]@{ GameRoot = $exe.DirectoryName; Executable = $exe.FullName }
        }
        else {
            Write-Verbose ("Неполный набор рядом с {0}: {1}" -f $exe.FullName, ($missing -join ', '))
        }
    }

    if ($complete.Count -eq 0) {
        if (-not $hasValidDataFile) {
            throw 'PILOTS2.EXE найден, но его trailer данных не соответствует формату (версия 4, магия =VS=).'
        }
        throw 'Найден PILOTS2.EXE с данными игры, но отсутствуют или повреждены обязательные AVI/BMP в каталоге MOVIES2.'
    }
    if ($complete.Count -gt 1) {
        throw 'В источнике найдено несколько полных копий игры. Укажите каталог непосредственно с нужной копией.'
    }
    return $complete[0].GameRoot
}

function Get-IsoRoot {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Iso9660Image -Path $Path)) {
        throw 'Файл не является поддерживаемым ISO9660-образом.'
    }

    $image = Get-DiskImage -ImagePath $Path -ErrorAction SilentlyContinue
    $mountedHere = $false
    if (-not $image -or -not $image.Attached) {
        $image = Mount-DiskImage -ImagePath $Path -Access ReadOnly -PassThru
        $mountedHere = $true
    }

    try {
        $volume = @($image | Get-Volume | Where-Object { $_.FileSystem -eq 'CDFS' -and $_.DriveLetter } | Select-Object -First 1)
        if ($volume.Count -eq 0) {
            throw 'Windows смонтировала образ, но том CDFS с буквой диска не найден.'
        }
        return [pscustomobject]@{ Root = ($volume[0].DriveLetter + ':\'); ImagePath = $Path; MountedHere = $mountedHere }
    }
    catch {
        if ($mountedHere) { Dismount-DiskImage -ImagePath $Path -ErrorAction SilentlyContinue | Out-Null }
        throw
    }
}

function Write-GameDataStage {
    param(
        [Parameter(Mandatory = $true)][string]$GameRoot,
        [Parameter(Mandatory = $true)][string]$OutputDirectory,
        [Parameter(Mandatory = $true)][string]$SourceKind
    )

    if (Test-Path -LiteralPath $OutputDirectory) {
        $existing = @(Get-ChildItem -LiteralPath $OutputDirectory -Force -ErrorAction Stop)
        if ($existing.Count -gt 0) { throw "Каталог staging уже существует и не пуст: $OutputDirectory" }
    }
    else {
        New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    }

    $payload = @(
        [pscustomobject]@{ RelativePath = 'PILOTS2.EXE'; SourcePath = (Join-Path $GameRoot 'PILOTS2.EXE') }
    )
    foreach ($name in $script:RequiredMovieFiles) {
        $relative = Join-Path 'MOVIES2' $name
        $payload += [pscustomobject]@{ RelativePath = $relative; SourcePath = (Join-Path (Join-Path $GameRoot 'MOVIES2') $name) }
    }

    $manifestFiles = @()
    foreach ($entry in $payload) {
        $destination = Join-Path $OutputDirectory $entry.RelativePath
        $destinationParent = Split-Path -Parent $destination
        if (-not (Test-Path -LiteralPath $destinationParent)) {
            New-Item -ItemType Directory -Path $destinationParent -Force | Out-Null
        }
        Copy-Item -LiteralPath $entry.SourcePath -Destination $destination
        $sourceHash = (Get-FileHash -LiteralPath $entry.SourcePath -Algorithm SHA256).Hash.ToLowerInvariant()
        $destinationHash = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($sourceHash -ne $destinationHash) { throw "Контрольная сумма изменилась при копировании: $($entry.RelativePath)" }
        $manifestFiles += [pscustomobject]@{
            Path   = ($entry.RelativePath -replace '\\', '/')
            Length = (Get-Item -LiteralPath $destination).Length
            Sha256 = $destinationHash
        }
    }

    $manifest = [pscustomobject]@{
        SchemaVersion = 1
        SourceKind    = $SourceKind
        Files         = $manifestFiles
    }
    $manifestPath = Join-Path $OutputDirectory 'manifest.json'
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 4), $utf8)
    return $manifest
}

$diskImageToUnmount = $false
$mountedIsoPath = ''
try {
    if ($PSCmdlet.ParameterSetName -eq 'Iso') {
        if (-not (Test-Path -LiteralPath $SourceIso -PathType Leaf)) { throw "ISO не найден: $SourceIso" }
        $mounted = Get-IsoRoot -Path (Resolve-Path -LiteralPath $SourceIso).Path
        $diskImageToUnmount = $mounted.MountedHere
        $mountedIsoPath = $mounted.ImagePath
        $gameRoot = Get-CompleteGameRoot -Root $mounted.Root
        $sourceKind = 'ISO'
    }
    else {
        if (-not (Test-Path -LiteralPath $SourceDirectory -PathType Container)) { throw "Каталог игры не найден: $SourceDirectory" }
        $resolvedSource = (Resolve-Path -LiteralPath $SourceDirectory).Path.TrimEnd('\')
        $resolvedDestination = [IO.Path]::GetFullPath($Destination).TrimEnd('\')
        if ($resolvedDestination.StartsWith($resolvedSource + '\', [StringComparison]::OrdinalIgnoreCase) -or
            $resolvedDestination.Equals($resolvedSource, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Каталог staging не может находиться внутри исходной установленной игры.'
        }
        $gameRoot = Get-CompleteGameRoot -Root $resolvedSource
        $sourceKind = 'Directory'
    }

    $manifest = Write-GameDataStage -GameRoot $gameRoot -OutputDirectory ([IO.Path]::GetFullPath($Destination)) -SourceKind $sourceKind
    Write-Output ("Подготовлено файлов: {0}; источник: {1}; staging: {2}" -f $manifest.Files.Count, $sourceKind, [IO.Path]::GetFullPath($Destination))
}
catch {
    $message = $_.Exception.Message
    if ($ErrorFile) {
        try {
            $errorParent = Split-Path -Parent $ErrorFile
            if ($errorParent -and -not (Test-Path -LiteralPath $errorParent)) { New-Item -ItemType Directory -Path $errorParent -Force | Out-Null }
            [IO.File]::WriteAllText($ErrorFile, $message, (New-Object System.Text.UTF8Encoding($false)))
        }
        catch { }
    }
    [Console]::Error.WriteLine($message)
    throw
}
finally {
    if ($diskImageToUnmount -and $mountedIsoPath) {
        Dismount-DiskImage -ImagePath $mountedIsoPath -ErrorAction SilentlyContinue | Out-Null
    }
}
