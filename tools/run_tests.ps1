<#
.SYNOPSIS
  Runs all checks: project import, GDScript tests (GUT) and map pipeline tests (pytest).
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

Invoke-Godot 'Import project' @('--headless', '--import')
Invoke-Godot 'GDScript tests' @('--headless', '--fixed-fps', '60', '-s', 'res://addons/gut/gut_cmdln.gd', '-gconfig=res://.gutconfig.json', '-gexit')

Write-Host '== Map pipeline tests'
$mapgen = Join-Path $RepoRoot 'tools\mapgen'
$python = Join-Path $mapgen '.venv\Scripts\python.exe'
if (-not (Test-Path $python)) {
    & python -m venv (Join-Path $mapgen '.venv')
    & $python -m pip install -q --disable-pip-version-check -r (Join-Path $mapgen 'requirements.txt')
    if ($LASTEXITCODE -ne 0) { throw 'Installing Python packages failed' }
}
Push-Location $mapgen
try { & $python -m pytest -q } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw 'Map pipeline tests failed' }

Write-Host 'ALL CHECKS PASSED' -ForegroundColor Green
