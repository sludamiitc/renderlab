# 把 vendor/imgui 换成 GitHub 上游的 git 仓库
#
# 背景：当前 vendor/imgui 里的源码是从别处拷贝来的 imgui 1.92.9b（不是 git 仓库，
#       无法 git pull 升级）。本脚本克隆 ocornut/imgui 本体替换它，之后就能
#       `git -C vendor/imgui pull` 正常升级。
#
# 前置：需要一个能连 GitHub 的网络。你的 .gitconfig 里配的是
#       http.https://github.com.proxy = http://127.0.0.1:7993
#       —— 先把那个代理客户端开起来。
#
# 用法：
#   .\tools\fetch_vendor.ps1                     # 用 gitconfig 里的代理
#   .\tools\fetch_vendor.ps1 -Proxy http://127.0.0.1:7890
#   .\tools\fetch_vendor.ps1 -Tag v1.92.9 -NoProxy

[CmdletBinding()]
param(
  [string]$Tag = 'v1.92.9b',
  [string]$Proxy,
  [switch]$NoProxy
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Root   = Split-Path -Parent $PSScriptRoot
$Target = Join-Path $Root 'vendor/imgui'
$Stage  = Join-Path $Root 'vendor/_imgui_upstream'
$Lib    = Join-Path $Root 'vendor/lib/libimgui.a'

$gitArgs = @()
if ($NoProxy) {
  $gitArgs += @('-c', 'http.https://github.com.proxy=', '-c', 'https.https://github.com.proxy=')
} elseif ($Proxy) {
  $gitArgs += @('-c', "http.https://github.com.proxy=$Proxy",
                '-c', "https.https://github.com.proxy=$Proxy")
}

Write-Host "[1/4] 连通性检查"
& git @gitArgs ls-remote --heads https://github.com/ocornut/imgui.git 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host "  连不上 GitHub。" -ForegroundColor Red
  Write-Host "  你的代理是 $(git config --get http.https://github.com.proxy)，先把它开起来；"
  Write-Host "  或者用 .\tools\fetch_vendor.ps1 -Proxy http://127.0.0.1:<端口>"
  exit 1
}
Write-Host "  ok"

if (Test-Path $Stage) { Remove-Item $Stage -Recurse -Force }

Write-Host "[2/4] clone $Tag"
& git @gitArgs clone --depth 1 --branch $Tag https://github.com/ocornut/imgui.git $Stage
if ($LASTEXITCODE -ne 0) { throw 'clone 失败' }

foreach ($need in @('imgui.h', 'imgui.cpp', 'backends/imgui_impl_sdl3.cpp',
                    'backends/imgui_impl_opengl3.cpp', 'backends/imgui_impl_opengl3_loader.h')) {
  if (-not (Test-Path (Join-Path $Stage $need))) { throw "上游缺文件: $need" }
}
Write-Host "  ok（版本 $(Select-String -Path (Join-Path $Stage 'imgui.h') -Pattern '#define IMGUI_VERSION ' | ForEach-Object { $_.Line -replace '.*\"(.*)\".*','$1' })）"

Write-Host "[3/4] 替换 vendor/imgui"
if (Test-Path $Target) {
  $old = Join-Path $Root 'vendor/_imgui_old'
  if (Test-Path $old) { Remove-Item $old -Recurse -Force }
  Move-Item $Target $old
  Move-Item $Stage $Target
  Remove-Item $old -Recurse -Force
} else {
  Move-Item $Stage $Target
}

Write-Host "[4/4] 丢弃旧的 libimgui.a"
if (Test-Path $Lib) { Remove-Item $Lib -Force }
Write-Host ""
Write-Host "完成。现在跑：  .\build.ps1" -ForegroundColor Green
Write-Host "之后升级：      git -C vendor/imgui pull  （然后删掉 vendor/lib/libimgui.a 重新构建）"
