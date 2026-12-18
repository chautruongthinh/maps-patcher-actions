param(
    [Parameter(Mandatory)][string]$ModuleZip,
    [Parameter(Mandatory)][string]$ReleaseRepository,
    [Parameter(Mandatory)][string]$SourceRepository,
    [Parameter(Mandatory)][string]$SourceTag,
    [Parameter(Mandatory)][long]$SourceReleaseId,
    [ValidateSet('stable','dev')][string]$SourceChannel = 'stable',
    [string]$SourcePatches,
    [string]$GitHubCli = 'gh'
)

$ErrorActionPreference = 'Stop'
if ($ReleaseRepository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or
    $SourceRepository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $SourceTag -notmatch '^[A-Za-z0-9.+_-]+$') {
    throw 'Invalid repository or upstream release tag.'
}
$zipPath = (Resolve-Path -LiteralPath $ModuleZip).Path
$zip = [IO.Compression.ZipFile]::OpenRead($zipPath)
try {
    $entry = $zip.GetEntry('module.prop')
    if (!$entry) { throw 'The ZIP is missing module.prop.' }
    $reader = [IO.StreamReader]::new($entry.Open())
    try { $properties = ConvertFrom-StringData ($reader.ReadToEnd()) }
    finally { $reader.Dispose() }
} finally { $zip.Dispose() }

$base = "https://github.com/$ReleaseRepository/releases"
if ($properties.id -ne 'gmaps_stock_gms' -or $properties.version -notmatch '^[A-Za-z0-9.+_-]+$' -or
    $properties.versionCode -notmatch '^\d+$' -or [int]$properties.versionCode -le 2 -or
    $properties.updateJson -ne "$base/latest/download/update.json") {
    throw 'The module ZIP does not match the expected update feed.'
}
$tag = "module-$($properties.versionCode)"
$url = "$base/download/$tag"
$stage = [IO.Directory]::CreateDirectory((Join-Path ([IO.Path]::GetTempPath()) ("maps-release-" + [guid]::NewGuid()))).FullName
$publishZip = Join-Path $stage 'Maps-KernelSU-GMS.zip'
Copy-Item -LiteralPath $zipPath -Destination $publishZip
$notes = Join-Path $stage 'CHANGELOG.md'
$profile = @{ repository = $SourceRepository; channel = $SourceChannel; patches = [string]$SourcePatches } | ConvertTo-Json -Compress
@(
    "## Maps Speed for KernelSU $($properties.version)"
    ''
    'Google Maps 26.44.06.1006895251'
    ''
    "[Patch source $SourceTag](https://github.com/$SourceRepository/releases/tag/$SourceTag)"
    ''
    "Source-Release: $SourceRepository $SourceReleaseId"
    "Build-Profile: $profile"
) | Set-Content -LiteralPath $notes -Encoding utf8
$jsonPath = Join-Path $stage 'update.json'
@{
    version = $properties.version
    versionCode = [int]$properties.versionCode
    zipUrl = "$url/Maps-KernelSU-GMS.zip"
    changelog = "$url/CHANGELOG.md"
} | ConvertTo-Json | Set-Content -LiteralPath $jsonPath -Encoding utf8

$current = Invoke-RestMethod "$base/latest/download/update.json" -SkipHttpErrorCheck -StatusCodeVariable status -TimeoutSec 60
if ($status -notin 200,404) { throw "The public update endpoint returned $status." }
if ($status -eq 200 -and [int]$current.versionCode -ge [int]$properties.versionCode) {
    Write-Output "Release $($current.versionCode) is already current."
    return
}

$draft = & $GitHubCli release view $tag --repo $ReleaseRepository --json isDraft 2>$null
if ($LASTEXITCODE) {
    & $GitHubCli release create $tag --repo $ReleaseRepository --draft --title "Maps Speed $($properties.version)" --notes-file $notes
    if ($LASTEXITCODE) { throw 'Could not create the release draft.' }
} elseif (!(($draft | ConvertFrom-Json).isDraft)) {
    throw "Release $tag already exists outside the current feed."
}
& $GitHubCli release upload $tag $publishZip $notes $jsonPath --repo $ReleaseRepository --clobber
if ($LASTEXITCODE) { throw 'Could not upload the update files.' }
& $GitHubCli release edit $tag --repo $ReleaseRepository --draft=false --latest
if ($LASTEXITCODE) { throw 'Could not publish the release.' }
