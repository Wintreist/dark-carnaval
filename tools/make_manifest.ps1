param([string]$BaseUrl)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$main = Join-Path $root 'DarkCarnaval\main.lua'
$text = Get-Content $main -Raw
$m = [regex]::Match($text, 'DC_VERSION\s*=\s*"([^"]+)"')
if (-not $m.Success) { throw 'DC_VERSION not found in DarkCarnaval/main.lua' }
$version = $m.Groups[1].Value

# If no base URL is passed, take it from the MANIFEST_URL baked into update.lua.
if (-not $BaseUrl) {
    $upd = Get-Content (Join-Path $root 'DarkCarnaval\update.lua') -Raw
    $mu = [regex]::Match($upd, 'MANIFEST_URL\s*=\s*"([^"]+)"')
    if (-not $mu.Success) { throw 'MANIFEST_URL not found in DarkCarnaval/update.lua' }
    $BaseUrl = $mu.Groups[1].Value -replace '/manifest\.json$', '/'
}
if (-not $BaseUrl.EndsWith('/')) { $BaseUrl += '/' }

# All deployable files, relative to the repository root.
$deployFiles = @()
$deployFiles += 'dark_carnival.lua'
$deployFiles += 'script_updater.lua'
Get-ChildItem (Join-Path $root 'DarkCarnaval') -Recurse -Filter *.lua |
    Sort-Object FullName |
    ForEach-Object {
        $deployFiles += $_.FullName.Substring($root.Length + 1).Replace('\', '/')
    }

$tree = [ordered]@{ files = $deployFiles }
$tree | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $root 'tree.json') -Encoding UTF8

$manifest = [ordered]@{
    version     = $version
    base        = $BaseUrl
    tree        = ($BaseUrl + 'tree.json')
    directories = @(
        [ordered]@{ source = 'DarkCarnaval'; target = 'scripts/DarkCarnaval' }
    )
    files       = @(
        [ordered]@{ target = 'scripts/dark_carnival.lua'; source = 'dark_carnival.lua' }
        [ordered]@{ target = 'scripts/script_updater.lua'; source = 'script_updater.lua' }
    )
}

$manifest | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $root 'manifest.json') -Encoding UTF8
Write-Host "manifest.json: version $version, base $BaseUrl"
Write-Host "tree.json: $($deployFiles.Count) files; directory DarkCarnaval -> scripts/DarkCarnaval"
