function New-MapsExtension([switch]$IsolateSpeedClasses, [switch]$IncludeMediaPanel) {
    $javaClasses = [IO.Directory]::CreateDirectory((Join-Path $work 'java-classes')).FullName
    $aidl = (Resolve-Path "$source/extensions/traffic-data/aidl").Path
    foreach ($file in Get-ChildItem "$aidl/com/wazemod/api/*.aidl") {
        & "$tools/aidl.exe" "-p$platform/framework.aidl" "-I$aidl" "-o$generated" $file.FullName
        if ($LASTEXITCODE) { throw "AIDL failed for $($file.Name)." }
    }
    $car = "$source/extensions/extension/src/main/java/org/ungoogled/car"
    $ui = "$source/extensions/extension/src/main/java/org/ungoogled/ui"
    $sources = @(foreach ($name in 'MapsViews','OverlayPlacement','OverlaySettings','SpeedLimitSign','VietmapWidgetReader',
            'WazeAlertRail','WazeData','WazeModClient','WazeOverlayIcons','WazeSpeedometer') { "$car/$name.java" })
    $sources += "$ui/Vi.java"
    $overlayJava = if ($IsolateSpeedClasses) { "$PSScriptRoot/overlay/java/org/ungoogled/car" } else { "$PSScriptRoot/overlay/java" }
    $sources += (Get-ChildItem -Recurse $overlayJava,"$generated" -Filter '*.java').FullName
    if ($IncludeMediaPanel) { $sources += "$car/../ui/MediaPanel.java" }
    if ($IsolateSpeedClasses) {
        # Keep Binder descriptors and action strings intact while relocating Java class references.
        $relocated = [IO.Directory]::CreateDirectory("$work/phone-src").FullName
        $sources = @(foreach ($file in $sources) {
            $code = [IO.File]::ReadAllText($file).Replace('package org.ungoogled.car;', 'package local.maps.speed.car;')
            $code = [regex]::Replace($code, '"(?:\\.|[^"\\])*"|\bcom\.wazemod\.api\b', {
                param($match)
                if ($match.Value.StartsWith('"')) { return $match.Value }
                return 'local.maps.speed.api'
            })
            $dest = Join-Path $relocated ([IO.Path]::GetFileName($file))
            [IO.File]::WriteAllText($dest, $code)
            $dest
        })
    }
    & "$jdkPath/bin/javac.exe" --release 8 -encoding UTF-8 -classpath "$platform/android.jar" -d $javaClasses @sources
    if ($LASTEXITCODE) { throw 'Speed overlay compilation failed.' }
    & "$jdkPath/bin/jar.exe" cf "$work/overlay.jar" -C $javaClasses .
    if ($LASTEXITCODE) { throw 'Could not package compiled overlay classes.' }
    $dex = [IO.Directory]::CreateDirectory((Join-Path $work 'dex')).FullName
    & "$jdkPath/bin/java.exe" -cp "$tools/lib/d8.jar" com.android.tools.r8.D8 --min-api 32 --lib "$platform/android.jar" --output $dex "$work/overlay.jar"
    if ($LASTEXITCODE) { throw 'DEX generation failed.' }
    $ext = [IO.Directory]::CreateDirectory((Join-Path $classes 'extensions')).FullName
    Copy-Item -LiteralPath "$dex/classes.dex" -Destination "$ext/overlay.mpe"
    $assets = [IO.Directory]::CreateDirectory((Join-Path $classes 'maps')).FullName
    Copy-Item -LiteralPath "$source/patches/src/main/resources/maps/waze" -Destination "$assets/waze" -Recurse
}
