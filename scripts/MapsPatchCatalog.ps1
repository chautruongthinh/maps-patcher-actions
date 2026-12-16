function Get-CompatibleMapsPatch($Metadata, [string]$Version) {
    $Metadata.patches | Where-Object {
        $_.compatiblePackages | Where-Object {
            $_.packageName -eq 'com.google.android.apps.maps' -and (!$_.targets -or $Version -in $_.targets.version)
        }
    }
}

function Get-MapsPatchPolicy {
    @{
        AlwaysBlocked = @('Add original microG support', 'Bypass Play Services checks')
        RequiredApk = @('Add microG-RE support', 'Change package name')
        ApkOnly = @('Android Auto Car App Library', 'Change app name', 'Follow playing media', 'Remove permissions')
        PhoneOverlay = 'Phone speed overlay'
        TestedOverlayBundles = @(
            '6B7E1CA5BEF3F0A4EF39CE5ADDA2AF31DF0CAC35C8CD84D0353800A00AF55267'
            '6BCB4340D3A40BC3CB3C4C8D3B44D62C8775FA75C3C8C261AABDE0209408F1B9'
            'E9B637EE343FD261670814CD433682D76196F474DE5CAC4DEA96CD98DEB385C5'
        )
    }
}
