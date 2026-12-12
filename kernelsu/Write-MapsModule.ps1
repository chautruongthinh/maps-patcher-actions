function Get-ManifestHash($apk) {
    $zip = [IO.Compression.ZipFile]::OpenRead($apk)
    try {
        $stream = $zip.GetEntry('AndroidManifest.xml').Open()
        try { (Get-FileHash -Algorithm SHA256 -InputStream $stream).Hash }
        finally { $stream.Dispose() }
    } finally { $zip.Dispose() }
}

function Write-MapsModule($target) {
    foreach ($item in @{stock=$stock; payload=$payload}.GetEnumerator()) {
        $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $item.Value).Hash.ToLowerInvariant()
        [IO.File]::WriteAllText("$work/$($item.Key).sha256", "$hash`n", [Text.Encoding]::ASCII)
    }
    $tempZip = Join-Path $work 'module.zip'
    $zip = [IO.Compression.ZipFile]::Open($tempZip, 'Create')
    try {
        $files = @(Get-ChildItem -File "$PSScriptRoot/module" | Where-Object Name -ne 'module.prop')
        $metadata = (Get-Content -Raw "$PSScriptRoot/module/module.prop") -replace '(?m)^description=[^\r\n]*',("description=" + ($selected -join ', '))
        if ($UpdateJsonUrl) {
            $metadata = $metadata -replace '(?m)^version=[^\r\n]*', "version=$ModuleVersion"
            $metadata = $metadata -replace '(?m)^versionCode=[^\r\n]*', "versionCode=$ModuleVersionCode"
            $metadata = $metadata.TrimEnd() + "`nupdateJson=$UpdateJsonUrl`n"
        }
        [IO.File]::WriteAllText("$work/module.prop", $metadata.Replace("`r`n","`n"))
        $files += Get-Item "$work/module.prop",$payload,"$work/stock.sha256","$work/payload.sha256"
        $files += Get-Item "$source/LICENSE","$source/NOTICE" -ErrorAction SilentlyContinue
        foreach ($file in $files) {
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $file.Name)
        }
    } finally { $zip.Dispose() }
    Move-Item -LiteralPath $tempZip -Destination $target -Force
    Write-Output $target
}
