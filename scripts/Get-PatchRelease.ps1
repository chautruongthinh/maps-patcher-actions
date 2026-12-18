param(
    [string]$Repository = 'ShindouAris/morphe-patches',
    [string]$Tag,
    [string]$OutputDirectory = 'build/source',
    [switch]$CatalogOnly,
    [ValidateSet('stable','dev')][string]$Channel = 'stable'
)

$ErrorActionPreference = 'Stop'
$Repository = $Repository.Trim() -replace '^https://github\.com/', '' -replace '(?:\.git)?/?$', ''
if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') {
    throw 'Use a GitHub repository in owner/name format or its HTTPS URL.'
}
$endpoint = "https://api.github.com/repos/$Repository/releases"
if ($Tag) { $endpoint += '/tags/' + [Uri]::EscapeDataString($Tag.Trim()) }
elseif ($Channel -eq 'stable') { $endpoint += '/latest' }
$headers = @{}
if ($env:GITHUB_RELEASE_READ_TOKEN) {
    $headers.Authorization = "Bearer $env:GITHUB_RELEASE_READ_TOKEN"
}
if ($Tag -or $Channel -eq 'stable') {
    $release = Invoke-RestMethod -Uri $endpoint -Headers $headers -UserAgent 'Maps-Patcher-Actions' -TimeoutSec 60
} else {
    $releases = @(Invoke-RestMethod -Uri "${endpoint}?per_page=100" -Headers $headers -UserAgent 'Maps-Patcher-Actions' -TimeoutSec 60)
    $devReleases = foreach ($item in $releases) {
        if ($item.prerelease -and $item.tag_name -match '-dev(?:\.|$)') { $item }
    }
    $release = @($devReleases | Sort-Object published_at -Descending | Select-Object -First 1)[0]
    if (!$release) { throw "No DEV prerelease was found for $Repository." }
}
$assets = @($release.assets | Where-Object name -Like '*.mpp')
if ($assets.Count -ne 1) {
    throw 'Choose a release that publishes one Morphe .mpp bundle.'
}
if ($CatalogOnly) {
    $ref = [Uri]::EscapeDataString($release.tag_name)
    $catalog = Invoke-RestMethod -Uri "https://raw.githubusercontent.com/$Repository/$ref/patches-list.json" -TimeoutSec 60
    if ($catalog -is [string]) { $catalog = $catalog | ConvertFrom-Json }
    return @{
        Repository = $Repository
        Tag = $release.tag_name
        Channel = $Channel
        SHA256 = $assets[0].digest -replace '^sha256:', ''
        Catalog = $catalog
    }
}
$root = [IO.Directory]::CreateDirectory([IO.Path]::GetFullPath($OutputDirectory)).FullName
$archive = Join-Path $root 'source.zip'
$checkout = Join-Path $root 'checkout'
$bundle = Join-Path $root 'patches.mpp'
$sourceArchive = "https://api.github.com/repos/$Repository/zipball/" + [Uri]::EscapeDataString($release.tag_name)
Invoke-WebRequest -Uri $sourceArchive -Headers $headers -OutFile $archive -TimeoutSec 180
Expand-Archive -LiteralPath $archive -DestinationPath $checkout
$source = Get-ChildItem -LiteralPath $checkout -Directory | Select-Object -First 1
if (!$source -or !(Test-Path -LiteralPath (Join-Path $source.FullName 'patches-list.json'))) {
    throw 'The release source needs a patches-list.json catalog.'
}
Invoke-WebRequest -Uri $assets[0].browser_download_url -OutFile $bundle -TimeoutSec 180
$digest = (Get-FileHash -LiteralPath $bundle -Algorithm SHA256).Hash
if ($assets[0].digest -and $assets[0].digest -ne "sha256:$digest") {
    throw 'Patch bundle SHA-256 does not match the GitHub release asset.'
}
@{
    Repository = $Repository
    Tag = $release.tag_name
    Channel = $Channel
    Directory = $source.FullName
    Bundle = $bundle
    SHA256 = $digest
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $root 'release.json') -Encoding UTF8
Write-Host "Loaded $Repository $($release.tag_name)"
