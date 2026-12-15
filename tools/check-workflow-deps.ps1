#requires -Version 5.1
<#
.SYNOPSIS
    校验 ComfyUI 工作流的依赖：缺哪些节点、缺哪些模型。

.DESCRIPTION
    直接问运行中的 ComfyUI 要 /object_info（已加载节点清单），再拿工作流 JSON 里的
    node.type 去比；模型则是把各节点 widgets_values（或 API 格式的 inputs）里
    出现的 *.safetensors / *.gguf 文件名，与 models 目录下的实际文件做比对。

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

# 前端虚拟节点（由扩展 JS 或新版前端直接注册），不会出现在 /object_info 里，报出来就是误报：
#   Reroute / PrimitiveNode / Note / MarkdownNote  -- ComfyUI 前端内置
#   GetNode / SetNode                              -- ComfyUI-KJNodes 的 web/js/setgetnodes.js
$virtual = @('Reroute', 'PrimitiveNode', 'Note', 'MarkdownNote', 'GetNode', 'SetNode')
# 注释类节点里写的是说明文字（比如“想上 14B 请把这块换成 xxx.safetensors”），不当模型引用
$noteTypes = @('Note', 'MarkdownNote')

function Get-FlatStrings($v) {
    if ($null -eq $v) { return }
    if ($v -is [string]) { return $v }
    if ($v -is [System.Collections.IDictionary]) { foreach ($k in $v.Keys) { Get-FlatStrings $v[$k] }; return }
    if ($v -is [System.Collections.IEnumerable]) { foreach ($x in $v) { Get-FlatStrings $x }; return }
    return
}

if (-not $Files) {
    $Files = Get-ChildItem $wfDir -Filter *.json -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
}
if (-not $Files) { throw "$wfDir 里没有 json 工作流" }

$bad = 0
foreach ($n in $Files) {
    $p = Join-Path $wfDir $n
    Write-Host "=== $n" -ForegroundColor Cyan
    if (-not (Test-Path $p)) { Write-Host "   文件不存在`n" -ForegroundColor Red; $bad++; continue }

    $json = Get-Content $p -Raw | ConvertFrom-Json
    $cls = @()
    $vals = @()

    if ($json.PSObject.Properties.Name -contains 'nodes') {
        # UI 格式（画布保存的那种）
        $cls = $json.nodes | ForEach-Object { $_.type }
        foreach ($nd in $json.nodes) {
            if ($nd.type -in $noteTypes) { continue }
            $vals += Get-FlatStrings $nd.widgets_values
        }
    }
    else {
        # API 格式（{id: {class_type, inputs}}）
        foreach ($prop in $json.PSObject.Properties) {
            $cls += $prop.Value.class_type
            $vals += Get-FlatStrings $prop.Value.inputs
        }
    }

    $missingNodes = $cls | Where-Object { $_ -and -not $oi.ContainsKey($_) -and $_ -notin $virtual } | Sort-Object -Unique

    $refs = $vals |
        Where-Object { $_ -match '\.(safetensors|gguf|pt|pth|bin)$' } |
        ForEach-Object { ($_ -split '[\\/]')[-1] } |
        Sort-Object -Unique
    $missingModels = $refs | Where-Object { $modelIdx.Count -eq 0 -or -not $modelIdx.ContainsKey($_) }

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
