# Shared helpers, dot-sourced by the other scripts.
$RepoRoot = Split-Path $PSScriptRoot -Parent
$GodotExe = Join-Path $PSScriptRoot 'godot\Godot_v4.8-stable_win64_console.exe'
$BuildDir = Join-Path $RepoRoot 'build'

if (-not (Test-Path $GodotExe)) { throw 'Godot not found, run tools\setup_godot.ps1 first.' }

# Runs Godot on the project and fails on a bad exit code or any logged error or warning.
function Invoke-Godot([string]$Title, [string[]]$Arguments) {
    Write-Host "== $Title"
    New-Item -ItemType Directory -Force $BuildDir | Out-Null
    $log = Join-Path $BuildDir (($Title -replace '\W+', '_').ToLower() + '.log')
    if (Test-Path $log) { Remove-Item $log }
    & $GodotExe --path (Join-Path $RepoRoot 'game') --log-file $log @Arguments
    $code = $LASTEXITCODE
    if ($code -ne 0) { throw "$Title failed with exit code $code" }
    Assert-CleanLog $Title $log
}

function Assert-CleanLog([string]$Title, [string]$Log) {
    if (-not (Test-Path $Log)) { throw "$Title wrote no log file" }
    $problems = Select-String -Path $Log -Pattern '^\s*(SCRIPT |USER |SHADER )?(ERROR|WARNING):'
    if ($problems) {
        $problems | ForEach-Object { Write-Host $_.Line -ForegroundColor Red }
        throw "$Title logged errors or warnings, see $Log"
    }
}
