# tools/gen_compile_db.ps1 —— 扫描 src/ 下所有 .cpp / .cppm，生成 compile_commands.json
#
#   .\tools\gen_compile_db.ps1             Debug 选项（-O1 -g）
#   .\tools\gen_compile_db.ps1 -Release    Release 选项（-O2 -DNDEBUG）
#   .\tools\gen_compile_db.ps1 -List       只打印扫描结果与模块关系，不写文件
#   .\tools\gen_compile_db.ps1 -Check      只做结构检查，不写文件
#   .\tools\gen_compile_db.ps1 -Quiet      不打印扫描表
#
# 规则：
#   * 递归扫描 <root>/src 下所有 *.cppm 与 *.cpp，不维护任何手写文件列表
#   * 目标文件保留相对目录：src/entity/loader.cpp -> out/obj/entity/loader.o
#     （旧的 out/obj/<stem>.o 扁平命名会让 entity/resource.cpp 与 render/resource.cpp 撞车）
#   * 编译选项与 build.ps1 的 $MOD 逐字一致：clangd 看到的必须等于 g++ 真正看到的
#   * 输出的 JSON 无 BOM（Windows PowerShell 的 utf8 编码带 BOM，clangd 会拒绝解析）
#
# 结构检查（只告警，不阻断）：
#   * .cppm 里没有 `export module`            -> 它不是接口单元
#   * .cpp 里出现 `export module`             -> 实现单元不许 export
#   * .cpp 声明 `module M;` 但没有对应接口   -> 实现单元找不到接口单元
#   * 多个文件声明同名模块                    -> 模块名冲突
#   * 0 字节文件                              -> 按空 TU 处理

[CmdletBinding()]
param(
  [switch]$Release,
  [switch]$List,
  [switch]$Check,
  [switch]$Quiet
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Root   = Split-Path -Parent $PSScriptRoot
$Src    = Join-Path $Root 'src'
$Vendor = Join-Path $Root 'vendor'
$Out    = Join-Path $Root 'out'
$Json   = Join-Path $Root 'compile_commands.json'

if (-not (Test-Path -LiteralPath $Src)) { throw "找不到源码目录: $Src" }

# Windows -> POSIX 分隔符，JSON 里统一用 /（clangd 对两种都接受，但统一了 diff 才干净）
function To-Slash([string]$p) { return $p.Replace('\', '/') }

function Read-Text([string]$path) {
  try { return [IO.File]::ReadAllText($path) } catch { return '' }
}

# ---------------------------------------------------------------- 1) 扫描
$found = @(Get-ChildItem -LiteralPath $Src -Recurse -File -ErrorAction SilentlyContinue |
           Where-Object { $_.Extension -eq '.cppm' -or $_.Extension -eq '.cpp' })
if ($found.Count -eq 0) { throw "在 $Src 下没找到任何 .cpp/.cppm" }

# 接口单元排前面：build.ps1 就需要先有 .gcm 才能编实现单元
$rank  = @{ '.cppm' = 0; '.cpp' = 1 }
$files = @($found | Sort-Object @{ Expression = { $rank[$_.Extension] } },
                               @{ Expression = { $_.FullName } })

# `export module a.b.c;` / `module a.b.c;`（GMF 的裸 `module;` 没有名字，匹配不上）
$reMod = [regex]'(?m)^[ \t]*(?<exp>export[ \t]+)?module[ \t]+(?<name>[A-Za-z_]\w*(?:\.\w+)*)[ \t]*;'

$recs = @(foreach ($f in $files) {
  $rel = $f.FullName.Substring($Src.Length + 1)
  $m   = $reMod.Match((Read-Text $f.FullName))
  [pscustomobject]@{
    Full    = $f.FullName
    Rel     = $rel.Replace('\', '/')
    Ext     = $f.Extension
    Bytes   = $f.Length
    HasMod  = $m.Success
    IsIface = ($m.Success -and $m.Groups['exp'].Success)
    ModName = if ($m.Success) { $m.Groups['name'].Value } else { '' }
  }
})

# ---------------------------------------------------------------- 2) 结构检查
$problems = @()
$byName   = @{}

foreach ($r in $recs) {
  if ($r.Bytes -eq 0) {
    $problems += "空文件: $($r.Rel)"
  }
  if ($r.Ext -eq '.cppm') {
    if (-not $r.IsIface) { $problems += "接口单元里没有 `export module X;`: $($r.Rel)" }
  } else {
    if ($r.IsIface) { $problems += "实现单元里出现了 export module（非法）: $($r.Rel)" }
  }
  if ($r.HasMod) {
    if ($byName.ContainsKey($r.ModName)) { $byName[$r.ModName] += $r } else { $byName[$r.ModName] = @($r) }
  }
}

foreach ($name in ($byName.Keys | Sort-Object)) {
  $group = @($byName[$name])
  $iface = @($group | Where-Object { $_.IsIface })
  if ($iface.Count -gt 1) {
    $problems += "模块 $name 有 $($iface.Count) 个接口单元: $(($iface | ForEach-Object { $_.Rel }) -join ', ')"
  }
  if ($iface.Count -eq 0) {
    $impls = ($group | Where-Object { -not $_.IsIface } | ForEach-Object { $_.Rel }) -join ', '
    $problems += "模块 $name 只有实现单元、没有接口单元: $impls"
  }
}

# ---------------------------------------------------------------- 3) 编译选项
$opt  = if ($Release) { @('-O2', '-DNDEBUG') } else { @('-O1', '-g') }
$warn = @('-Wall', '-Wextra', '-Wno-unused-parameter')
$defs = @('-DSDL_MAIN_HANDLED')

# src 本身 + 每个子目录都进 -I：以后 src/render/detail/*.h 也能直接 "x.h" 引到，
# 不用写 ../ 相对路径（模块名不靠 -I 找，-I 只管 header）
$incDirs = @($Src) + @(Get-ChildItem -LiteralPath $Src -Recurse -Directory |
                       ForEach-Object { $_.FullName }) | Select-Object -Unique
$inc = @($incDirs | ForEach-Object { "-I$(To-Slash $_)" }) + @(
  "-I$(To-Slash (Join-Path $Vendor 'sdl3\include'))",
  "-I$(To-Slash (Join-Path $Vendor 'imgui'))",
  "-I$(To-Slash (Join-Path $Vendor 'imgui\backends'))"
)

$base = @('g++', '-std=c++26') + $opt + $warn + $defs + $inc + @('-fmodules')

$entries = @(foreach ($r in $recs) {
  $obj = To-Slash (Join-Path $Out ('obj\' + $r.Rel.Substring(0, $r.Rel.LastIndexOf('.')) + '.o'))
  [pscustomobject]@{
    directory = (To-Slash $Root)
    file      = (To-Slash $r.Full)
    arguments = $base + @('-c', (To-Slash $r.Full), '-o', $obj)
    output    = $obj
  }
})

# ---------------------------------------------------------------- 4) 打印
if (-not $Quiet) {
  Write-Host "src = $(To-Slash $Src)"
  Write-Host ('{0,-6} {1,-10} {2,-28} {3}' -f 'KIND', 'SIZE', 'FILE', 'MODULE')
  foreach ($r in $recs) {
    $kind = if ($r.IsIface) { 'iface' } elseif ($r.HasMod) { 'impl' } else { 'plain' }
    $mod  = if ($r.HasMod) { $r.ModName } else { '(全局模块)' }
    Write-Host ('{0,-6} {1,-10} {2,-28} {3}' -f $kind, $r.Bytes, $r.Rel, $mod)
  }
  Write-Host ''
  Write-Host ("接口单元 {0} 个，实现单元 {1} 个，普通 TU {2} 个，模块 {3} 个" -f
    @($recs | Where-Object { $_.IsIface }).Count,
    @($recs | Where-Object { $_.HasMod -and -not $_.IsIface }).Count,
    @($recs | Where-Object { -not $_.HasMod }).Count,
    $byName.Count)
}

if ($problems.Count -gt 0) {
  Write-Host ''
  foreach ($p in $problems) { Write-Host "  警告: $p" -ForegroundColor Yellow }
}

if ($List -or $Check) {
  Write-Host ''
  Write-Host '（-List/-Check：未写 compile_commands.json）' -ForegroundColor Cyan
  return
}

# ---------------------------------------------------------------- 5) 写 JSON
# 手写序列化：ConvertTo-Json 在 PS 5.1 里会折叠单元素数组、缩进随版本乱变，
# 而 compile_commands.json 的根必须是数组，不能赌。
function Quote-Json([string]$s) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append('"')
  foreach ($ch in $s.ToCharArray()) {
    switch ($ch) {
      '"'      { [void]$sb.Append('\"');  break }
      '\'      { [void]$sb.Append('\\');  break }
      "`n"     { [void]$sb.Append('\n');  break }
      "`r"     { [void]$sb.Append('\r');  break }
      "`t"     { [void]$sb.Append('\t');  break }
      default  {
        if ([int]$ch -lt 0x20) { [void]$sb.Append(('\u{0:x4}' -f [int]$ch)) }
        else                   { [void]$sb.Append($ch) }
      }
    }
  }
  [void]$sb.Append('"')
  return $sb.ToString()
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.Append("[`n")
for ($i = 0; $i -lt $entries.Count; $i++) {
  $e = $entries[$i]
  [void]$sb.Append("  {`n")
  [void]$sb.Append("    `"directory`": $(Quote-Json $e.directory),`n")
  [void]$sb.Append("    `"file`": $(Quote-Json $e.file),`n")
  [void]$sb.Append("    `"arguments`": [`n")
  for ($k = 0; $k -lt $e.arguments.Count; $k++) {
    $sep = if ($k -lt $e.arguments.Count - 1) { ',' } else { '' }
    [void]$sb.Append("      $(Quote-Json $e.arguments[$k])$sep`n")
  }
  [void]$sb.Append("    ],`n")
  [void]$sb.Append("    `"output`": $(Quote-Json $e.output)`n")
  [void]$sb.Append("  }")
  [void]$sb.Append($(if ($i -lt $entries.Count - 1) { ",`n" } else { "`n" }))
}
[void]$sb.Append("]`n")

$text = $sb.ToString()

# 写完立刻反序列化自检：JSON 坏掉的话 clangd 会静默退化到无 flags 状态，很难查
$null = $text | ConvertFrom-Json

# 无 BOM 落盘
[IO.File]::WriteAllText($Json, $text, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host ("wrote $(To-Slash $Json)  ($($entries.Count) entries)") -ForegroundColor Green
