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

$scriptPath = Join-Path $PSScriptRoot 'windows\scripts\build.ps1'
& $scriptPath @PSBoundParameters
if ($?) { exit 0 } else { exit 1 }
