[CmdletBinding(DefaultParameterSetName='Build')]
param(
    [Parameter(Mandatory,ParameterSetName='Build')]
    [Parameter(Mandatory,ParameterSetName='Choose')][string]$StockApk,
    [Parameter(Mandatory,ParameterSetName='List')][switch]$ListPatches,
    [Parameter(Mandatory,ParameterSetName='Choose')][switch]$ChoosePatches,
    [Parameter(ParameterSetName='Build')][string[]]$Patches = @('speed'),
    [switch]$FullGms,
    [Parameter(ParameterSetName='List')][ValidateSet('26.44','26.49','26.50')][string]$MapsVersion = '26.44',
    [string]$DesktopJar,
    [string]$ShindouSource,
    [string]$PatchBundle,
    [switch]$AllowCustomSource,
    [ValidateSet('KernelSU','APK')][string]$OutputMode = 'KernelSU',
    [switch]$UnsignedApk,
    [string]$ModuleVersion,
    [int]$ModuleVersionCode,
    [string]$UpdateJsonUrl,
    [string]$OutputDirectory,
    [hashtable]$MorpheOptions = @{},
    [string]$KotlinCompiler,
    [string]$Jdk,
    [string]$AndroidPlatform,
    [string]$AndroidBuildTools
)
$ErrorActionPreference = 'Stop'
if ($UpdateJsonUrl -or $ModuleVersion -or $ModuleVersionCode) {
    if ($OutputMode -ne 'KernelSU' -or $ModuleVersion -notmatch '^[a-zA-Z0-9.+_-]+$' -or
        $ModuleVersionCode -le 2 -or $UpdateJsonUrl -notmatch '^https://[^\s]+\.json$') {
        throw 'An update-enabled module needs a valid version, versionCode above 2, and HTTPS update JSON URL.'
    }
}
$repo = Split-Path $PSScriptRoot
$build = [IO.Directory]::CreateDirectory((Join-Path $repo 'build')).FullName
function Assert-ShindouRevision($source) {
    $expected = @(
        'a67631eff45286d726472a00bf5429587eb859ac',
        'd3f3fb97aa39e8d382a6f94dca8a63254535ee08'
    )
    $head = Join-Path $source '.git/HEAD'
    # A checkout of the release tag records the commit directly in HEAD.
    if ((Test-Path -LiteralPath $head -PathType Leaf) -and
        (Get-Content -LiteralPath $head -Raw).Trim() -in $expected) { return }

    # Git also supports other checkout layouts, including linked worktrees.
    $git = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($git) {
        $revision = & $git.Source -C $source rev-parse HEAD
        if ($LASTEXITCODE -eq 0 -and $revision -in $expected) { return }
    }
    throw "Cannot verify a supported ShindouAris release in '$source'. Use tag v1.13.0 or v1.17.0."
}

function Resolve-ToolDirectory($argument, $value, $candidates, $requiredFile) {
    if ($value) { $candidates = @($value) }
    foreach ($dir in $candidates) {
        if ($dir -and (Test-Path -LiteralPath (Join-Path $dir $requiredFile) -PathType Leaf)) {
            return (Resolve-Path -LiteralPath $dir).Path
        }
    }
    throw "Set -$argument to the directory containing $requiredFile."
}

$isUpstream = $ListPatches -and $MapsVersion -eq '26.44'
if (!$ListPatches) {
    $toolDirs = @("$build/android-15")
    if ($env:ANDROID_HOME) { $toolDirs += "$env:ANDROID_HOME/build-tools/35.0.0" }
    $tools = Resolve-ToolDirectory AndroidBuildTools $AndroidBuildTools $toolDirs 'aapt2.exe'
    $stock = (Resolve-Path -LiteralPath $StockApk).Path
    $badging = & "$tools/aapt2.exe" dump badging $stock
    if ($LASTEXITCODE -or $badging[0] -notmatch "^package: name='com\.google\.android\.apps\.maps' versionCode='[0-9]+' versionName='([^']+)'") {
        throw 'Supply a stock Google Maps base APK.'
    }
    $actualVersion = $Matches[1]
    $isUpstream = $actualVersion -eq '26.44.06.1006895251'
    if (!$isUpstream -and $actualVersion -notin '26.49.00.1032234246','26.50.00.1037654286') {
        throw "Unsupported Maps APK version $actualVersion."
    }
}
if ($isUpstream) {
    $explicitPatches = $PSBoundParameters.ContainsKey('Patches')
    . "$PSScriptRoot/Build-UpstreamMaps.ps1"
    return
}
if ($OutputMode -eq 'APK' -or $PatchBundle) { throw 'This build path supports a replacement bundle and APK export on Maps 26.44 only.' }
$catalog = [ordered]@{
    'speed' = 'Phone speed overlay'
    'blue-pin' = 'Blue pin (map icons)'
    'refresh' = '120 refresh rate'
    'media-panel' = 'Media panel can be closed'
}
$ids = @($catalog.Keys)
if ($ListPatches -or $ChoosePatches) {
    for ($i = 0; $i -lt $ids.Count; $i++) { Write-Host ("{0}. {1,-13} {2}" -f ($i + 1), $ids[$i], $catalog[$ids[$i]]) }
    if ($ListPatches) { return }
    $answer = Read-Host 'Select patch numbers, separated by commas (Enter = 1)'
    $Patches = if ([string]::IsNullOrWhiteSpace($answer)) { 'speed' } else {
        foreach ($part in $answer.Split(',')) {
            $index = 0
            if (![int]::TryParse($part.Trim(), [ref]$index) -or $index -lt 1 -or $index -gt $ids.Count) {
                throw "Invalid selection '$part'. Choose 1 through $($ids.Count)."
            }
            $ids[$index - 1]
        }
    }
}
$requested = @(foreach ($part in ($Patches -split ',')) { $part.Trim() })
if (!$requested.Count) { throw 'Select at least one patch.' }
foreach ($id in $requested) {
    if (!$catalog.Contains($id)) { throw "Unknown patch '$id'. Use -ListPatches to see the available IDs." }
}
$chosen = @($ids | Where-Object { $requested -contains $_ })
$selected = @($chosen | ForEach-Object { $catalog[$_] })
Add-Type -AssemblyName System.IO.Compression.FileSystem
. "$PSScriptRoot/Write-MapsModule.ps1"
if (!$DesktopJar) { $DesktopJar = Join-Path $build 'morphe-desktop.jar' }
if (!$ShindouSource) { $ShindouSource = Join-Path $build 'shindou' }
if (!$KotlinCompiler) { $KotlinCompiler = Join-Path $build 'kotlinc/bin/kotlinc.bat' }

$localJdks = @(Get-ChildItem -LiteralPath $build -Directory -Filter 'jdk-21*' | Sort-Object Name -Descending | ForEach-Object FullName)
$jdkPath = Resolve-ToolDirectory Jdk $Jdk ($localJdks + @($env:JAVA_HOME)) 'bin/javac.exe'
$platformDirs = @("$build/android-35")
$toolDirs = @("$build/android-15")
if ($env:ANDROID_HOME) {
    $platformDirs += "$env:ANDROID_HOME/platforms/android-35"
    $toolDirs += "$env:ANDROID_HOME/build-tools/35.0.0"
}
$platform = Resolve-ToolDirectory AndroidPlatform $AndroidPlatform $platformDirs 'android.jar'
$tools = Resolve-ToolDirectory AndroidBuildTools $AndroidBuildTools $toolDirs 'aidl.exe'
$stock = (Resolve-Path -LiteralPath $StockApk).Path
$desktop = (Resolve-Path -LiteralPath $DesktopJar).Path
$source = (Resolve-Path -LiteralPath $ShindouSource).Path
$compiler = (Resolve-Path -LiteralPath $KotlinCompiler).Path
$previousJdk = $env:JAVA_HOME
$work = [IO.Directory]::CreateDirectory((Join-Path $build ([guid]::NewGuid().ToString()))).FullName

try {
    $env:JAVA_HOME = $jdkPath
    $classes = [IO.Directory]::CreateDirectory((Join-Path $work 'classes')).FullName
    Assert-ShindouRevision $source
    $mapsSource = "$source/patches/src/main/kotlin/org/ungoogled/patches/maps"
    $patchSources = @((Get-ChildItem "$PSScriptRoot/overlay/*.kt").FullName)
    $patchSources += "$mapsSource/ui/refreshrate/FrameRateHooks.kt","$mapsSource/misc/MediaPanelClosePatch.kt"
    & $compiler -jvm-target 17 -Xcontext-parameters -classpath $desktop -d $classes @patchSources
    if ($LASTEXITCODE) { throw 'Kotlin compilation failed.' }

    $generated = [IO.Directory]::CreateDirectory((Join-Path $work 'generated')).FullName
    # Resolve IDs and obfuscated file paths from this particular base APK.
    if ('blue-pin' -in $chosen -or 'media-panel' -in $chosen) {
        $table = & "$tools/aapt2.exe" dump resources $stock
        if ($LASTEXITCODE) { throw 'Could not read the Maps resource table.' }
        $properties = @()
        if ('blue-pin' -in $chosen) {
            $svgInputs = [IO.Directory]::CreateDirectory("$classes/pins").FullName
            $original = [IO.Compression.ZipFile]::OpenRead($stock)
            try {
                foreach ($name in 'ic_maps_pin_icon_2020','car_ic_logo_pin') {
                    $entry = @($table | Select-String "^\s*resource 0x[0-9a-f]+ raw/$name\s*$" -Context 0,1)
                    if ($entry.Count -ne 1 -or $entry[0].Context.PostContext[0] -notmatch '\(file\) (res/\S+\.svg)\s*$') {
                        throw "Missing SVG for raw/$name."
                    }
                    $path = $Matches[1]
                    $properties += "raw/$name=$path"
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($original.GetEntry($path), "$svgInputs/$name.svg")
                }
            } finally { $original.Dispose() }
        }
        if ('media-panel' -in $chosen) {
            $fields = foreach ($key in 'id/nav_sheet','id/header','id/media_app_remote_control',
                    'string/MINIMIZE_MEDIA_REMOTE_CONTROL_CONTENT_DESCRIPTION','string/EXPAND_MEDIA_REMOTE_CONTROL_CONTENT_DESCRIPTION') {
                $entry = @($table | Select-String "^\s*resource (0x[0-9a-f]+) $key\s*$")
                if ($entry.Count -ne 1) { throw "Missing Maps resource $key." }
                $number = $entry[0].Matches[0].Groups[1].Value
                $properties += "$key=$number"
                "static final int $($key.Replace('/','_')) = $number;"
            }
            [IO.File]::WriteAllText("$generated/Res.java", "package org.ungoogled.ui; final class Res { $($fields -join ' ') }")
        }
        [IO.File]::WriteAllLines("$classes/maps-input.properties", [string[]]$properties)
    }
    . "$PSScriptRoot/New-MapsExtension.ps1"
    New-MapsExtension -IncludeMediaPanel:('media-panel' -in $chosen)
    $mpp = Join-Path $work 'maps-desktop.mpp'
    & "$jdkPath/bin/jar.exe" cf $mpp -C $classes .
    if ($LASTEXITCODE) { throw 'Could not create the desktop patch bundle.' }

    $selection = foreach ($name in $selected) { '-e'; $name }
    $payload = Join-Path $work 'maps.apk'
    $report = Join-Path $work 'report.json'
    & "$jdkPath/bin/java.exe" -Xmx4g '-Duser.language=en' '-Duser.country=US' -jar $desktop patch --exclusive --unsigned --bytecode-mode=FULL -p $mpp @selection -r $report -o $payload $stock
    if ($LASTEXITCODE) { throw 'Maps patching failed.' }
    $result = Get-Content -Raw -LiteralPath $report | ConvertFrom-Json
    if (!$result.success -or $result.packageName -ne 'com.google.android.apps.maps' -or
        (Compare-Object $selected @($result.appliedPatches))) { throw 'Unexpected package or patch selection.' }
    if ((Get-ManifestHash $stock) -ne (Get-ManifestHash $payload)) { throw 'Maps manifest changed.' }

    $dist = [IO.Directory]::CreateDirectory((Join-Path $repo 'dist')).FullName
    $suffix = if (($chosen -join '-') -ne 'speed') { '-' + ($chosen -join '-') } else { '' }
    $target = "$dist/Maps-Speed-KernelSU-$($result.packageVersion)$suffix.zip"
    Write-MapsModule $target
} finally {
    $env:JAVA_HOME = $previousJdk
    if ((Split-Path $work) -eq $build) { Remove-Item -LiteralPath $work -Recurse -Force }
}
