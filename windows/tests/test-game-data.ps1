[CmdletBinding(DefaultParameterSetName = 'Iso')]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'Iso')][string]$SourceIso,
    [Parameter(Mandatory = $true, ParameterSetName = 'Directory')][string]$SourceDirectory
)

$ErrorActionPreference = 'Stop'
$prepare = Join-Path (Split-Path $PSScriptRoot -Parent) 'scripts\prepare-game-data.ps1'
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('Pilots 2 installer тест ' + [guid]::NewGuid().ToString('N'))
$isoStage = Join-Path $testRoot 'из ISO'
$dirStage = Join-Path $testRoot 'из каталога'
New-Item -ItemType Directory -Path $testRoot | Out-Null

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "FAIL: $Message" }
    Write-Output "PASS: $Message"
}

try {
    if ($PSCmdlet.ParameterSetName -eq 'Iso') {
        & $prepare -SourceIso $SourceIso -Destination $isoStage
        $sourceStage = $isoStage
    }
    else {
        & $prepare -SourceDirectory $SourceDirectory -Destination $isoStage
        $sourceStage = $isoStage
    }

    $first = Get-Content -LiteralPath (Join-Path $isoStage 'manifest.json') -Raw | ConvertFrom-Json
    Assert-True ($first.Files.Count -eq 11) 'Ровно 11 подтверждённых игровых файлов подготовлены.'
    Assert-True ((Test-Path -LiteralPath (Join-Path $isoStage 'PILOTS2.EXE')) -and (Test-Path -LiteralPath (Join-Path $isoStage 'MOVIES2\INTRO.AVI'))) 'В staging есть PILOTS2.EXE и MOVIES2.'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $isoStage 'AUTORUN.EXE'))) 'Служебные файлы диска (AUTORUN) не попадают в игровые данные.'

    & $prepare -SourceDirectory $sourceStage -Destination $dirStage
    $second = Get-Content -LiteralPath (Join-Path $dirStage 'manifest.json') -Raw | ConvertFrom-Json
    $firstHashes = @($first.Files | Sort-Object Path | ForEach-Object { $_.Path + ':' + $_.Sha256 })
    $secondHashes = @($second.Files | Sort-Object Path | ForEach-Object { $_.Path + ':' + $_.Sha256 })
    Assert-True (($firstHashes -join '|') -eq ($secondHashes -join '|')) 'ISO и установленный каталог дают одинаковые payload-файлы.'

    $badSource = Join-Path $testRoot 'повреждённый источник'
    New-Item -ItemType Directory -Path $badSource | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $badSource 'PILOTS2.EXE'), [byte[]](0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11))
    $rejected = $false
    try { & $prepare -SourceDirectory $badSource -Destination (Join-Path $testRoot 'bad-output') }
    catch { $rejected = $true }
    Assert-True $rejected 'Повреждённый/неполный источник отклоняется.'

    Write-Output 'Все проверки подготовки игровых данных пройдены.'
}
finally {
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
