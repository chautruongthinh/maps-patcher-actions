# Called by Build-MapsModule.ps1 after detecting the stock Maps version.
$version = '26.44.06.1006895251'
if (!$ShindouSource) { $ShindouSource = "$build/shindou" }
$source = (Resolve-Path -LiteralPath $ShindouSource).Path
if (!$AllowCustomSource) { Assert-ShindouRevision $source }
$metadata = Get-Content -Encoding UTF8 -Raw "$source/patches-list.json" | ConvertFrom-Json
$catalog = @(foreach ($patch in $metadata.patches) {
    if ($patch.compatiblePackages | Where-Object { $_.packageName -eq 'com.google.android.apps.maps' -and (!$_.targets -or $version -in $_.targets.version) }) {
        $patch.name
    }
})
if ((!$AllowCustomSource -and $metadata.version -notin '1.13.0','1.14.1','1.17.0') -or !$catalog.Count) { throw 'The selected source has no compatible Google Maps patches.' }
$blocked = @{
    'Add microG-RE support' = 'requires microG-RE'
    'Add original microG support' = 'requires microG'
    'Change package name' = 'the module mounts the original Maps package'
    'Change app name' = 'Android reads the label from the installed manifest'
    'Android Auto Car App Library' = 'requires registering MapsCarAppService when Android installs the APK; choose the MicroG-RE APK'
    'Follow playing media' = 'requires a service in the installed manifest'
}
$catalog += 'Phone speed overlay'
$defaults = '120 refresh rate','Blue pin','Customization screen','Media panel can be closed','Review counts in navigation search','Speeding chime','Zoom controls in navigation','Phone speed overlay'
if ($ChoosePatches -or $ListPatches) {
    Write-Host "Google Maps $version | source v$($metadata.version) (1-$($catalog.Count)) | KernelSU add-on (33)"
    for ($i = 0; $i -lt $catalog.Count; $i++) {
        $name = $catalog[$i]
        $status = if ($OutputMode -eq 'KernelSU' -and $blocked.ContainsKey($name)) { " [unavailable: $($blocked[$name])]" } elseif ($name -in $defaults) { ' [default]' } else { '' }
        Write-Host ('{0,2}. {1}{2}' -f ($i+1), $name, $status)
    }
    if ($ListPatches) { return }
    $answer = Read-Host 'Select numbers separated by commas (Enter = defaults)'
}
$requested = if ($FullGms) { @($catalog | Where-Object { !$blocked.ContainsKey($_) }) }
elseif ($ChoosePatches -and $answer.Trim()) { $answer -split ',' }
    elseif (!$ChoosePatches -and $explicitPatches) { $Patches -split ',' }
    else { $defaults }
$selectedNames = @(foreach ($part in $requested) {
    $value = $part.Trim()
    if ($value -match '^\d+$') {
        $n = [int]$value
        if ($n -lt 1 -or $n -gt $catalog.Count) { throw "Invalid patch number '$n'." }
        $value = $catalog[$n-1]
    }
    if ($value -eq 'speed') { $value = 'Phone speed overlay' }
    if ($value -notin $catalog) { throw "Unknown patch '$value'. Use -ListPatches." }
    if ($blocked.ContainsKey($value) -and $OutputMode -eq 'KernelSU') {
        if (!$ChoosePatches) { throw "Cannot select '$value' for this module: $($blocked[$value])." }
        Write-Warning "Skipping '$value': $($blocked[$value])."
        continue
    }
    $value
})
if ('Phone speed overlay' -in $selectedNames -and 'Customization screen' -notin $selectedNames) {
    Write-Host 'Including Customization screen (13) for the phone speed settings.'
    $selectedNames += 'Customization screen'
}
$selected = @($catalog | Where-Object { $_ -in $selectedNames })
if (!$selected.Count) { throw 'Select at least one patch.' }
$bundle = if ($PatchBundle) { (Resolve-Path -LiteralPath $PatchBundle).Path } else { "$build/shindou-$($metadata.version).mpp" }
$knownBundles = @{
    '1.13.0' = '6B7E1CA5BEF3F0A4EF39CE5ADDA2AF31DF0CAC35C8CD84D0353800A00AF55267'
    '1.14.1' = '6BCB4340D3A40BC3CB3C4C8D3B44D62C8775FA75C3C8C261AABDE0209408F1B9'
    '1.17.0' = 'E9B637EE343FD261670814CD433682D76196F474DE5CAC4DEA96CD98DEB385C5'
}
if (!$AllowCustomSource -and $knownBundles[$metadata.version] -and (Get-FileHash -LiteralPath $bundle).Hash -ne $knownBundles[$metadata.version]) {
    throw "Use the original ShindouAris v$($metadata.version) release bundle, or enable custom source mode."
}
if (!$DesktopJar) { $DesktopJar = "$build/morphe-desktop-2.7.0-all.jar" }
$desktop = (Resolve-Path -LiteralPath $DesktopJar).Path
$jdks = @(Get-ChildItem $build -Directory -Filter 'jdk-21*' | Sort-Object Name -Descending | ForEach-Object FullName)
$jdkPath = Resolve-ToolDirectory Jdk $Jdk ($jdks + @($env:JAVA_HOME)) 'bin/javac.exe'
$java = "$jdkPath/bin/java.exe"
$certs = & $java -jar "$tools/lib/apksigner.jar" verify --print-certs $stock
$knownSigners = 'f0fd6c5b410f25cb25c3b53346c8972fae30f8ee7411df910480ad6b2d60db83','7ce83c1b71f3d572fed04c8d40c5cb10ff75e6d87d9df6fbd53f0468c2905053'
if ($LASTEXITCODE -or !($certs -match '^Signer (?:#\d+|\([^)]+\)) certificate SHA-256 digest: ')) { throw 'Could not verify the Google Maps APK signature.' }
foreach ($line in ($certs -match '^Signer (?:#\d+|\([^)]+\)) certificate SHA-256 digest: ')) {
    if (($line -split ': ')[-1] -notin $knownSigners) { throw 'Expected a Google-signed Maps APK.' }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
. "$PSScriptRoot/Write-MapsModule.ps1"
$previousJdk = $env:JAVA_HOME
$work = [IO.Directory]::CreateDirectory((Join-Path $build ([guid]::NewGuid().ToString()))).FullName
try {
    $env:JAVA_HOME = $jdkPath
    $selection = @('-p',$bundle)
    foreach ($name in $selected) {
        if ($name -eq 'Phone speed overlay') { continue }
        $selection += '-e',$name
        foreach ($option in $MorpheOptions[$name]) { $selection += "-O=$option" }
    }
    if ('Phone speed overlay' -in $selected) {
        $platformDirs = @("$build/android-35")
        if ($env:ANDROID_HOME) { $platformDirs += "$env:ANDROID_HOME/platforms/android-35" }
        $platform = Resolve-ToolDirectory AndroidPlatform $AndroidPlatform $platformDirs 'android.jar'
        if (!$KotlinCompiler) { $KotlinCompiler = "$build/kotlinc/bin/kotlinc.bat" }
        $compiler = (Resolve-Path -LiteralPath $KotlinCompiler).Path
        $classes = [IO.Directory]::CreateDirectory("$work/classes").FullName
        $generated = [IO.Directory]::CreateDirectory("$work/generated").FullName
        $constants = "$source/patches/src/main/kotlin/org/ungoogled/patches/shared/Constants.kt"
        & $compiler -jvm-target 17 -Xcontext-parameters -classpath $desktop -d $classes "$PSScriptRoot/PhoneSpeed44.kt" "$PSScriptRoot/overlay/TrafficIcons.kt" $constants
        if ($LASTEXITCODE) { throw 'Could not compile the phone speed patch.' }
        . "$PSScriptRoot/New-MapsExtension.ps1"
        New-MapsExtension -IsolateSpeedClasses
        $phoneBundle = "$work/phone.mpp"
        & "$jdkPath/bin/jar.exe" cf $phoneBundle -C $classes .
        if ($LASTEXITCODE) { throw 'Could not package phone speed patch.' }
        $selection += '-p',$phoneBundle,'-e','Phone speed overlay'
    }
    $rawApk = "$work/upstream.apk"
    $report = "$work/report.json"
    $patchArguments = @('patch','--exclusive','--save-original=OFF','-t',"$work/patcher",'-r',$report,'-o',$rawApk)
    if ($OutputMode -eq 'KernelSU' -or $UnsignedApk) { $patchArguments += '--unsigned' }
    $patchArguments += $selection
    $patchArguments += $stock
    & $java -Xmx5g '-Duser.language=en' '-Duser.country=US' -jar $desktop @patchArguments
    if ($LASTEXITCODE) { throw 'Morphe patching failed.' }
    $result = Get-Content -Raw $report | ConvertFrom-Json
    if (!$result.success -or $result.failedPatches.Count -or $result.packageVersion -ne $version -or
        $result.packageName -ne 'com.google.android.apps.maps' -or (Compare-Object $selected @($result.appliedPatches))) {
        throw 'Morphe did not apply the exact patch selection.'
    }

    if ($OutputMode -eq 'APK') {
        $payload = $rawApk
        if ($UnsignedApk) {
            $payload = "$work/aligned.apk"
            & "$tools/zipalign.exe" -P 16 -f 4 $rawApk $payload
            if ($LASTEXITCODE) { throw 'APK alignment failed.' }
        }
        & "$tools/zipalign.exe" -c -P 16 4 $payload
        if ($LASTEXITCODE) { throw 'Morphe output APK is misaligned.' }
        if (!$UnsignedApk) {
            & $java -jar "$tools/lib/apksigner.jar" verify $payload
            if ($LASTEXITCODE) { throw 'Morphe output APK signature is invalid.' }
        }
        $dist = [IO.Directory]::CreateDirectory($(if ($OutputDirectory) { $OutputDirectory } else { "$repo/dist" })).FullName
        $suffix = ($selected | ForEach-Object { [array]::IndexOf($catalog,$_) + 1 }) -join '-'
        $target = Join-Path $dist "Maps-Morphe-$version-$suffix.apk"
        Copy-Item -LiteralPath $payload -Destination $target -Force
        Write-Output $target
        return
    }

    # Android already registered the original manifest when the boot-completed mount runs.
    $manifestHash = Get-ManifestHash $stock
    if ((Get-ManifestHash $rawApk) -ne $manifestHash) {
        $original = [IO.Compression.ZipFile]::OpenRead($stock)
        try {
            $manifestFile = "$work/AndroidManifest.xml"
            [IO.Compression.ZipFileExtensions]::ExtractToFile($original.GetEntry('AndroidManifest.xml'), $manifestFile)
        } finally { $original.Dispose() }
        $edited = [IO.Compression.ZipFile]::Open($rawApk, 'Update')
        try {
            $edited.GetEntry('AndroidManifest.xml').Delete()
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($edited, $manifestFile, 'AndroidManifest.xml')
        } finally { $edited.Dispose() }
    }
    $payload = "$work/maps.apk"
    & "$tools/zipalign.exe" -P 16 -f 4 $rawApk $payload
    if ($LASTEXITCODE) { throw 'APK alignment failed.' }
    & "$tools/zipalign.exe" -c -P 16 4 $payload
    if ($LASTEXITCODE) { throw 'Patched APK is misaligned.' }
    if ((Get-ManifestHash $payload) -ne $manifestHash) { throw 'Stock manifest mismatch.' }
    $dist = [IO.Directory]::CreateDirectory($(if ($OutputDirectory) { $OutputDirectory } else { "$repo/dist" })).FullName
    $suffix = ($selected | ForEach-Object { [array]::IndexOf($catalog,$_) + 1 }) -join '-'
    Write-MapsModule "$dist/Maps-KernelSU-$version-$suffix.zip"
} finally {
    $env:JAVA_HOME = $previousJdk
    if ((Split-Path $work) -eq $build) { Remove-Item -LiteralPath $work -Recurse -Force }
}
