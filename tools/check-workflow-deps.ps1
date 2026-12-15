#requires -Version 5.1
<#
.SYNOPSIS
    校验 ComfyUI 工作流的依赖：缺哪些节点、缺哪些模型。

.DESCRIPTION
    直接问运行中的 ComfyUI 要 /object_info（已加载节点清单），再拿工作流 JSON 里的
    node.type 去比；模型则是把工作流里提到的 *.safetensors / *.gguf 文件名，
    与 models 目录下的实际文件做比对。

    比起“打开画布才报错”，这个能提前把缺什么列清楚。

.PARAMETER Server
    ComfyUI 地址，默认 http://127.0.0.1:8188

.PARAMETER ComfyUI
    ComfyUI 根目录（里面要有 main.py、models、user）。不传则默认当前目录。

.PARAMETER Files
    要校验的工作流文件名，可传多个。不传则扫 user\default\workflows 下全部。

.EXAMPLE
    .\check-workflow-deps.ps1 -ComfyUI "G:\ComfyUI_Mie_2026_V8.0\ComfyUI"

.EXAMPLE
    .\check-workflow-deps.ps1 -ComfyUI "D:\ComfyUI" -Server http://127.0.0.1:8189 -Files wanvideo_1_3B_VACE_examples_03.json
#>
[CmdletBinding()]
param(
    [string]$Server = 'http://127.0.0.1:8188',
    [string]$ComfyUI,
    [string[]]$Files
)

$ErrorActionPreference = 'Stop'
if (-not $ComfyUI) { $ComfyUI = (Get-Location).Path }
if (-not (Test-Path (Join-Path $ComfyUI 'main.py'))) {
    throw "$ComfyUI 不像 ComfyUI 目录（没找到 main.py），请用 -ComfyUI 指定"
}

$wfDir = Join-Path $ComfyUI 'user\default\workflows'
$modelsDir = Join-Path $ComfyUI 'models'

Write-Host "节点源: $Server" -ForegroundColor DarkGray
Write-Host "工作流: $wfDir" -ForegroundColor DarkGray
Write-Host "模型池: $modelsDir`n" -ForegroundColor DarkGray

try {
    $raw = (Invoke-WebRequest "$Server/object_info" -UseBasicParsing -TimeoutSec 180).Content
}
catch {
    throw "拿不到 $Server/object_info，ComfyUI 没启动或端口不对：$($_.Exception.Message)"
}
# 必须用 -AsHashtable：节点里有只差大小写的重名 key
$oi = $raw | ConvertFrom-Json -AsHashtable
Write-Host "已加载节点: $($oi.Keys.Count)" -ForegroundColor DarkGray

$modelIdx = @{}
Get-ChildItem $modelsDir -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -in '.safetensors', '.gguf', '.pt', '.pth', '.bin', '.ckpt' } |
    ForEach-Object { $modelIdx[$_.Name] = $true }
Write-Host "模型文件: $($modelIdx.Count)`n" -ForegroundColor DarkGray

# 这些是前端虚拟节点（由扩展的 JS 或新版前端直接注册），不会出现在 /object_info 里，
# 报出来就是误报，提前排掉：
#   Reroute / PrimitiveNode           -- ComfyUI 前端内置
#   Note / MarkdownNote               -- 新版前端内置的注释类节点
#   GetNode / SetNode                 -- ComfyUI-KJNodes 的 web/js/setgetnodes.js
$virtual = @('Reroute', 'PrimitiveNode', 'Note', 'MarkdownNote', 'GetNode', 'SetNode')

if (-not $Files) {
    $Files = Get-ChildItem $wfDir -Filter *.json -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
}
if (-not $Files) { throw "$wfDir 里没有 json 工作流" }

$bad = 0
foreach ($n in $Files) {
    $p = Join-Path $wfDir $n
    Write-Host "=== $n" -ForegroundColor Cyan
    if (-not (Test-Path $p)) { Write-Host "   文件不存在`n" -ForegroundColor Red; $bad++; continue }

    $text = Get-Content $p -Raw
    $json = $text | ConvertFrom-Json

    $cls = @()
    if ($json.nodes) { $cls = $json.nodes | ForEach-Object { $_.type } }
    $missingNodes = $cls | Where-Object { $_ -and -not $oi.ContainsKey($_) -and $_ -notin $virtual } | Sort-Object -Unique

    # 只认 “文件名.safetensors/gguf” 这种，避开工作流里写入的 URL
    $refs = [regex]::Matches($text, '(?<![/\w])([A-Za-z0-9_\-\.]+\.(?:safetensors|gguf|pt|pth|bin))') |
            ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
    $missingModels = $refs | Where-Object { -not $modelIdx.ContainsKey($_) }

    if ($missingNodes) { Write-Host "   缺节点 ($($missingNodes.Count)): $($missingNodes -join ', ')" -ForegroundColor Yellow }
    else { Write-Host "   节点: 齐全" -ForegroundColor Green }

    if ($missingModels) {
        Write-Host "   缺模型 ($($missingModels.Count)):" -ForegroundColor Yellow
        $missingModels | ForEach-Object { Write-Host "      - $_" }
    }
    else { Write-Host "   模型: 齐全" -ForegroundColor Green }

    if ($missingNodes -or $missingModels) { $bad++ }
    Write-Host ""
}

Write-Host "共校验 $($Files.Count) 个，有问题 $bad 个" -ForegroundColor Cyan
if ($bad -gt 0) { exit 1 }
