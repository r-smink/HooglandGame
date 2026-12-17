<#
.SYNOPSIS
  Generates the world: map pipeline first, then baking the chunks into Godot scenes.
#>
param([switch]$Refresh, [switch]$BakeOnly)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$mapgen = Join-Path $RepoRoot 'tools\mapgen'
$python = Join-Path $mapgen '.venv\Scripts\python.exe'
if (-not (Test-Path $python)) { throw 'Python environment missing, run tools\run_tests.ps1 once.' }
if (-not $BakeOnly) {
Push-Location $mapgen
try { & $python -m mapgen build $(if ($Refresh) { '--refresh' }) } finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw 'Map pipeline failed' }
}

Invoke-Godot 'Import project' @('--headless', '--import')
# The minimap is drawn zoomed out, so it needs mipmaps.
$import = Join-Path $RepoRoot 'game\world\generated\minimap.png.import'
$text = (Get-Content $import -Raw) -replace 'mipmaps/generate=false', 'mipmaps/generate=true' -replace 'compress/mode=0', 'compress/mode=2'
[System.IO.File]::WriteAllText($import, $text)
Invoke-Godot 'Import project' @('--headless', '--import')
Invoke-Godot 'Bake world' @('--headless', '-s', (Join-Path $PSScriptRoot 'godot_scripts\bake_world.gd'), '--', (Join-Path $BuildDir 'world'))
Write-Host 'WORLD READY' -ForegroundColor Green
