#requires -Version 5.1
<#
.SYNOPSIS
    一键获取 WanVideoWrapper 的视频生视频（V2V）ComfyUI 工作流。

.DESCRIPTION
    从 kijai/ComfyUI-WanVideoWrapper 的 example_workflows 目录下载本仓库推荐的工作流 JSON。
    默认只下「8G 显存可跑」的 1.3B 那一组，避免拉一堆 14B 跑不动的工作流。

    下载走 GitHub Contents API（raw.githubusercontent.com 在国内常被墙，这里会自动回退）。

    -Set 8g   只有 1.3B 系列，4060Ti 8G 这一档可跑（默认）
    -Set v2v  1.3B + 14B 里真正做视频编辑/替换/口型的那批
    -Set all  上面全部 + 姿态驱动、视频延长、运镜控制等扩展

.EXAMPLE
    .\fetch-workflows.ps1

.EXAMPLE
    .\fetch-workflows.ps1 -Target "D:\ComfyUI\user\default\workflows"

.EXAMPLE
    .\fetch-workflows.ps1 -Set v2v -Force
#>
[CmdletBinding()]
param(
    [ValidateSet('8g', 'v2v', 'all')]
    [string]$Set = '8g',

    # 下载目录，默认是本仓库的 workflows 目录
    [string]$Target,

    # 已存在时覆盖
    [switch]$Force
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repo = 'kijai/ComfyUI-WanVideoWrapper'
$branch = 'main'
$dir = 'example_workflows'
$api = "https://api.github.com/repos/$repo/contents/$dir"
$raw = "https://raw.githubusercontent.com/$repo/$branch/$dir"
$headers = @{ 'User-Agent' = 'comfyui-video-workflows'; 'Accept' = 'application/vnd.github+json' }

$set8g = @(
    'wanvideo_1_3B_VACE_examples_03.json'            # 通用 V2V 重绘 / 局部编辑 / 参考主体
    'wanvideo_1_3B_ReCamMaster_example_01.json'      # 改机位、换视角补拍
    'wanvideo_1_3B_UniLumos_relight_example_01.json' # 视频重打光
    'wanvideo_1_3B_FlashVSR_upscale_example.json'    # 视频超分修复
    'wanvideo_1_3B_control_lora_example_01.json'     # Control LoRA 条件驱动
    'wanvideo_1_3B_EchoShot_example.json'            # 1.3B 其他玩法（社区示例，需自行验证）
)

$setV2V14B = @(
    'wanvideo_2_1_14B_MoCha_replace_subject_KJ_02.json'               # 人物替换
    'wanvideo_WanAnimate_preprocess_example_02.json'                  # WanAnimate 预处理
    'wanvideo_WanAnimate_example_01.json'                             # 角色替换 / 动作迁移
    'wanvideo_2_1_14B_V2V_InfiniteTalk_example_02.json'               # 口型 / 对白改写
    'wanvideo_2_1_14B_OneToAllAnimation_pose_control_example_01.json' # 姿态驱动
    'wanvideo_2_1_14B_SteadyDancer_pose_control_example_01.json'      # 舞蹈姿态
)

$setExtra = @(
    'wanvideo_2_1_14B_SCAIL_pose_control_example_01.json'                    # 姿态 + 角色保持
    'wanvideo_2_1_14B_skyreels_diffusion_forcing_extension_example_01.json'  # 视频延长
    'wanvideo_2_2_14B_Pusa_extension_example_01.json'                        # 视频延长
    'wanvideo_2_2_Fun_control_camera_example_01.json'                        # 运镜控制
)

$files = switch ($Set) {
    '8g'  { $set8g }
    'v2v' { $set8g + $setV2V14B }
    'all' { $set8g + $setV2V14B + $setExtra }
}

if (-not $Target) {
    $Target = Join-Path (Split-Path $PSScriptRoot -Parent) 'workflows'
}
if (-not (Test-Path $Target)) {
    New-Item -ItemType Directory -Path $Target -Force | Out-Null
}

Write-Host "来源 : $repo / $dir ($branch)" -ForegroundColor DarkGray
Write-Host "集合 : $Set  共 $($files.Count) 个" -ForegroundColor DarkGray
Write-Host "目标 : $Target" -ForegroundColor DarkGray
Write-Host ""

$ok = 0; $skip = 0; $fail = @()

foreach ($f in $files) {
    $dest = Join-Path $Target $f
    if ((Test-Path $dest) -and -not $Force) {
        Write-Host "跳过  $f  (已存在)" -ForegroundColor DarkYellow
        $skip++
        continue
    }

    $done = $false

    # 通道 1：Contents API（base64），国内网络更稳
    try {
        $meta = Invoke-RestMethod "$api/$f`?ref=$branch" -Headers $headers -TimeoutSec 40
        if ($meta.content) {
            $b64 = ($meta.content -replace "\s", "")
            $text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
            [IO.File]::WriteAllText($dest, $text, (New-Object Text.UTF8Encoding($false)))
            $done = $true
        }
    }
    catch {
        $apiErr = $_.Exception.Message
    }

    # 通道 2：raw 回退
    if (-not $done) {
        try {
            Invoke-WebRequest "$raw/$f" -OutFile $dest -UseBasicParsing -TimeoutSec 40
            $done = $true
        }
        catch {
            if (-not $apiErr) { $apiErr = $_.Exception.Message }
        }
    }

    if ($done) {
        $kb = [math]::Round((Get-Item $dest).Length / 1KB, 1)
        Write-Host "OK    $f  ($kb KB)" -ForegroundColor Green
        $ok++
    }
    else {
        Write-Host "失败  $f  -> $apiErr" -ForegroundColor Red
        $fail += $f
    }
}

Write-Host ""
Write-Host "完成：新增 $ok，跳过 $skip，失败 $($fail.Count)" -ForegroundColor Cyan
if ($fail.Count -gt 0) {
    Write-Host "失败清单：" -ForegroundColor Red
    $fail | ForEach-Object { Write-Host "  $_" }
    Write-Host "提示：未登录的 GitHub API 每小时 60 次，超限会 403，等一小时或加 -Target 到别处重试。" -ForegroundColor DarkYellow
    exit 1
}
Write-Host "下一步：把 JSON 拖进 ComfyUI 画布，缺节点用 ComfyUI Manager 的 Install Missing Custom Nodes，缺模型用 Install Missing Models。" -ForegroundColor DarkGray
