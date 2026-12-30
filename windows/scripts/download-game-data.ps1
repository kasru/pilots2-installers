[CmdletBinding()]
param(
    [string]$Url = '',
    [Parameter(Mandatory = $true)][string]$CacheDirectory,
    [string]$Sha256 = '',
    [string]$SevenZip = ''
)

$ErrorActionPreference = 'Stop'
$utilityModule = Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1'
if (-not (Test-Path -LiteralPath $utilityModule -PathType Leaf)) { throw "PowerShell utility module not found: $utilityModule" }
Import-Module -Name $utilityModule -Force -ErrorAction Stop
$maximumDownloadBytes = 2GB
$defaultSevenZipCandidates = @(
    (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe'),
    (Join-Path $env:ProgramFiles '7-Zip\7z.exe')
)

function Test-Iso9660Image {
    param([string]$Path)
    $stream = [IO.File]::OpenRead($Path)
    try {
        if ($stream.Length -lt 32775) { return $false }
        $stream.Position = 32768
        $descriptor = New-Object byte[] 7
        return ($stream.Read($descriptor, 0, 7) -eq 7 -and $descriptor[0] -eq 1 -and
                [Text.Encoding]::ASCII.GetString($descriptor, 1, 5) -eq 'CD001' -and $descriptor[6] -eq 1)
    }
    finally { $stream.Dispose() }
}

function Test-CompleteGameIso {
    param([Parameter(Mandatory = $true)][string]$Path)

    $prepareScript = Join-Path $PSScriptRoot 'prepare-game-data.ps1'
    $validationRoot = Join-Path $env:TEMP ('.pilots2-download-validation-' + [guid]::NewGuid().ToString('N'))
    $destination = Join-Path $validationRoot 'game'
    New-Item -ItemType Directory -Path $validationRoot | Out-Null
    try {
        & $prepareScript -SourceIso $Path -Destination $destination -ErrorFile (Join-Path $validationRoot 'error.txt') | Out-Null
        return $true
    }
    catch {
        Write-Verbose ("ISO does not contain a complete supported Pilots 2 game: {0}" -f $_.Exception.Message)
        return $false
    }
    finally {
        if (Test-Path -LiteralPath $validationRoot) { Remove-Item -LiteralPath $validationRoot -Recurse -Force }
    }
}

function Invoke-HttpDownload {
    param([Uri]$Uri, [string]$Destination)

    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $true
    $client = [System.Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromMinutes(30)
    try {
        $client.DefaultRequestHeaders.UserAgent.ParseAdd('Pilots2-Installer/1.0')
        $response = $client.GetAsync($Uri, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
        try {
            if (-not $response.IsSuccessStatusCode) {
                throw ("HTTP {0} {1} for {2}" -f [int]$response.StatusCode, $response.ReasonPhrase, $Uri.AbsoluteUri)
            }
            $length = $response.Content.Headers.ContentLength
            if ($null -ne $length -and $length -gt $maximumDownloadBytes) { throw "Ответ превышает допустимый размер $maximumDownloadBytes байт." }
            $input = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            $output = [IO.File]::Create($Destination)
            $buffer = New-Object byte[] 81920
            [long]$received = 0
            try {
                while (($read = $input.Read($buffer, 0, $buffer.Length)) -gt 0) {
                    $received += $read
                    if ($received -gt $maximumDownloadBytes) { throw "Загрузка превысила допустимый размер $maximumDownloadBytes байт." }
                    $output.Write($buffer, 0, $read)
                }
            }
            finally {
                $output.Dispose()
                $input.Dispose()
            }
            if ($received -eq 0) { throw 'Сервер вернул пустой ответ.' }
            if ($null -ne $length -and $received -ne $length) { throw "Загрузка прервана: ожидалось $length байт, получено $received." }
            return [pscustomobject]@{
                Length      = $received
                ContentType = if ($response.Content.Headers.ContentType) { $response.Content.Headers.ContentType.MediaType } else { '' }
                FinalUri    = $response.RequestMessage.RequestUri
            }
        }
        finally { $response.Dispose() }
    }
    finally {
        $client.Dispose()
        $handler.Dispose()
    }
}

function Get-DownloadLinkFromPage {
    param([string]$Html, [Uri]$PageUri)

    $matches = [regex]::Matches($Html, '(?is)<a\b[^>]*?\bhref\s*=\s*(?:"(?<url>[^"]+)"|''(?<url>[^'']+)''|(?<url>[^\s>]+))[^>]*>')
    $links = @()
    foreach ($match in $matches) {
        $href = [Net.WebUtility]::HtmlDecode($match.Groups['url'].Value)
        if ([string]::IsNullOrWhiteSpace($href)) { continue }
        try { $candidate = New-Object Uri($PageUri, $href) } catch { continue }
        if ($candidate.Scheme -notin @('http', 'https')) { continue }
        $extension = [IO.Path]::GetExtension($candidate.AbsolutePath)
        if ($extension -in @('.rar', '.iso')) { $links += $candidate }
    }
    if ($links.Count -eq 0) {
        throw 'Страница URL не содержит прямой ссылки на ISO/RAR. CAPTCHA и другие защиты не обходятся; используйте локальный ISO.'
    }
    $preferred = @($links | Where-Object { $_.AbsolutePath -match '(?i)ISO\.(rar|iso)$' })
    if ($preferred.Count -gt 0) { return $preferred[0] }
    return $links[0]
}

function Resolve-SevenZip {
    if ($SevenZip) {
        if (-not (Test-Path -LiteralPath $SevenZip -PathType Leaf)) { throw "7-Zip не найден: $SevenZip" }
        return (Resolve-Path -LiteralPath $SevenZip).Path
    }
    $command = Get-Command 7z.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { return $command.Source }
    foreach ($candidate in $defaultSevenZipCandidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { return $candidate }
    }
    throw 'Для распаковки RAR нужен локально установленный 7-Zip CLI. Автоматическая загрузка и установка экстрактора не выполняется.'
}

function Write-AtomicJson {
    param([string]$Path, [object]$Value)
    $temp = $Path + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        [IO.File]::WriteAllText($temp, ($Value | ConvertTo-Json -Depth 4), $utf8)
        if (Test-Path -LiteralPath $Path) {
            $backup = $Path + '.' + [guid]::NewGuid().ToString('N') + '.old'
            [IO.File]::Replace($temp, $Path, $backup, $true)
            Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue
        }
        else { [IO.File]::Move($temp, $Path) }
    }
    finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue } }
}

if (-not $Url) { throw 'Укажите -Url: ссылка на ISO «Братья Пилоты 2» в проекте не закреплена.' }
if ($Url -notmatch '^https?://') { throw 'URL должен использовать HTTP или HTTPS.' }
if ($Sha256 -and $Sha256 -notmatch '^(?i)[0-9a-f]{64}$') { throw 'SHA256 должен состоять из 64 hex-символов.' }
if ($Url -match '^http://' -and -not $Sha256) { Write-Warning 'HTTP не защищает ISO от подмены; укажите -Sha256 или используйте HTTPS.' }
if (-not (Test-Path -LiteralPath $CacheDirectory)) { New-Item -ItemType Directory -Path $CacheDirectory -Force | Out-Null }
$CacheDirectory = (Resolve-Path -LiteralPath $CacheDirectory).Path
$manifestPath = Join-Path $CacheDirectory 'download-cache.json'

if (Test-Path -LiteralPath $manifestPath) {
    try {
        $cached = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
        $cachedIso = Join-Path $CacheDirectory $cached.FileName
        if ($cached.Url -eq $Url -and (Test-Path -LiteralPath $cachedIso -PathType Leaf) -and
            (-not $Sha256 -or $cached.Sha256 -eq $Sha256.ToLowerInvariant()) -and
            (Test-Iso9660Image -Path $cachedIso)) {
            $actual = (Get-FileHash -LiteralPath $cachedIso -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actual -eq $cached.Sha256 -and (-not $Sha256 -or $actual -eq $Sha256.ToLowerInvariant()) -and
                (Test-CompleteGameIso -Path $cachedIso)) {
                Write-Output $cachedIso
                return
            }
        }
    }
    catch { Write-Verbose "Кеш метаданных повреждён или устарел; старые файлы не изменяются." }
}

$work = Join-Path $CacheDirectory ('.download-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $firstResponse = Join-Path $work 'response.bin'
    $responseInfo = Invoke-HttpDownload -Uri ([Uri]$Url) -Destination $firstResponse
    $assetPath = $firstResponse
    $assetUri = $responseInfo.FinalUri

    if (-not (Test-Iso9660Image -Path $assetPath)) {
        $isHtml = $responseInfo.ContentType -match '(?i)text/html|application/xhtml' 
        if (-not $isHtml) {
            $sample = New-Object byte[] ([Math]::Min(512, [int](Get-Item -LiteralPath $assetPath).Length))
            $fs = [IO.File]::OpenRead($assetPath)
            try { $null = $fs.Read($sample, 0, $sample.Length) } finally { $fs.Dispose() }
            $isHtml = [Text.Encoding]::ASCII.GetString($sample) -match '(?is)<!doctype\s+html|<html\b'
        }
        if (-not $isHtml) {
            $extension = [IO.Path]::GetExtension($assetUri.AbsolutePath)
            if ($extension -ne '.rar') { throw "Ответ не является ISO и не является HTML/RAR (Content-Type: $($responseInfo.ContentType))." }
        }
        else {
            $html = [IO.File]::ReadAllText($assetPath, [Text.Encoding]::UTF8)
            $assetUri = Get-DownloadLinkFromPage -Html $html -PageUri $assetUri
            $assetPath = Join-Path $work 'downloaded-asset.bin'
            $responseInfo = Invoke-HttpDownload -Uri $assetUri -Destination $assetPath
            if (Test-Iso9660Image -Path $assetPath) {
                # The page may link directly to an ISO.
            }
            elseif ([IO.Path]::GetExtension($assetUri.AbsolutePath) -ne '.rar') {
                throw "Ссылка со страницы вернула неподдерживаемый формат: $($assetUri.AbsoluteUri)"
            }
        }
    }

    $isoPath = $assetPath
    if (-not (Test-Iso9660Image -Path $isoPath)) {
        $sevenZipPath = Resolve-SevenZip
        $testOutput = & $sevenZipPath t $assetPath 2>&1
        if ($LASTEXITCODE -ne 0) { throw "7-Zip не смог проверить архив RAR: $($testOutput -join ' ')" }
        $extractDirectory = Join-Path $work 'rar-extracted'
        New-Item -ItemType Directory -Path $extractDirectory | Out-Null
        $extractOutput = & $sevenZipPath x '-y' ("-o$extractDirectory") $assetPath 2>&1
        if ($LASTEXITCODE -ne 0) { throw "7-Zip не смог извлечь ISO из RAR: $($extractOutput -join ' ')" }
        $isoCandidates = @(Get-ChildItem -LiteralPath $extractDirectory -Filter '*.iso' -File -Recurse -ErrorAction Stop)
        if ($isoCandidates.Count -ne 1) { throw "В RAR ожидался один ISO, найдено: $($isoCandidates.Count)." }
        $isoPath = $isoCandidates[0].FullName
    }

    if (-not (Test-Iso9660Image -Path $isoPath)) { throw 'Извлечённый файл не проходит проверку ISO9660.' }
    $actualSha = (Get-FileHash -LiteralPath $isoPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($Sha256 -and $actualSha -ne $Sha256.ToLowerInvariant()) { throw "SHA256 ISO не совпадает: ожидалось $Sha256, получено $actualSha." }
    if (-not (Test-CompleteGameIso -Path $isoPath)) { throw 'Downloaded ISO failed the full game-data validation; it was not added to the cache.' }

    $targetName = 'original-' + $actualSha + '.iso'
    $targetPath = Join-Path $CacheDirectory $targetName
    if (Test-Path -LiteralPath $targetPath) {
        $existingHash = (Get-FileHash -LiteralPath $targetPath -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($existingHash -ne $actualSha -or -not (Test-Iso9660Image -Path $targetPath)) {
            Write-Warning "В кеше найден повреждённый файл с целевым именем; он оставлен без изменений: $targetPath"
            $targetName = 'original-' + $actualSha + '-' + [guid]::NewGuid().ToString('N') + '.iso'
            $targetPath = Join-Path $CacheDirectory $targetName
        }
    }
    else {
        $cacheTemp = Join-Path $CacheDirectory ('.iso-' + [guid]::NewGuid().ToString('N') + '.tmp')
        try {
            Copy-Item -LiteralPath $isoPath -Destination $cacheTemp
            if ((Get-FileHash -LiteralPath $cacheTemp -Algorithm SHA256).Hash.ToLowerInvariant() -ne $actualSha) {
                throw 'Контрольная сумма ISO изменилась при помещении в кеш.'
            }
            [IO.File]::Move($cacheTemp, $targetPath)
        }
        finally { if (Test-Path -LiteralPath $cacheTemp) { Remove-Item -LiteralPath $cacheTemp -Force -ErrorAction SilentlyContinue } }
    }

    $metadata = [pscustomobject]@{ Url = $Url; FileName = $targetName; Sha256 = $actualSha; SizeBytes = (Get-Item -LiteralPath $targetPath).Length }
    Write-AtomicJson -Path $manifestPath -Value $metadata
    Write-Output $targetPath
}
finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
}
