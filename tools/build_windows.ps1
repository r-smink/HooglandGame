<#
.SYNOPSIS
  Exports the Windows build to build/windows and runs its smoke test.
.PARAMETER DebugBuild
  Export a debug build, which includes debug tools.
.PARAMETER Folder
  Output folder inside build/, for building while the game is still running.
#>
param([switch]$DebugBuild, [string]$Folder = 'windows')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$outDir = Join-Path $BuildDir $Folder
$exe = Join-Path $outDir 'HooglandCity.exe'
New-Item -ItemType Directory -Force $outDir | Out-Null
Get-ChildItem $outDir -Filter 'HooglandCity*' | Remove-Item -Force

$mode = if ($DebugBuild) { '--export-debug' } else { '--export-release' }
Invoke-Godot 'Import project' @('--headless', '--import')
Invoke-Godot 'Export Windows build' @('--headless', $mode, 'Windows', $exe)
if (-not (Test-Path $exe)) { throw 'Export produced no exe' }

Write-Host '== Smoke test'
$log = Join-Path $BuildDir 'smoke_test.log'
if (Test-Path $log) { Remove-Item $log }
$run = Start-Process $exe -ArgumentList '--headless', '--log-file', "`"$log`"", '--', '--smoke-test' -PassThru
$null = $run.Handle # Keeps the exit code available after the process ends.
if (-not $run.WaitForExit(60000)) { $run.Kill(); throw 'Smoke test timed out' }
if ($run.ExitCode -ne 0) { throw "Smoke test failed with exit code $($run.ExitCode)" }
Assert-CleanLog 'Smoke test' $log

Write-Host "BUILD OK: $exe" -ForegroundColor Green
