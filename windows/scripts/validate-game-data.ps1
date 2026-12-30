[CmdletBinding(DefaultParameterSetName = 'Directory')]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'Iso')][string]$SourceIso,
    [Parameter(Mandatory = $true, ParameterSetName = 'Directory')][string]$SourceDirectory,
    [string]$ReportPath = ''
)

$ErrorActionPreference = 'Stop'
$worker = Join-Path $env:TEMP ('pilots2-validation-' + [guid]::NewGuid().ToString('N'))
$destination = Join-Path $worker 'game'
$manifest = Join-Path $destination 'manifest.json'
New-Item -ItemType Directory -Path $worker | Out-Null
try {
    $prepare = Join-Path $PSScriptRoot 'prepare-game-data.ps1'
    if ($PSCmdlet.ParameterSetName -eq 'Iso') {
        & $prepare -SourceIso $SourceIso -Destination $destination -ErrorFile (Join-Path $worker 'error.txt')
    }
    else {
        & $prepare -SourceDirectory $SourceDirectory -Destination $destination -ErrorFile (Join-Path $worker 'error.txt')
    }
    $result = Get-Content -LiteralPath $manifest -Raw | ConvertFrom-Json
    if ($result.Files.Count -ne 11) { throw "Ожидалось 11 игровых файлов, найдено $($result.Files.Count)." }
    $result.Files | Format-Table Path, Length, Sha256 -AutoSize
    if ($ReportPath) {
        $report = [pscustomobject]@{ SourceKind = $result.SourceKind; Files = $result.Files }
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        [IO.File]::WriteAllText([IO.Path]::GetFullPath($ReportPath), ($report | ConvertTo-Json -Depth 5), $utf8)
    }
    Write-Output ("Проверка завершена успешно: {0} файлов." -f $result.Files.Count)
}
finally {
    if (Test-Path -LiteralPath $worker) { Remove-Item -LiteralPath $worker -Recurse -Force }
}
