# 导出「轻量版」APK：只内置前 10 个手工场景的音频，其余 115 个场景的音频移出工程不打包
# 移出的目录放在工程外的临时目录，导出结束后（无论成功失败）都会移回原位
param(
    [string]$Godot = 'D:\game\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64_console.exe',
    [string]$Project = 'D:\WorkSpace\myNoise\game2d',
    [string]$OutApk = 'build\whitenoise_lite.apk'
)
$ErrorActionPreference = 'Stop'

$manifest = Get-Content (Join-Path $Project 'data\audio_packs.json') -Raw -Encoding utf8 | ConvertFrom-Json
$external = @($manifest.packs.PSObject.Properties.Name)
$bundled = @($manifest.bundled)
if ($external.Count -eq 0) { throw 'audio_packs.json 里没有外部音频包列表，请先运行 tools/build_audio_packs.py' }

$stage = Join-Path (Split-Path $Project) '_audio_lite_excluded'
if (Test-Path $stage) {
    $left = @(Get-ChildItem -LiteralPath $stage)
    if ($left.Count -gt 0) { throw "临时目录非空，可能上次导出未恢复，请先检查：$stage" }
}
New-Item -ItemType Directory -Force -Path $stage | Out-Null

$outPath = if ([System.IO.Path]::IsPathRooted($OutApk)) { $OutApk } else { Join-Path $Project $OutApk }
New-Item -ItemType Directory -Force -Path (Split-Path $outPath) | Out-Null

$moved = @()
try {
    foreach ($d in $external) {
        $src = Join-Path (Join-Path $Project 'audio') $d
        if (Test-Path -LiteralPath $src) {
            Move-Item -LiteralPath $src -Destination (Join-Path $stage $d)
            $moved += $d
        }
    }
    $remain = @(Get-ChildItem (Join-Path $Project 'audio') -Directory).Count
    if ($remain -ne $bundled.Count) {
        throw "音频目录数量异常：剩下 $remain 个，应为 $($bundled.Count) 个内置目录"
    }
    Write-Host "已移出 $($moved.Count) 个外部音频目录，剩余 $remain 个内置目录，开始导出轻量版 APK..."
    & $Godot --headless --path $Project --export-debug Android $outPath
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $outPath)) {
        throw "导出失败，退出码 $LASTEXITCODE"
    }
    $mb = [math]::Round((Get-Item -LiteralPath $outPath).Length / 1MB, 1)
    Write-Host "导出成功：$outPath（$mb MB）"
}
finally {
    foreach ($d in $moved) {
        $dst = Join-Path (Join-Path $Project 'audio') $d
        if (-not (Test-Path -LiteralPath $dst)) {
            Move-Item -LiteralPath (Join-Path $stage $d) -Destination $dst
        }
    }
    $still = @(Get-ChildItem -LiteralPath $stage -ErrorAction SilentlyContinue)
    if ($still.Count -eq 0) {
        Remove-Item -LiteralPath $stage -Force -ErrorAction SilentlyContinue
    }
    Write-Host "已移回音频目录，当前 audio 目录数：$(@(Get-ChildItem (Join-Path $Project 'audio') -Directory).Count)"
}