<#
.SYNOPSIS
    Installs UniMate Desktop and Server on Windows without requiring a code-signing certificate.
.DESCRIPTION
    Downloads the official Windows release archive from GitHub Releases, verifies its SHA-256
    checksum, extracts it into %LOCALAPPDATA%\UniMate, strips any Mark-of-the-Web flags, adds
    the install directory to the user PATH, and creates a Start Menu shortcut.

    Usage:
        irm https://raw.githubusercontent.com/akash0-real/homebrew-unimate/main/install.ps1 | iex
#>

[CmdletBinding()]
param(
    [string]$Version = $(if ($env:UNIMATE_VERSION) { $env:UNIMATE_VERSION } else { "latest" }),
    [string]$InstallDir = $(if ($env:UNIMATE_INSTALL_DIR) { $env:UNIMATE_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA "UniMate" }),
    [string]$Repo = $(if ($env:UNIMATE_REPO) { $env:UNIMATE_REPO } else { "akash0-real/homebrew-unimate" })
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Resolve-GitHubToken {
    if ($env:GH_TOKEN) { return $env:GH_TOKEN }
    if ($env:GITHUB_TOKEN) { return $env:GITHUB_TOKEN }
    $ghCmd = Get-Command gh -ErrorAction SilentlyContinue
    if ($ghCmd) {
        try {
            $token = (& gh auth token 2>$null | Out-String).Trim()
            if ($token) { return $token }
        } catch {
            # Ignore if gh is installed but not logged in
        }
    }
    return $null
}

function Get-ApiHeaders {
    param([string]$Token, [string]$Accept = "application/vnd.github+json")
    $headers = @{
        "User-Agent" = "unimate-windows-installer"
        "Accept"     = $Accept
    }
    if ($Token) {
        $headers["Authorization"] = "Bearer $Token"
    }
    return $headers
}

$arch = if ([Environment]::Is64BitOperatingSystem) { "x86_64" } else {
    throw "UniMate Windows builds currently require 64-bit Windows (x86_64)."
}

$assetName = "unimate-windows-$arch.zip"
$checksumName = "$assetName.sha256"
$token = Resolve-GitHubToken

$releaseApiUrl = if ($Version -eq "latest") {
    "https://api.github.com/repos/$Repo/releases/latest"
} else {
    $tag = if ($Version.StartsWith("v")) { $Version } else { "v$Version" }
    "https://api.github.com/repos/$Repo/releases/tags/$tag"
}

Write-Host "==> Fetching UniMate release metadata ($Version) from $Repo..." -ForegroundColor Cyan
try {
    $release = Invoke-RestMethod -Uri $releaseApiUrl -Headers (Get-ApiHeaders -Token $token)
} catch {
    $status = $_.Exception.Response.StatusCode.value__
    if ($status -eq 404 -and -not $token) {
        throw "Could not fetch release from $Repo (HTTP 404). If the repository is private, run 'gh auth login' or set `$env:GH_TOKEN before running this installer."
    }
    throw
}

$tagName = $release.tag_name
$zipAsset = $release.assets | Where-Object { $_.name -eq $assetName } | Select-Object -First 1
if (-not $zipAsset) {
    throw "Release $tagName does not contain asset '$assetName'. Wait for Release Builds CI to finish attaching artifacts."
}
$shaAsset = $release.assets | Where-Object { $_.name -eq $checksumName } | Select-Object -First 1

$tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("unimate-install-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

try {
    $zipPath = Join-Path $tmpDir $assetName
    Write-Host "==> Downloading $assetName ($tagName)..." -ForegroundColor Cyan
    if ($token) {
        $downloadHeaders = Get-ApiHeaders -Token $token -Accept "application/octet-stream"
        Invoke-WebRequest -Uri $zipAsset.url -Headers $downloadHeaders -OutFile $zipPath -UseBasicParsing
    } else {
        Invoke-WebRequest -Uri $zipAsset.browser_download_url -Headers @{ "User-Agent" = "unimate-windows-installer" } -OutFile $zipPath -UseBasicParsing
    }

    if ($shaAsset) {
        $shaPath = Join-Path $tmpDir $checksumName
        if ($token) {
            Invoke-WebRequest -Uri $shaAsset.url -Headers $downloadHeaders -OutFile $shaPath -UseBasicParsing
        } else {
            Invoke-WebRequest -Uri $shaAsset.browser_download_url -Headers @{ "User-Agent" = "unimate-windows-installer" } -OutFile $shaPath -UseBasicParsing
        }
        $expectedHash = ((Get-Content -Path $shaPath -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
        $actualHash = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($expectedHash -ne $actualHash) {
            throw "SHA-256 checksum mismatch for $assetName! Expected $expectedHash, got $actualHash."
        }
        Write-Host "==> Verified SHA-256 checksum ($actualHash)" -ForegroundColor Green
    }

    $extractDir = Join-Path $tmpDir "extracted"
    Write-Host "==> Extracting to $InstallDir..." -ForegroundColor Cyan
    Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

    $nestedDir = Join-Path $extractDir ("unimate-windows-$arch")
    $sourceDir = if (Test-Path $nestedDir) { $nestedDir } else { $extractDir }

    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    Copy-Item -Path (Join-Path $sourceDir "*") -Destination $InstallDir -Recurse -Force

    # Strip any Mark-of-the-Web zone identifiers so Windows does not quarantine extracted binaries
    Get-ChildItem -Path $InstallDir -Recurse -File | ForEach-Object {
        Unblock-File -Path $_.FullName -ErrorAction SilentlyContinue
    }

    # Create a convenient 'unimate.cmd' shim alongside 'unimate-desktop.exe'
    $shimPath = Join-Path $InstallDir "unimate.cmd"
    Set-Content -Path $shimPath -Value "@echo off`r`n`"%~dp0unimate-desktop.exe`" %*" -Encoding ASCII

    # Add InstallDir to the current user's PATH if not already present
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $pathEntries = @()
    if ($userPath) {
        $pathEntries = $userPath -split ';' | Where-Object { $_ -ne "" }
    }
    if (-not ($pathEntries -contains $InstallDir)) {
        $newUserPath = ($pathEntries + $InstallDir) -join ';'
        [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
        $env:Path = "$env:Path;$InstallDir"
        Write-Host "==> Added $InstallDir to your user PATH." -ForegroundColor Green
    }

    # Create a Start Menu shortcut for UniMate Desktop
    $desktopExe = Join-Path $InstallDir "unimate-desktop.exe"
    if (Test-Path $desktopExe) {
        try {
            $startMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
            $shortcutPath = Join-Path $startMenuDir "UniMate.lnk"
            $wshShell = New-Object -ComObject WScript.Shell
            $shortcut = $wshShell.CreateShortcut($shortcutPath)
            $shortcut.TargetPath = $desktopExe
            $shortcut.WorkingDirectory = $InstallDir
            $shortcut.Description = "UniMate Campus Collaboration Desktop App"
            $shortcut.Save()
            Write-Host "==> Created Start Menu shortcut: UniMate" -ForegroundColor Green
        } catch {
            Write-Warning "Could not create Start Menu shortcut: $_"
        }
    }

    Write-Host ""
    Write-Host "UniMate $tagName installed successfully to $InstallDir!" -ForegroundColor Green
    Write-Host "  Launch from Start Menu ('UniMate') or run 'unimate' / 'unimate-desktop' in a new terminal." -ForegroundColor White
} finally {
    if (Test-Path $tmpDir) {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
