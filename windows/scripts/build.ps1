[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidateSet('Source', 'Full')][string]$Mode,
    [string]$SourceIso = '',
    [string]$SourceDirectory = '',
    [switch]$DownloadIso,
    [string]$DownloadUrl = '',
    [string]$Sha256 = '',
    [string]$ISCCPath = '',
    [string]$OutputDirectory = ''
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$versionPath = Join-Path $repo 'VERSION'
$engineConfigPath = Join-Path $PSScriptRoot '..\config\engine.psd1'
$prepareScript = Join-Path $PSScriptRoot 'prepare-game-data.ps1'
$downloadScript = Join-Path $PSScriptRoot 'download-game-data.ps1'
$installerScript = Join-Path $repo 'windows\installer\pilots2.iss'

if (-not (Test-Path -LiteralPath $versionPath -PathType Leaf)) { throw "Не найден источник версии: $versionPath" }
$version = (Get-Content -LiteralPath $versionPath -Raw).Trim()
if ($version -notmatch '^\d+\.\d+$') { throw "VERSION должен иметь формат N.N (например 1.0), получено: '$version'" }

$engineConfig = Import-PowerShellDataFile -Path $engineConfigPath
if ($engineConfig.Version -notmatch '^\d+\.\d+$' -or $engineConfig.AssetName -ne "pilots2-re_$($engineConfig.Version)_windows_amd64.zip") {
    throw 'Конфигурация закреплённого архива Pilots 2 некорректна.'
}
if ($engineConfig.Sha256 -notmatch '^(?i)[0-9a-f]{64}$' -or $engineConfig.SizeBytes -le 0) {
    throw 'Для бинарного архива движка должны быть заданы размер и SHA256.'
}

$hasIso = -not [string]::IsNullOrWhiteSpace($SourceIso)
$hasDirectory = -not [string]::IsNullOrWhiteSpace($SourceDirectory)
$hasDownload = $DownloadIso -or -not [string]::IsNullOrWhiteSpace($DownloadUrl)
$sourceCount = 0
foreach ($specified in @($hasIso, $hasDirectory, $hasDownload)) {
    if ($specified) { $sourceCount++ }
}
if ($sourceCount -gt 1) {
    throw 'Укажите только один источник игровых данных: -SourceIso, -SourceDirectory или -DownloadIso/-DownloadUrl.'
}
if ($Mode -eq 'Source' -and ($hasIso -or $hasDirectory -or $hasDownload -or $Sha256)) {
    throw 'Source Installer не принимает и не загружает оригинальные игровые данные.'
}
if ($Mode -eq 'Full' -and -not ($hasIso -or $hasDirectory -or $hasDownload)) {
    throw 'Для Full требуется -SourceIso, -SourceDirectory или -DownloadIso/-DownloadUrl.'
}
if ($Sha256 -and -not $hasDownload) { throw '-Sha256 применяется только к URL-загрузке ISO.' }

if (-not $OutputDirectory) { $OutputDirectory = Join-Path $repo 'dist\windows' }
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null

if (-not $ISCCPath) {
    $command = Get-Command ISCC.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { $ISCCPath = $command.Source }
    else {
        $candidates = @(
            (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 7\ISCC.exe'),
            (Join-Path $env:ProgramFiles 'Inno Setup 7\ISCC.exe')
        )
        $ISCCPath = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
    }
}
if (-not $ISCCPath -or -not (Test-Path -LiteralPath $ISCCPath -PathType Leaf)) {
    throw 'Не найден Inno Setup Compiler 7.1.1. Установите закреплённую версию или передайте -ISCCPath.'
}
$ISCCPath = (Resolve-Path -LiteralPath $ISCCPath).Path
$innoVersionOutput = & $ISCCPath --version 2>&1
if ($LASTEXITCODE -ne 0) { throw "Не удалось определить версию Inno Setup: $ISCCPath" }
$innoVersion = (@($innoVersionOutput) | Select-Object -First 1).ToString().Trim()
if ($innoVersion -ne '7.1.1') {
    throw "Ожидался Inno Setup 7.1.1, обнаружен '$innoVersion' в $ISCCPath."
}

$buildRoot = Join-Path $repo 'build'
$cacheDirectory = Join-Path $buildRoot 'cache'
New-Item -ItemType Directory -Path $cacheDirectory -Force | Out-Null
$stagingRoot = Join-Path (Join-Path $buildRoot 'staging') ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stagingRoot -Force | Out-Null
$engineArchive = Join-Path $cacheDirectory ($engineConfig.AssetName -replace '\.zip$', ('-' + $engineConfig.Sha256.Substring(0, 16) + '.zip'))
$engineStage = Join-Path $stagingRoot 'engine'
$gameStage = Join-Path $stagingRoot 'game'
$zipExtract = Join-Path $stagingRoot 'engine-archive'

function Get-PeMachine {
    param([Parameter(Mandatory = $true)][string]$Path)

    $stream = [IO.File]::OpenRead($Path)
    try {
        if ($stream.Length -lt 64) { throw "Файл слишком мал для PE: $Path" }
        $stream.Position = 0x3c
        $offsetBytes = New-Object byte[] 4
        if ($stream.Read($offsetBytes, 0, 4) -ne 4) { throw "Не удалось прочитать PE offset: $Path" }
        $peOffset = [BitConverter]::ToUInt32($offsetBytes, 0)
        if ($peOffset -gt ($stream.Length - 6)) { throw "PE offset вне файла: $Path" }
        $stream.Position = $peOffset
        $header = New-Object byte[] 6
        if ($stream.Read($header, 0, 6) -ne 6 -or [Text.Encoding]::ASCII.GetString($header, 0, 4) -ne "PE`0`0") {
            throw "Неверная сигнатура PE: $Path"
        }
        return [BitConverter]::ToUInt16($header, 4)
    }
    finally { $stream.Dispose() }
}

try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (-not (Test-Path -LiteralPath $engineArchive -PathType Leaf)) {
        $downloadTemp = $engineArchive + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $engineConfig.DownloadUrl -OutFile $downloadTemp -MaximumRedirection 10 -UseBasicParsing
            $item = Get-Item -LiteralPath $downloadTemp
            if ($item.Length -ne $engineConfig.SizeBytes) { throw "Размер архива движка не совпал: ожидалось $($engineConfig.SizeBytes), получено $($item.Length)." }
            $hash = (Get-FileHash -LiteralPath $downloadTemp -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($hash -ne $engineConfig.Sha256) { throw "SHA256 архива движка не совпал: $hash" }
            [IO.File]::Move($downloadTemp, $engineArchive)
        }
        finally { if (Test-Path -LiteralPath $downloadTemp) { Remove-Item -LiteralPath $downloadTemp -Force -ErrorAction SilentlyContinue } }
    }
    else {
        $cachedItem = Get-Item -LiteralPath $engineArchive
        $cachedHash = (Get-FileHash -LiteralPath $engineArchive -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($cachedItem.Length -ne $engineConfig.SizeBytes -or $cachedHash -ne $engineConfig.Sha256) {
            throw "Кешированный бинарный архив движка повреждён; он оставлен без изменений: $engineArchive"
        }
    }

    $archive = [IO.Compression.ZipFile]::OpenRead($engineArchive)
    try {
        $entryNames = @($archive.Entries | ForEach-Object { $_.FullName })
        foreach ($required in @($engineConfig.Executable, $engineConfig.RuntimeDll, $engineConfig.Readme, $engineConfig.License)) {
            if ($entryNames -cnotcontains $required) { throw "В проверенном архиве движка отсутствует ожидаемый файл: $required" }
        }
        New-Item -ItemType Directory -Path $engineStage -Force | Out-Null
        foreach ($required in @($engineConfig.Executable, $engineConfig.RuntimeDll, $engineConfig.Readme, $engineConfig.License)) {
            $entry = $archive.GetEntry($required)
            $destination = Join-Path $engineStage $required
            $sourceStream = $entry.Open()
            $destinationStream = [IO.File]::Create($destination)
            try { $sourceStream.CopyTo($destinationStream) }
            finally { $destinationStream.Dispose(); $sourceStream.Dispose() }
        }
    }
    finally { $archive.Dispose() }

    foreach ($binary in @($engineConfig.Executable, $engineConfig.RuntimeDll)) {
        $path = Join-Path $engineStage $binary
        if ((Get-PeMachine -Path $path) -ne 0x8664) { throw "$binary не является PE x64." }
    }

    $noticeName = 'pilots2-re_' + $engineConfig.Version + '_NOTICE-' + $engineConfig.NoticeSha256.Substring(0, 16) + '.md'
    $noticeCache = Join-Path $cacheDirectory $noticeName
    if (-not (Test-Path -LiteralPath $noticeCache -PathType Leaf)) {
        $noticeTemp = $noticeCache + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $engineConfig.NoticeUrl -OutFile $noticeTemp -MaximumRedirection 10 -UseBasicParsing
            $noticeItem = Get-Item -LiteralPath $noticeTemp
            $noticeHash = (Get-FileHash -LiteralPath $noticeTemp -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($noticeItem.Length -ne $engineConfig.NoticeBytes -or $noticeHash -ne $engineConfig.NoticeSha256) {
                throw 'NOTICE.md from the pinned engine tag did not match the expected size/SHA256.'
            }
            [IO.File]::Move($noticeTemp, $noticeCache)
        }
        finally { if (Test-Path -LiteralPath $noticeTemp) { Remove-Item -LiteralPath $noticeTemp -Force -ErrorAction SilentlyContinue } }
    }
    else {
        $noticeItem = Get-Item -LiteralPath $noticeCache
        $noticeHash = (Get-FileHash -LiteralPath $noticeCache -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($noticeItem.Length -ne $engineConfig.NoticeBytes -or $noticeHash -ne $engineConfig.NoticeSha256) {
            throw "Pinned NOTICE cache is corrupt and was left untouched: $noticeCache"
        }
    }
    Copy-Item -LiteralPath $noticeCache -Destination (Join-Path $engineStage 'NOTICE.md')

    if ($Mode -eq 'Full') {
        if ($hasDownload) {
            # Ссылка на ISO второй игры в проекте не закреплена: старая ссылка old-games
            # первой игры прошла бы проверку только с ошибкой (там другие данные).
            # Указывайте ссылку явно.
            if (-not $DownloadUrl) {
                throw 'Для загрузки ISO укажите -DownloadUrl: ссылка на образ «Братья Пилоты 2» в проекте не закреплена.'
            }
            $url = $DownloadUrl
            $downloadArgs = @('-Url', $url, '-CacheDirectory', (Join-Path $cacheDirectory 'game-data'))
            if ($Sha256) { $downloadArgs += @('-Sha256', $Sha256) }
            $resolvedIsoOutput = & $downloadScript @downloadArgs
            $resolvedIsoPath = @($resolvedIsoOutput | Where-Object { $_ -is [string] -and $_.Trim() } | Select-Object -Last 1)
            if ($resolvedIsoPath.Count -eq 0) { throw 'Скрипт загрузки не вернул путь к ISO.' }
            $SourceIso = $resolvedIsoPath[0].Trim()
            if (-not (Test-Path -LiteralPath $SourceIso -PathType Leaf)) { throw 'Скрипт загрузки вернул несуществующий путь к ISO.' }
            $hasIso = $true
            $hasDirectory = $false
        }
        if ($hasIso) {
            & $prepareScript -SourceIso $SourceIso -Destination $gameStage
        }
        else {
            & $prepareScript -SourceDirectory $SourceDirectory -Destination $gameStage
        }
    }

    if (-not (Test-Path -LiteralPath $installerScript -PathType Leaf)) { throw "Не найден сценарий Inno Setup: $installerScript" }
    $oldEnv = @{}
    $buildEnvironment = @{
        PILOTS_BUILD_VERSION     = $version
        PILOTS_BUILD_ENGINE_DIR  = $engineStage
        PILOTS_BUILD_GAME_DIR    = $gameStage
        PILOTS_BUILD_OUTPUT_DIR  = $OutputDirectory
    }
    foreach ($name in $buildEnvironment.Keys) {
        $oldEnv[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $buildEnvironment[$name], 'Process')
    }
    try {
        $compilerArgs = @()
        if ($Mode -eq 'Full') { $compilerArgs += '/DFullInstaller' }
        $compilerArgs += $installerScript
        & $ISCCPath @compilerArgs
        if ($LASTEXITCODE -ne 0) { throw "ISCC завершился с кодом $LASTEXITCODE." }
    }
    finally {
        foreach ($name in $buildEnvironment.Keys) {
            [Environment]::SetEnvironmentVariable($name, $oldEnv[$name], 'Process')
        }
    }

    $versionedName = "Pilots2-Setup-$Mode-$version.exe"
    $versionedPath = Join-Path $OutputDirectory $versionedName
    if (-not (Test-Path -LiteralPath $versionedPath -PathType Leaf)) { throw "ISCC не создал ожидаемый установщик: $versionedPath" }
    $setupInfo = Get-Item -LiteralPath $versionedPath
    if ($setupInfo.Length -lt 1MB) { throw "Итоговый установщик имеет подозрительно малый размер: $($setupInfo.Length) байт." }
    $setupHash = (Get-FileHash -LiteralPath $versionedPath -Algorithm SHA256).Hash.ToLowerInvariant()

    $stableName = "Pilots2-Setup-$Mode.exe"
    $stablePath = Join-Path $OutputDirectory $stableName
    Copy-Item -LiteralPath $versionedPath -Destination $stablePath -Force
    $stableHash = (Get-FileHash -LiteralPath $stablePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($stableHash -ne $setupHash) { throw 'Контрольная сумма стабильной копии установщика не совпадает.' }

    $sumName = if ($Mode -eq 'Source') { 'SHA256SUMS.txt' } else { "SHA256SUMS-Full-$version.txt" }
    $sumPath = Join-Path $OutputDirectory $sumName
    if ($Mode -eq 'Source') {
        $sumLines = @("$setupHash  $versionedName")
    }
    else {
        $sumLines = @("$setupHash  $stableName", "$setupHash  $versionedName")
    }
    [IO.File]::WriteAllLines($sumPath, $sumLines, (New-Object System.Text.UTF8Encoding($false)))

    [pscustomobject]@{
        Mode            = $Mode
        ProjectVersion  = $version
        EngineVersion   = $engineConfig.Version
        InnoSetup       = $innoVersion
        Installer       = $stablePath
        Versioned       = $versionedPath
        SizeBytes       = $setupInfo.Length
        Sha256          = $setupHash
        SourceGameData  = ($Mode -eq 'Full')
    } | Format-List
}
finally {
    if (Test-Path -LiteralPath $stagingRoot) { Remove-Item -LiteralPath $stagingRoot -Recurse -Force }
}
