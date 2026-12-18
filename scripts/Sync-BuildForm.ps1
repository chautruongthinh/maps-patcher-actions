param(
    [string]$Repository = 'ShindouAris/morphe-patches',
    [string]$Tag,
    [ValidateSet('stable','dev')][string]$Channel = 'stable',
    [string]$FormPath = "$PSScriptRoot/../.github/ISSUE_TEMPLATE/build-maps.yml"
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/MapsPatchCatalog.ps1"
if ($Tag -and $Tag -notmatch '^[A-Za-z0-9.+_-]+$') { throw 'Tag nguồn không hợp lệ.' }
$release = & "$PSScriptRoot/Get-PatchRelease.ps1" -Repository $Repository -Tag $Tag -CatalogOnly -Channel $Channel
$policy = Get-MapsPatchPolicy
$version = '26.44.06.1006895251'
$names = @(Get-CompatibleMapsPatch $release.Catalog $version | ForEach-Object name | Sort-Object -Unique)
if (!$names.Count) { throw "Nguồn này không có patch cho Google Maps $version." }
$common = @($names | Where-Object { $_ -notin ($policy.AlwaysBlocked + $policy.RequiredApk + $policy.ApkOnly + $policy.PhoneOverlay) })
$apk = @($names | Where-Object { $_ -in $policy.ApkOnly })
$root = @($policy.PhoneOverlay | Where-Object {
    $release.Repository -eq 'ShindouAris/morphe-patches' -or $release.SHA256 -in $policy.TestedOverlayBundles
})

function Format-Checkboxes([string]$Id, [string]$Label, [string]$Description, [string[]]$Choices) {
    if (!$Choices.Count) { return }
    '  - type: checkboxes'
    "    id: $Id"
    '    attributes:'
    "      label: $Label"
    "      description: $Description"
    '      options:'
    foreach ($name in $Choices) {
        if ($name -match '[\x00-\x1f\x7f,]') { throw "Tên patch không tương thích với biểu mẫu: $name" }
        "        - label: $(ConvertTo-Json -Compress -InputObject $name)"
    }
}

$options = @(
    '  # BEGIN PATCH OPTIONS'
    Format-Checkboxes common 'Patch dùng chung' 'Để trống tất cả các nhóm patch để dùng cấu hình mặc định.' $common
    Format-Checkboxes root 'Patch cho KernelSU' 'Đồng hồ tốc độ VIETMAP LIVE hoặc Waze Mod trên màn hình điện thoại.' $root
    Format-Checkboxes apk 'Patch cho APK MicroG-RE' 'Android Auto Car App Library cần dịch vụ mới trong manifest. Các patch MicroG-RE và đổi tên gói được tự động thêm.' $apk
    '  # END PATCH OPTIONS'
)
$source = @('      value: ' + (ConvertTo-Json -InputObject $release.Repository -Compress) + ' # PATCH REPOSITORY')
$sourceTag = @('      # BEGIN PATCH TAG')
if ($Tag) { $sourceTag += '      value: ' + (ConvertTo-Json -InputObject $release.Tag -Compress) }
$sourceTag += '      # END PATCH TAG'

$form = (Get-Content -LiteralPath $FormPath -Raw -Encoding UTF8).Replace("`r`n", "`n")
$form = [regex]::Replace($form, '(?ms)^  # BEGIN PATCH OPTIONS\n.*?^  # END PATCH OPTIONS$', { $options -join "`n" })
$form = [regex]::Replace($form, '(?m)^      value: .* # PATCH REPOSITORY$', { $source -join "`n" })
$form = [regex]::Replace($form, '(?ms)^      # BEGIN PATCH TAG\n.*?^      # END PATCH TAG$', { $sourceTag -join "`n" })
Set-Content -LiteralPath $FormPath -Value $form -Encoding utf8NoBOM -NoNewline
Write-Output "$($release.Repository) $($release.Tag): $($common.Count + $apk.Count + $root.Count) ô chọn."
