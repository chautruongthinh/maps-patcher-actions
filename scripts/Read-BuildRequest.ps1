[CmdletBinding(DefaultParameterSetName='Event')]
param(
    [Parameter(Mandatory, ParameterSetName='Event')][string]$EventPath,
    [Parameter(Mandatory, ParameterSetName='Issue')][string]$Body
)

$ErrorActionPreference = 'Stop'
if ($PSCmdlet.ParameterSetName -eq 'Event') {
    $event = Get-Content -LiteralPath $EventPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $Body = $event.issue.body
}
$sections = @{}
foreach ($section in [regex]::Matches($Body, '(?ms)^### (?<name>[^\r\n]+)\r?\n(?<value>.*?)(?=^### |\z)')) {
    $name = $section.Groups['name'].Value.Trim()
    if ($sections.ContainsKey($name)) { throw "Mục bị lặp trong biểu mẫu: $name" }
    $value = $section.Groups['value'].Value.Trim()
    if ($value -ne '_No response_') { $sections[$name] = $value }
}

function Get-CheckedItems([string]$Section) {
    foreach ($match in [regex]::Matches($sections[$Section] ?? '', '(?mi)^- \[x\] ([^\r\n]+)')) {
        $match.Groups[1].Value.Trim()
    }
}

$output = switch ($sections['Đầu ra']) {
    'Module KernelSU' { 'kernelsu' }
    'Module KernelSU và phát hành bản cập nhật' { 'kernelsu' }
    'Module KernelSU (chỉ build ZIP)' { 'kernelsu' }
    'APK MicroG-RE' { 'microg' }
    'Cả module KernelSU và APK MicroG-RE' { 'both' }
    default { throw 'Chọn loại tệp muốn build ở mục Đầu ra.' }
}
$patches = @(Get-CheckedItems 'Patch dùng chung')
$root = @(Get-CheckedItems 'Patch cho KernelSU')
$apk = @(Get-CheckedItems 'Patch cho APK MicroG-RE')
if ($output -eq 'kernelsu' -and ($apk.Count -or $sections['Tên gói APK'] -or $sections['Tên hiển thị APK'])) {
    throw 'Bỏ chọn nhóm patch APK MicroG-RE và để trống các mục dành cho APK khi build KernelSU.'
}
if ($output -eq 'microg' -and $root.Count) { throw 'Bỏ chọn Phone speed overlay trong nhóm KernelSU khi build APK.' }

$repository = $sections['Repo patch']
if (!$repository) { $repository = 'ShindouAris/morphe-patches' }
$repository = $repository -replace '^https://github\.com/', '' -replace '(?:\.git)?/?$', ''
if ($repository -notmatch '^[\w.-]+/[\w.-]+$') { throw 'Repo patch phải có dạng owner/repo hoặc URL GitHub.' }
$tag = $sections['Tag nguồn']
if ($tag -and $tag -notmatch '^[A-Za-z0-9.+_-]+$') { throw 'Tag nguồn không hợp lệ.' }
$channel = switch ($sections['Kênh source']) {
    'DEV' { 'dev' }
    'Stable' { 'stable' }
    default { 'stable' }
}
$publish = $output -ne 'microg' -and $sections['Đầu ra'] -ne 'Module KernelSU (chỉ build ZIP)'
if ($publish -and $tag) { throw 'Để trống Tag nguồn khi phát hành để lấy release mới nhất của kênh đã chọn.' }

$result = [ordered]@{
    output = $output
    publish = $publish.ToString().ToLowerInvariant()
    patch_repository = $repository
    patch_tag = $tag
    patch_channel = $channel
    root_patches = if ($output -ne 'microg') { (($patches + $root) | Select-Object -Unique) -join ',' }
    apk_patches = if ($output -ne 'kernelsu') { (($patches + $apk) | Select-Object -Unique) -join ',' }
    apk_package = $sections['Tên gói APK']
    apk_name = $sections['Tên hiển thị APK']
}
foreach ($item in $result.GetEnumerator()) {
    if ($item.Value -match '[\x00-\x1f\x7f]') { throw "Mục $($item.Key) phải nằm trên một dòng." }
}
$result
