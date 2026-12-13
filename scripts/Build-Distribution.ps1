param(
    [Parameter(Mandatory)][ValidateSet('KernelSU','APK')][string]$Mode,
    [Parameter(Mandatory)][string]$StockApk,
    [Parameter(Mandatory)][string]$ReleaseFile,
    [string]$PatchNames,
    [string]$PackageName,
    [string]$AppName,
    [string]$OutputDirectory = 'dist',
    [string]$DesktopJar,
    [string]$AndroidBuildTools,
    [string]$AndroidPlatform,
    [string]$KotlinCompiler,
    [string]$ModuleVersion,
    [int]$ModuleVersionCode,
    [string]$UpdateJsonUrl
)

$ErrorActionPreference = 'Stop'
$release = Get-Content -LiteralPath $ReleaseFile -Raw -Encoding UTF8 | ConvertFrom-Json
$expectedVersion = '26.44.06.1006895251'
$metadata = Get-Content -LiteralPath (Join-Path $release.Directory 'patches-list.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$catalog = @($metadata.patches | Where-Object {
    $_.compatiblePackages | Where-Object {
        $_.packageName -eq 'com.google.android.apps.maps' -and (!$_.targets -or $expectedVersion -in $_.targets.version)
    }
})
if (!$catalog.Count) { throw "This source has no Google Maps $expectedVersion patches." }

$blocked = @('Add original microG support','Bypass Play Services checks')
if ($Mode -eq 'KernelSU') {
    $blocked += 'Add microG-RE support','Change package name','Change app name','Remove permissions',
        'Follow playing media','Android Auto Car App Library'
}
$overlay = 'Phone speed overlay'
$testedOverlayBundles = '6B7E1CA5BEF3F0A4EF39CE5ADDA2AF31DF0CAC35C8CD84D0353800A00AF55267',
    '6BCB4340D3A40BC3CB3C4C8D3B44D62C8775FA75C3C8C261AABDE0209408F1B9'
# Keep the speed overlay in automatic ShindouAris updates. If an upstream API
# changes, compilation or patch validation will fail before publication.
$upstreamUpdate = $UpdateJsonUrl -and $release.Repository -eq 'ShindouAris/morphe-patches'
if ($Mode -ne 'KernelSU' -or (!$upstreamUpdate -and $release.SHA256 -notin $testedOverlayBundles)) {
    $blocked += $overlay
}

$required = @()
if ($Mode -eq 'APK') { $required = 'Add microG-RE support','Change package name' }
$requested = if ($PatchNames.Trim()) { @($PatchNames -split ',' | ForEach-Object Trim | Where-Object { $_ }) }
    else { @($catalog | Where-Object { $_.default -or ($Mode -eq 'APK' -and $_.name -eq 'Android Auto Car App Library') } |
            Where-Object { $_.name -notin $blocked } | ForEach-Object name) }
if (!$PatchNames.Trim() -and $overlay -notin $blocked) { $requested = @($requested) + $overlay }
if ($Mode -eq 'KernelSU' -and !$PatchNames.Trim() -and $overlay -in $blocked) {
    Write-Warning 'Phone speed overlay is available for ShindouAris v1.13.0 and v1.14.1.'
}
$selected = @(@($requested) + $required | Select-Object -Unique)
if (!$selected.Count) { throw 'Choose at least one patch.' }
if ($Mode -eq 'KernelSU' -and 'Android Auto Car App Library' -in $selected) {
    throw 'Android Auto Car App Library needs MapsCarAppService in the installed manifest. Choose the MicroG-RE APK output.'
}
$unsupported = @($selected | Where-Object { $_ -in $blocked -or ($_ -ne $overlay -and $_ -notin $catalog.name) })
if ($unsupported.Count) { throw "Unavailable for this source or output: $($unsupported -join ', ')" }

$options = @{}
if ($Mode -eq 'APK') {
    if ($PackageName -eq 'com.google.android.apps.maps') { throw 'Use a different package name for the MicroG-RE APK.' }
    if ($PackageName) { $options['Change package name'] = "packageName=$PackageName" }
    if ($AppName) {
        if ('Change app name' -notin $catalog.name) { throw 'This source does not offer Change app name.' }
        if ('Change app name' -notin $selected) { $selected += 'Change app name' }
        $options['Change app name'] = "appName=$AppName"
    }
}

Write-Host "Source: $($release.Repository) $($release.Tag)"
Write-Host "Requested patches: $($selected -join ', ')"
$parameters = @{
    StockApk = $StockApk
    Patches = $selected
    ShindouSource = $release.Directory
    PatchBundle = $release.Bundle
    AllowCustomSource = $true
    OutputMode = $Mode
    OutputDirectory = $OutputDirectory
    UnsignedApk = ($Mode -eq 'APK')
    MorpheOptions = $options
    DesktopJar = $DesktopJar
    AndroidBuildTools = $AndroidBuildTools
    AndroidPlatform = $AndroidPlatform
    KotlinCompiler = $KotlinCompiler
    ModuleVersion = $ModuleVersion
    ModuleVersionCode = $ModuleVersionCode
    UpdateJsonUrl = $UpdateJsonUrl
}
& "$PSScriptRoot/../kernelsu/Build-MapsModule.ps1" @parameters
