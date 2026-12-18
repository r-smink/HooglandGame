<#
.SYNOPSIS
  Tests the installer: the code with made-up files, and optionally the real setup exe in a work folder.
.PARAMETER Work
  Folder for temporary files. It is created and must not exist yet. Remove it yourself afterwards.
.PARAMETER Setup
  The setup exe to test for real: install, start, update, kill halfway, damage and uninstall.
.PARAMETER Source
  Folder with the game that is inside that setup exe.
.PARAMETER Entries
  Also test the shortcuts and the Windows list of apps. Refuses when the game is already installed.
#>
param([Parameter(Mandatory)][string]$Work, [string]$Setup, [string]$Source, [switch]$Entries)
$ErrorActionPreference = 'Stop'
if (Test-Path $Work) { throw "$Work already exists" }
$Work = (New-Item -ItemType Directory $Work).FullName
$code = Split-Path $PSScriptRoot -Parent
$branding = Join-Path $code '..\..\game\branding'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$tests = Join-Path $Work 'InstallerTests.exe'

& $csc /nologo /noconfig /warnaserror+ /codepage:65001 /main:HooglandSetup.InstallerTests "/out:$tests" "/win32manifest:$code\app.manifest" `
    /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Web.Extensions.dll `
    "/resource:$PSScriptRoot\release-sample.json,release-sample.json" "/resource:$branding\icon.ico,icon.ico" "/resource:$branding\coat_of_arms.png,coat_of_arms.png" "$code\*.cs" "$PSScriptRoot\*.cs"
if ($LASTEXITCODE -ne 0) { throw 'C# compiler failed' }
New-Item -ItemType Directory "$Work\cases" | Out-Null
& $tests "$Work\cases"
if ($LASTEXITCODE -ne 0) { throw 'Installer tests failed' }
if (-not $Setup) { return }

$Setup = (Resolve-Path $Setup).Path
$Source = (Resolve-Path $Source).Path
New-Item -ItemType Directory "$Work\pictures" | Out-Null
& $tests /pictures "$Work\pictures" $Setup
if ($LASTEXITCODE -ne 0) { throw 'Drawing the window failed' }

$game = Join-Path $Work 'real game\Hoogland & City'
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\HooglandCity'
$links = @([Environment]::GetFolderPath('DesktopDirectory'), [Environment]::GetFolderPath('Programs')) | ForEach-Object { Join-Path $_ 'GTA Hoogland.lnk' }

function Assert($Ok, [string]$Title) {
    if (-not $Ok) { throw "FAILED: $Title" }
    Write-Host "ok      $Title"
}
function Invoke-Setup([string]$Exe, [string]$Arguments) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $run = Start-Process $Exe -ArgumentList $Arguments -PassThru
    $null = $run.Handle
    if (-not $run.WaitForExit(300000)) { $run.Kill(); throw "$Exe timed out" }
    Write-Host ('        {0} {1}: code {2} in {3:N1} s' -f (Split-Path $Exe -Leaf), $Arguments, $run.ExitCode, $watch.Elapsed.TotalSeconds)
    $run.ExitCode
}
function Test-Game {
    foreach ($file in Get-ChildItem $Source -Filter 'HooglandCity.*') {
        if ((Get-FileHash $file.FullName).Hash -ne (Get-FileHash (Join-Path $game $file.Name)).Hash) { return $false }
    }
    (Get-ChildItem $game -Force).Count -eq 5 -and (Test-Path "$game\HooglandLauncher.exe")
}
function Wait-Gone([string]$Path) {
    for ($i = 0; $i -lt 40 -and (Test-Path $Path); $i++) { Start-Sleep -Milliseconds 250 }
    -not (Test-Path $Path)
}

$quiet = "/silent /noshortcuts /noregister `"/dir=$game`""
Assert ((Invoke-Setup $Setup $quiet) -eq 0) 'silent install'
Assert (Test-Game) 'installed files are equal to the source'

# The game gets its own APPDATA, so that this test does not touch real saved games.
$realAppData = $env:APPDATA
$env:APPDATA = (New-Item -ItemType Directory "$Work\appdata").FullName
try {
    $run = Start-Process "$game\HooglandCity.exe" -ArgumentList '--headless', '--log-file', "`"$Work\smoke.log`"", '--', '--smoke-test' -PassThru
    $null = $run.Handle
    if (-not $run.WaitForExit(120000)) { $run.Kill(); throw 'Smoke test timed out' }
} finally { $env:APPDATA = $realAppData }
Assert ($run.ExitCode -eq 0) 'installed game starts'
Assert (-not (Select-String "$Work\smoke.log" -Pattern '^\s*(SCRIPT |USER |SHADER )?ERROR:')) 'game log has no errors'

[IO.File]::WriteAllText("$game\HooglandCity.pck", 'old version')
Assert ((Invoke-Setup $Setup $quiet) -eq 0) 'update'
Assert (Test-Game) 'update replaced the files'

$run = Start-Process $Setup -ArgumentList $quiet -PassThru
for ($i = 0; $i -lt 200 -and -not (Test-Path "$game\HooglandCity.pck.hcnew"); $i++) { Start-Sleep -Milliseconds 50 }
$run.Kill(); $run.WaitForExit()
Assert (Test-Path "$game\*.hcnew") 'setup killed halfway'
Remove-Item "$game\*.hcnew" -WhatIf:$false -Confirm:$false
Assert (Test-Game) 'the old version still works after that'

$damaged = Join-Path $Work 'damaged-setup.exe'
Copy-Item $Setup $damaged
$stream = [IO.File]::Open($damaged, 'Open', 'ReadWrite')
$stream.Position = $stream.Length - 1000000; $byte = $stream.ReadByte()
$stream.Position -= 1; $stream.WriteByte($byte -bxor 1); $stream.Close()
Assert ((Invoke-Setup $damaged $quiet) -eq 6) 'damaged setup is refused'
Assert (Test-Game) 'the old version is intact after that'

# The installed launcher updates itself from a server on this PC and starts the game headless.
$env:APPDATA = "$Work\appdata"
try { & $tests /launcher $game $Setup } finally { $env:APPDATA = $realAppData }
Assert ($LASTEXITCODE -eq 0) 'launcher updates while it runs and starts the game'
Assert (Test-Game) 'launcher installed the right files'

Assert ((Invoke-Setup "$game\Uninstall.exe" '/uninstall /silent') -eq 0) 'silent uninstall'
Assert (Wait-Gone $game) 'nothing left in the folder'

if (-not $Entries) { return }
if ((Test-Path $key) -or ($links | Where-Object { Test-Path $_ })) { throw 'The game is installed on this PC, entries not tested' }
try {
    Assert ((Invoke-Setup $Setup "/silent `"/dir=$game`"") -eq 0) 'install with entries'
    Assert (-not ($links | Where-Object { -not (Test-Path $_) })) 'both shortcuts exist'
    $shell = New-Object -ComObject WScript.Shell
    Assert (-not ($links | Where-Object { $shell.CreateShortcut($_).TargetPath -ne "$game\HooglandLauncher.exe" })) 'shortcuts point to the launcher'
    Assert (-not ($links | Where-Object { $shell.CreateShortcut($_).IconLocation -ne "$game\HooglandCity.exe,0" })) 'shortcuts have the game icon'
    Assert ((Invoke-Setup $Setup "/silent `"/dir=$game`"") -eq 0) 'update with entries'
    Assert (-not ($links | Where-Object { $shell.CreateShortcut($_).TargetPath -ne "$game\HooglandLauncher.exe" })) 'shortcuts still point to the launcher'
    Get-ItemProperty $key | Select-Object Display*, Publisher, EstimatedSize, InstallDate, *UninstallString, No* | Format-List | Out-Host
    Assert ((Invoke-Setup $Setup "/silent `"/dir=$Work\second`"") -eq 7) 'second folder is refused'
    $null = Invoke-Setup "$game\Uninstall.exe" '/uninstall /silent'
    Assert ((Wait-Gone $game) -and -not (Test-Path $key) -and -not ($links | Where-Object { Test-Path $_ })) 'uninstall removes the entries'
    & $tests /window $game $Setup
    Assert ($LASTEXITCODE -eq 0) 'window installs and cancels'
    Assert (Test-Game) 'window installed the right files'
    $command = (Get-ItemProperty $key).QuietUninstallString
    Assert ($command -eq "`"$game\Uninstall.exe`" /uninstall /silent") 'uninstall command'
} finally {
    if (Test-Path "$game\Uninstall.exe") { $null = Invoke-Setup "$game\Uninstall.exe" '/uninstall /silent' }
}
Assert (Wait-Gone $game) 'folder is gone'
Assert (-not (Test-Path $key)) 'entry in the list of apps is gone'
Assert (-not ($links | Where-Object { Test-Path $_ })) 'shortcuts are gone'
Write-Host 'INSTALLER TESTS PASSED' -ForegroundColor Green
