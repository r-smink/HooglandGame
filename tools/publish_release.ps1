<#
.SYNOPSIS
  Publishes the version in game/project.godot (config/version) as GitHub release v<version>, with
  GTA-Hoogland-Setup.exe as its asset. Players get it at their next start through the launcher.
  Raises no version by itself: change config/version first. Refuses when that release already exists.
  Uses the gh CLI when it is installed and logged in, otherwise the GitHub API with a token in the
  environment variable GITHUB_TOKEN (needs write access to the contents of the repo).
.PARAMETER SkipBuild
  Publish build/installer/GTA-Hoogland-Setup.exe as it is, without building the game and the setup again.
#>
param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$slug = 'r-smink/HooglandGame'
$api = "https://api.github.com/repos/$slug"
$assetName = 'GTA-Hoogland-Setup.exe'
$setup = Join-Path $repo "build\installer\$assetName"

$project = Get-Content (Join-Path $repo 'game\project.godot') -Raw
if ($project -notmatch '(?m)^config/version="(\d+\.\d+\.\d+)"') { throw 'No config/version like 1.2.3 in game/project.godot' }
$version = $Matches[1]
$tag = "v$version"

# Windows PowerShell 5.1 does not offer TLS 1.2 by itself.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$useGh = $false
if (Get-Command gh -ErrorAction SilentlyContinue) {
    & gh auth status --hostname github.com *> $null
    $useGh = $LASTEXITCODE -eq 0
}
if (-not $useGh -and -not $env:GITHUB_TOKEN) {
    throw 'Log in with "gh auth login", or put a token in the environment variable GITHUB_TOKEN'
}
$headers = @{ Accept = 'application/vnd.github+json'; 'User-Agent' = 'HooglandCity-Release'; 'X-GitHub-Api-Version' = '2022-11-28' }
if (-not $useGh) { $headers.Authorization = "Bearer $env:GITHUB_TOKEN" }

function Test-ReleaseExists {
    if ($useGh) {
        & gh release view $tag --repo $slug *> $null
        return $LASTEXITCODE -eq 0
    }
    try { Invoke-RestMethod "$api/releases/tags/$tag" -Headers $headers | Out-Null; return $true }
    catch {
        if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { return $false }
        throw "Could not ask GitHub for release ${tag}: $($_.Exception.Message)"
    }
}

Write-Host "== Release $tag"
if (Test-ReleaseExists) { throw "Release $tag already exists. Raise config/version in game/project.godot first." }

# The release points at the commit that is built, which must be on GitHub already.
$commit = $null
if (Get-Command git -ErrorAction SilentlyContinue) {
    $commit = (& git -C $repo rev-parse HEAD 2>$null)
    if ($LASTEXITCODE -ne 0) { $commit = $null }
    if ($commit) {
        if (& git -C $repo status --porcelain -- game) { Write-Warning 'There are changes in game/ that are not committed. They are part of the build.' }
        & git -C $repo fetch --quiet origin 2>$null
        if (-not (& git -C $repo branch -r --contains $commit 2>$null)) { throw "Commit $commit is not on GitHub yet. Push it first." }
    }
}

if (-not $SkipBuild) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build_windows.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Windows build failed' }
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build_installer.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Installer build failed' }
}
if (-not (Test-Path $setup)) { throw "Missing $setup" }

$title = "Versie $version"
$notes = "Download $assetName en start het. Heb je het spel al, dan wordt het bij de volgende start vanzelf bijgewerkt."
Write-Host "== Upload $assetName ($('{0:N1}' -f ((Get-Item $setup).Length / 1MB)) MB)"
if ($useGh) {
    # gh uploads the file first and publishes the release after that.
    $arguments = @('release', 'create', $tag, $setup, '--repo', $slug, '--title', $title, '--notes', $notes, '--latest')
    if ($commit) { $arguments += @('--target', $commit) }
    & gh @arguments
    if ($LASTEXITCODE -ne 0) { throw 'gh release create failed' }
} else {
    # A draft first, so that no player sees a release without its setup.
    $body = @{ tag_name = $tag; name = $title; body = $notes; draft = $true; prerelease = $false }
    if ($commit) { $body.target_commitish = $commit }
    $release = Invoke-RestMethod "$api/releases" -Method Post -Headers $headers -ContentType 'application/json' `
        -Body ([Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json)))
    try {
        $upload = ($release.upload_url -replace '\{.*\}$', '') + "?name=$assetName"
        $asset = Invoke-RestMethod $upload -Method Post -Headers $headers -ContentType 'application/octet-stream' -InFile $setup -TimeoutSec 3600
        if ($asset.size -ne (Get-Item $setup).Length) { throw 'The uploaded file has the wrong size' }
        $published = @{ draft = $false; make_latest = 'true' } | ConvertTo-Json
        Invoke-RestMethod "$api/releases/$($release.id)" -Method Patch -Headers $headers -ContentType 'application/json' -Body $published | Out-Null
    } catch {
        Write-Warning "Upload failed, the draft release is removed: $($_.Exception.Message)"
        Invoke-RestMethod "$api/releases/$($release.id)" -Method Delete -Headers $headers | Out-Null
        throw
    }
}

# What the launcher of a player will see.
$latest = Invoke-RestMethod "$api/releases/latest" -Headers @{ Accept = 'application/vnd.github+json'; 'User-Agent' = 'HooglandCity-Release' }
$asset = $latest.assets | Where-Object { $_.name -eq $assetName }
if ($latest.tag_name -ne $tag -or -not $asset) { throw "GitHub does not show $tag with $assetName as the latest release" }
Write-Host "RELEASE OK: $($latest.html_url)" -ForegroundColor Green
