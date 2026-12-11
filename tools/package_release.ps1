param([string]$OutDir = "dist")

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$main = Join-Path $root 'DarkCarnaval\main.lua'
$version = [regex]::Match((Get-Content $main -Raw), 'DC_VERSION\s*=\s*"([^"]+)"').Groups[1].Value
if (-not $version) { throw 'DC_VERSION not found in DarkCarnaval/main.lua' }

$dist = Join-Path $root $OutDir
$stage = Join-Path $dist 'package'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null

Copy-Item (Join-Path $root 'DarkCarnaval.lua') $stage
Copy-Item (Join-Path $root 'script_updater.lua') $stage
Copy-Item (Join-Path $root 'DarkCarnaval') $stage -Recurse

$zip = Join-Path $dist "dark-carnaval-v$version.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip -Force

$dirZip = Join-Path $dist "DarkCarnaval-v$version.zip"
if (Test-Path $dirZip) { Remove-Item $dirZip -Force }
Compress-Archive -Path (Join-Path $root 'DarkCarnaval\*') -DestinationPath $dirZip -Force

Write-Host "Created $zip"
Write-Host "Created $dirZip"
