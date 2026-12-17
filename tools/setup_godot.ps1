<#
.SYNOPSIS
  Installs the pinned Godot version and Windows export templates into tools/godot.
.DESCRIPTION
  Runs in self-contained mode, so nothing is written to the system or user profile.
  Safe to run again: finished steps are skipped.
#>
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$Version = '4.8'
$Tag = "$Version-stable"
$Base = "https://github.com/godotengine/godot/releases/download/$Tag"
$GodotDir = Join-Path $PSScriptRoot 'godot'
$Downloads = Join-Path $GodotDir 'downloads'
$Templates = Join-Path $GodotDir "editor_data\export_templates\$Version.stable"
$Console = Join-Path $GodotDir "Godot_v${Tag}_win64_console.exe"

New-Item -ItemType Directory -Force $Downloads, $Templates | Out-Null
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-VerifiedFile([string]$Name) {
    $target = Join-Path $Downloads $Name
    $sums = Join-Path $Downloads 'SHA512-SUMS.txt'
    if (-not (Test-Path $sums)) {
        & curl.exe -fsSL --retry 3 -o $sums "$Base/SHA512-SUMS.txt"
        if ($LASTEXITCODE -ne 0) { throw 'Download of SHA512-SUMS.txt failed' }
    }
    $line = Get-Content $sums | Where-Object { $_ -match "\s\*?$([regex]::Escape($Name))$" } | Select-Object -First 1
    if (-not $line) { throw "No checksum listed for $Name" }
    $expected = ($line -split '\s+')[0]
    if (-not (Test-Path $target)) {
        Write-Host "Downloading $Name ..."
        & curl.exe -fL -sS --retry 3 -o "$target.part" "$Base/$Name"
        if ($LASTEXITCODE -ne 0) { throw "Download of $Name failed" }
        Move-Item "$target.part" $target
    }
    $actual = (Get-FileHash $target -Algorithm SHA512).Hash
    if ($actual -ne $expected) {
        Remove-Item $target
        throw "Checksum mismatch for $Name, file removed. Run the script again."
    }
    Write-Host "Checksum OK: $Name"
    return $target
}

if (-not (Test-Path $Console)) {
    $zip = Get-VerifiedFile "Godot_v${Tag}_win64.exe.zip"
    Expand-Archive -Path $zip -DestinationPath $GodotDir -Force
}
# This marker file switches Godot to self-contained mode.
New-Item -ItemType File -Force (Join-Path $GodotDir '._sc_') | Out-Null

$wanted = 'version.txt', 'windows_debug_x86_64.exe', 'windows_release_x86_64.exe',
    'windows_debug_x86_64_console.exe', 'windows_release_x86_64_console.exe'
$missing = $wanted | Where-Object { -not (Test-Path (Join-Path $Templates $_)) }
if ($missing) {
    $tpz = Get-VerifiedFile "Godot_v${Tag}_export_templates.tpz"
    $archive = [System.IO.Compression.ZipFile]::OpenRead($tpz)
    try {
        foreach ($name in $wanted) {
            $entry = $archive.Entries | Where-Object { $_.Name -eq $name } | Select-Object -First 1
            if (-not $entry) { throw "Template $name not found in archive" }
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $Templates $name), $true)
        }
    } finally { $archive.Dispose() }
}

& $Console --version
if ($LASTEXITCODE -ne 0) { throw 'Godot does not start' }
Write-Host "Godot is ready in $GodotDir"
