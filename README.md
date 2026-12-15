# comfyui-video-workflows

视频生视频（V2V）的 ComfyUI 工作流索引，优先适配 **8G 显存单卡**（4060Ti / 3070 这一档）。

工作流本体来自 [kijai/ComfyUI-WanVideoWrapper](https://github.com/kijai/ComfyUI-WanVideoWrapper)（Apache-2.0）的 `example_workflows`，本仓库只做「选型 + 一键拉取 + 依赖校验」，不搬运权重。

## 目录结构

```
.
├─ README.md
├─ scripts/fetch-workflows.ps1      # 一键下载工作流
├─ tools/check-workflow-deps.ps1    # 校验：缺哪些节点、缺哪些模型
└─ workflows/                       # 脚本默认下载到这里
```

## 第一步：拿工作流

```powershell
# 只拿 8G 可跑的 1.3B 那组（默认）
.\scripts\fetch-workflows.ps1

# 直接落到 ComfyUI 工作流目录
.\scripts\fetch-workflows.ps1 -Target "G:\ComfyUI_Mie_2026_V8.0\ComfyUI\user\default\workflows"

# 连 14B 的 V2V 一起拿
.\scripts\fetch-workflows.ps1 -Set v2v -Target "<你的 ComfyUI>\user\default\workflows"
```

## 第二步：先校验，再开画布

不要等拖进画布才报红。直接问运行中的 ComfyUI 要已加载节点清单，提前把缺口列出来：

```powershell
.\tools\check-workflow-deps.ps1 -ComfyUI "G:\ComfyUI_Mie_2026_V8.0\ComfyUI"
.\tools\check-workflow-deps.ps1 -ComfyUI "D:\ComfyUI" -Server http://127.0.0.1:8189 -Files wanvideo_1_3B_VACE_examples_03.json
```

输出会分行列出「缺节点」和「缺模型」。脚本用 `-AsHashtable` 解析 `/object_info`，因为节点里有只差大小写的重名 key（如 `ClownOptions_Frameweights` / `ClownOptions_FrameWeights`），普通 JSON 解析会直接报错。

## 工作流清单

### 8G 档（默认下载，`-Set 8g`）

| 场景 | 文件 | 关键模型 |
|---|---|---|
| 通用 V2V 重绘 / 局部编辑 / 参考主体 / 遮罩编辑 | `wanvideo_1_3B_VACE_examples_03.json` | `wan2.1_t2v_1.3B_fp16` + `Wan2_1-VACE_module_1_3B_bf16` + `Wan2_1_VAE_bf16` + `depth_anything_v2_vitl_fp16` |
| 改机位、换视角补拍 | `wanvideo_1_3B_ReCamMaster_example_01.json` | `Wan2_1_kwai_recammaster_1_3B_step20000_bf16` + `Wan2_1_VAE_bf16` |
| 视频重打光 | `wanvideo_1_3B_UniLumos_relight_example_01.json` | `Wan2_1_UniLumos_1_3B_bf16` + `Wan21_CausVid_bidirect2_T2V_1_3B_lora_rank32` + `Wan2_1_VAE_bf16` |
| 视频超分修复 | `wanvideo_1_3B_FlashVSR_upscale_example.json` | `Wan2_1-T2V-1_3B_FlashVSR_fp32` + `Wan2_1_FlashVSR_LQ_proj_model_bf16` + `Wan2_1_FlashVSR_TCDecoder_fp32` |
| Control LoRA 条件驱动 | `wanvideo_1_3B_control_lora_example_01.json` | `wan2.1_t2v_1.3B_fp16` + `wan2.1-1.3b-control-lora-tile-v0.1_comfy` + `Wan2_1_VAE_bf16` |
| EchoShot（社区示例，未实测） | `wanvideo_1_3B_EchoShot_example.json` | `Wan2_1-T2V-1-3B-EchoShot_fp16` + `Wan2_1_self_forcing_dmd_1_3B_lora` + `Wan21_CausVid_bidirect2_T2V_1_3B_lora_rank32` |

所有 8G 档共用文本编码器 `umt5-xxl-enc-bf16.safetensors`（8G 建议换 fp8 版）。

### 14B 档（`-Set v2v` / `-Set all`，需要量化或卸载）

| 场景 | 文件 | 额外依赖 |
|---|---|---|
| 人物替换（保动作换人） | `wanvideo_2_1_14B_MoCha_replace_subject_KJ_02.json` | MoCha-14B fp8 + lightx2v distill lora + `sam2.1_hiera_base_plus` |
| 角色替换 / 动作迁移 | `wanvideo_WanAnimate_example_01.json` + `..._preprocess_example_02.json` | Wan2.2-Animate-14B + `yolox_l.torchscript.pt` + `dw-ll_wucoco_384_bs5.torchscript.pt` + `sam2.1_hiera_base_plus` |
| 口型 / 对白改写（V2V） | `wanvideo_2_1_14B_V2V_InfiniteTalk_example_02.json` | InfiniteTalk Q8.gguf + i2v-14b Q8.gguf + `wav2vec2-chinese-base_fp16` |
| 姿态驱动 | `wanvideo_2_1_14B_OneToAllAnimation_pose_control_example_01.json` | 14B 底模 + 姿态预处理器 |
| 舞蹈姿态 | `wanvideo_2_1_14B_SteadyDancer_pose_control_example_01.json` | 14B 底模 + 姿态预处理器 |
| 姿态 + 角色保持 | `wanvideo_2_1_14B_SCAIL_pose_control_example_01.json` | 14B 底模 + SCAIL |
| 视频延长 | `wanvideo_2_1_14B_skyreels_diffusion_forcing_extension_example_01.json`、`wanvideo_2_2_14B_Pusa_extension_example_01.json` | 14B 底模 |
| 运镜控制 | `wanvideo_2_2_Fun_control_camera_example_01.json` | 14B 底模 |

## 8G 上能跑起来的参数基线

- 分辨率：832×480 或 480×832（边长必须是 16 的倍数），别一上来就 720P
- 帧数：33–49 帧（约 2–3 秒 16fps），先确认能出片再往上加
- 文本编码器：换 fp8 版本，bf16 的 umt5 单它就接近 11GB，8G 卡装不下
- 显存/内存紧张时：开 block swap、VAE 解码分段；物理内存不足 8GB 空闲时 14B 基本会 OOM
- 14B 在 8G 上不要硬试，先换 1.3B 对应场景，或用 GGUF 量化 + ComfyUI-GGUF

## 依赖节点

| 依赖 | 说明 |
|---|---|
| ComfyUI | 更新到最新版 |
| ComfyUI-WanVideoWrapper | 所有 Wan 视频节点的本体 |
| ComfyUI-VideoHelperSuite | 提供 `VHS_LoadVideo` 等视频读写节点 |
| ComfyUI-KJNodes | `ImageResizeKJ`、`ImageConcatMulti` 等 |
| ComfyUI-DepthAnythingV2 | 只在 VACE 的深度控制分支用 |
| ComfyUI-Florence2 | 只在 ReCamMaster 的自动打词分支用 |
| ComfyUI-GGUF | 只在跑 14B 量化时用 |
| ComfyUI-Manager | 装缺失节点 / 模型 |

另外 Note / MarkdownNote / GetNode / SetNode / Reroute 属于**注释与连线整理类**节点，缺失会让 ComfyUI 报红但扔不影响画面内容，直接删掉或装 `ComfyUI-Custom-Scripts` 即可。

## 实测记录（2026-12-15，RTX 4060 Ti 8G / 32G RAM）

- `-Set 8g` 6 个文件、`-Set v2v` 额外 6 个，全部下载成功，JSON 均可解析（21.3 / 24.0 / 33.7 / 38.2 / 47.0 / 55.7 / 71.9 / 72.6 / 96.6 / 117.5 / 133.1 / 193.5 KB）。
- `raw.githubusercontent.com` 在部分网络下会超时，脚本已自动回退到 GitHub Contents API；未登录 API 每小时 60 次额度，超限会 403。
- **端口被占不等于节点缺失**：一个带 `--disable-all-custom-nodes --whitelist-custom-nodes <某个包>` 参数的实例，会把其他节点包全部屏蔽，看起来像“Wan 节点全没装”。先查 `system_stats` 里的 `argv` 再下结论。
- 实测缺节点（未装包）：`DepthAnything_V2`、`DownloadAndLoadDepthAnythingV2Model`（VACE 深度分支）、`Florence2Run`（ReCamMaster 打词分支）、以及注释类 `Note` / `MarkdownNote` / `GetNode` / `SetNode`。
- 实测缺模型：1.3B 全家（`wan2.1_t2v_1.3B_fp16`、`Wan2_1-VACE_module_1_3B_bf16`、`Wan2_1_UniLumos_1_3B_bf16`、FlashVSR 三件、recammaster 1.3B 等）；14B 工作流要的 fp8_scaled / Q8 版本与常见的 Q6 GGUF 不通用，需要在 Loader 里手动改选。
- 两个可直接改选的“假缺失”：`umt5-xxl-enc-bf16` → 已有的 `umt5-xxl-enc-fp8_e4m3fn`；`Wan2_1_VAE_bf16` → 已有的 `wan_2.1_vae.safetensors`。

## 来源与许可

- 工作流：`kijai/ComfyUI-WanVideoWrapper`，Apache-2.0，版权归原作者
- 模型权重：Wan2.1 系列为 Apache-2.0；MoCha、WanAnimate、UniLumos、FlashVSR、ReCamMaster、EchoShot、InfiniteTalk 等按各自模型卡，商用前请逐个核对
- 本仓库不含任何权重文件
