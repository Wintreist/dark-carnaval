param(
    [Parameter(Mandatory = $true)]
    [string]$BaseUrl
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$main = Join-Path $root 'DarkCarnaval\main.lua'
$text = Get-Content $main -Raw
$m = [regex]::Match($text, 'DC_VERSION\s*=\s*"([^"]+)"')
if (-not $m.Success) { throw 'DC_VERSION not found in DarkCarnaval/main.lua' }
$version = $m.Groups[1].Value
if (-not $BaseUrl.EndsWith('/')) { $BaseUrl += '/' }

$files = @()
$files += [ordered]@{ target = 'scripts/dark_carnival.lua'; source = 'dark_carnival.lua' }
$files += [ordered]@{ target = 'scripts/lib/script_updater.lua'; source = 'lib/script_updater.lua' }

Get-ChildItem (Join-Path $root 'DarkCarnaval') -Recurse -Filter *.lua |
    Sort-Object FullName |
    ForEach-Object {
        $rel = $_.FullName.Substring($root.Length + 1).Replace('\', '/')
        $files += [ordered]@{ target = "scripts/$rel"; source = $rel }
    }

$manifest = [ordered]@{
    version = $version
    base    = $BaseUrl
    files   = $files
}

$out = Join-Path $root 'manifest.json'
$manifest | ConvertTo-Json -Depth 5 | Set-Content $out -Encoding UTF8
Write-Host "manifest.json: version $version, $($files.Count) files"
Write-Host "base: $BaseUrl"
