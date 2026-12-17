<#
.SYNOPSIS
  Builds build/installer/GTA-Hoogland-Setup.exe: one file that installs the game.
  Only needs the C# compiler that is part of Windows.
.PARAMETER Source
  Folder with the exported game, default build/windows.
.PARAMETER Output
  Folder for the setup exe, default build/installer.
#>
param([string]$Source, [string]$Output)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
if (-not $Source) { $Source = Join-Path $repo 'build\windows' }
if (-not $Output) { $Output = Join-Path $repo 'build\installer' }
$Source = (Resolve-Path $Source).Path
$code = Join-Path $PSScriptRoot 'installer'
$branding = Join-Path $repo 'game\branding'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc" }

$files = @(foreach ($name in 'HooglandCity.exe', 'HooglandCity.pck') {
    $path = Join-Path $Source $name
    if (-not (Test-Path $path)) { throw "Missing $path, run tools\build_windows.ps1 first" }
    $path
})
$files += @(Get-ChildItem $Source -Filter '*.dll' -File | ForEach-Object { $_.FullName })
Get-ChildItem $Source | Where-Object { $files -notcontains $_.FullName } |
    ForEach-Object { Write-Warning "Not packed: $($_.Name)" }

$project = Get-Content (Join-Path $repo 'game\project.godot') -Raw
if ($project -notmatch '(?m)^config/version="(\d+\.\d+\.\d+)"') { throw 'No config/version like 1.2.3 in project.godot' }
$version = $Matches[1]

New-Item -ItemType Directory -Force $Output | Out-Null
$Output = (Resolve-Path $Output).Path
$setup = Join-Path $Output 'GTA-Hoogland-Setup.exe'
$work = Join-Path $Output 'obj'
New-Item -ItemType Directory -Force $work | Out-Null

function Invoke-Compiler([string[]]$Arguments) {
    & $csc /nologo /noconfig /optimize+ /warn:4 /warnaserror+ /codepage:65001 /platform:anycpu `
        /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll @Arguments
    if ($LASTEXITCODE -ne 0) { throw 'C# compiler failed' }
}

try {
    Write-Host "== Compile setup program, version $version"
    $info = Join-Path $work 'Version.cs'
    @"
using System.Reflection;
[assembly: AssemblyTitle("GTA Hoogland Setup")]
[assembly: AssemblyProduct("GTA Hoogland")]
[assembly: AssemblyCompany("Hoogland City")]
[assembly: AssemblyVersion("$version.0")]
[assembly: AssemblyFileVersion("$version.0")]
[assembly: AssemblyInformationalVersion("$version")]
"@ | Out-File $info -Encoding utf8
    $stub = Join-Path $work 'Setup.exe'
    $packer = Join-Path $work 'Pack.exe'
    $sources = 'Program', 'SetupForm', 'Installer', 'Package', 'Windows', 'Texts' | ForEach-Object { Join-Path $code "$_.cs" }
    Invoke-Compiler (@('/target:winexe', "/out:$stub", "/win32manifest:$code\app.manifest", "/win32icon:$branding\icon.ico",
        "/resource:$branding\icon.ico,icon.ico", "/resource:$branding\coat_of_arms.png,coat_of_arms.png", $info) + $sources)
    Invoke-Compiler @('/target:exe', "/out:$packer", "$code\Pack.cs", "$code\Package.cs")

    Write-Host '== Compress game'
    if (Test-Path $setup) { Remove-Item $setup -Force }
    & $packer $stub $setup $version @files
    if ($LASTEXITCODE -ne 0) { throw 'Packing failed' }
} finally {
    Remove-Item $work -Recurse -Force
}
$plain = ($files | Get-Item | Measure-Object Length -Sum).Sum
Write-Host ('INSTALLER OK: {0} ({1:N1} MB, game is {2:N1} MB)' -f $setup, ((Get-Item $setup).Length / 1MB), ($plain / 1MB)) -ForegroundColor Green
Write-Host ('SHA256 ' + (Get-FileHash $setup).Hash)
