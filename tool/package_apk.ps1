# 一键出包：把已构建的 release APK 复制到桌面项目目录，文件名带上版本与 build 号。
#
# 为什么要有这个脚本：1.1.0+2 到 1.1.4+6 六版都叫同一个名字，装到手机上分不清谁是谁，
# 只能靠 SHA 区分。从 1.1.4+7 起规定：
#   1) pubspec.yaml 的 build 号每次出包 +1；
#   2) 桌面文件名叫「寻烬工具箱-<版本>-build<build号>-试用版.apk」；
#   3) 同目录的试用版只留最近 3 份，更早的移进「归档」子目录。
#
# 脚本只复制与移动，不删除任何文件；全部动作可以用 -DryRun 先看一眼。
param(
    [string]$DesktopDir = "C:\Users\zjf08\Desktop\项目",
    [string]$ApkPath = "",
    [int]$Keep = 3,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($ApkPath)) {
    $ApkPath = Join-Path $root 'build\app\outputs\flutter-apk\app-release.apk'
}
if (-not (Test-Path -LiteralPath $ApkPath)) {
    throw "找不到 APK：$ApkPath（先跑 flutter build apk --release）"
}
if (-not (Test-Path -LiteralPath $DesktopDir -PathType Container)) {
    throw "找不到桌面项目目录：$DesktopDir"
}

# 版本行形如 `version: 1.1.4+7`
$pubspec = Join-Path $root 'pubspec.yaml'
$line = Select-String -LiteralPath $pubspec -Pattern '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)' |
    Select-Object -First 1
if ($null -eq $line) {
    throw "pubspec.yaml 里的 version 不是 <name>+<build> 形式"
}
$versionName = $line.Matches[0].Groups[1].Value
$buildNumber = $line.Matches[0].Groups[2].Value

$target = Join-Path $DesktopDir "寻烬工具箱-$versionName-build$buildNumber-试用版.apk"
$size = (Get-Item -LiteralPath $ApkPath).Length
$sha = (Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash

if ($DryRun) {
    Write-Output "[DryRun] 将复制 $ApkPath"
    Write-Output "[DryRun]      -> $target（$size 字节）"
} else {
    Copy-Item -LiteralPath $ApkPath -Destination $target -Force
    Write-Output "已出包：$target"
    Write-Output "  体积 $size 字节"
    Write-Output "  SHA-256 $sha"
}

# 保留最近的 $Keep 份试用版，更早的移进「归档」（只移动，不删除）
$pattern = '寻烬工具箱-*-试用版*.apk'
$existing = Get-ChildItem -LiteralPath $DesktopDir -Filter $pattern -File |
    Sort-Object LastWriteTime -Descending

$shelf = Join-Path $DesktopDir '归档'
$kept = @()
$moved = @()
$index = 0
foreach ($item in $existing) {
    $index++
    if ($index -le $Keep) {
        $kept += $item.Name
        continue
    }
    $moved += $item.Name
}

Write-Output ''
Write-Output "最近 $Keep 份保留在桌面："
foreach ($name in $kept) { Write-Output "  $name" }

if ($moved.Count -gt 0) {
    Write-Output ''
    Write-Output "更早的 $($moved.Count) 份将移到 归档\："
    foreach ($name in $moved) { Write-Output "  $name" }
    if (-not $DryRun) {
        if (-not (Test-Path -LiteralPath $shelf)) {
            New-Item -ItemType Directory -Path $shelf | Out-Null
        }
        foreach ($item in $existing | Select-Object -Skip $Keep) {
            Move-Item -LiteralPath $item.FullName -Destination (Join-Path $shelf $item.Name)
        }
        Write-Output ''
        Write-Output "已归档到 $shelf"
    }
} else {
    Write-Output ''
    Write-Output '没有需要归档的旧包。'
}
