# comfyui-video-workflows

视频生视频（V2V）的 ComfyUI 工作流索引，优先适配 **8G 显存单卡**（4060Ti / 3070 这一档）。

工作流本体来自 [kijai/ComfyUI-WanVideoWrapper](https://github.com/kijai/ComfyUI-WanVideoWrapper)（Apache-2.0）的 `example_workflows`，本仓库只做「选型 + 一键拉取」，不搬运权重，也不重复存大文件（单个工作流 20–120KB，且上游仍在更新，脚本拉取能保证始终是当版本）。

## 目录结构

```
.
├─ README.md
├─ scripts/fetch-workflows.ps1   # 一键下载脚本（Windows PowerShell）
└─ workflows/                    # 脚本默认下载到这里
```

## 快速开始

```powershell
# 1. 下载脚本（下载到仓库自带 workflows/ 目录）
.\scripts\fetch-workflows.ps1

# 2. 或者直接落到 ComfyUI 的工作流目录
.\scripts\fetch-workflows.ps1 -Target "D:\ComfyUI\user\default\workflows"

# 3. 想要 14B 那批一起下
.\scripts\fetch-workflows.ps1 -Set v2v -Target "D:\ComfyUI\user\default\workflows"
```

下完把 JSON 拖进 ComfyUI 画布，缺什么补什么：

- 缺节点 → ComfyUI Manager → **Install Missing Custom Nodes**
- 缺模型 → ComfyUI Manager → **Install Missing Models**

## 工作流清单

### 8G 档（默认下载，`-Set 8g`）

| 场景 | 文件 | 关键模型（看工作流里的 Loader 节点） |
|---|---|---|
| 通用 V2V 重绘 / 局部编辑 / 参考主体 / 遮罩编辑 | `wanvideo_1_3B_VACE_examples_03.json` | `wan2.1_t2v_1.3B_fp16` + `Wan2_1-VACE_module_1_3B_bf16` + `Wan2_1_VAE_bf16` + `depth_anything_v2_vitl_fp16` |
| 改机位、换视角补拍 | `wanvideo_1_3B_ReCamMaster_example_01.json` | `Wan2_1_kwai_recammaster_1_3B_step20000_bf16` + `Wan2_1_VAE_bf16` |
| 视频重打光 | `wanvideo_1_3B_UniLumos_relight_example_01.json` | `Wan2_1_UniLumos_1_3B_bf16` + `Wan21_CausVid_bidirect2_T2V_1_3B_lora_rank32` + `Wan2_1_VAE_bf16` |
| 视频超分修复 | `wanvideo_1_3B_FlashVSR_upscale_example.json` | `Wan2_1-T2V-1_3B_FlashVSR_fp32` + `Wan2_1_FlashVSR_LQ_proj_model_bf16` + `Wan2_1_FlashVSR_TCDecoder_fp32` |
| Control LoRA 条件驱动 | `wanvideo_1_3B_control_lora_example_01.json` | `wan2.1_t2v_1.3B_fp16` + `wan2.1-1.3b-control-lora-tile-v0.1_comfy` + `Wan2_1_VAE_bf16` |
| EchoShot（社区示例，未实测） | `wanvideo_1_3B_EchoShot_example.json` | `Wan2_1-T2V-1-3B-EchoShot_fp16` + `Wan2_1_self_forcing_dmd_1_3B_lora` + `Wan21_CausVid_bidirect2_T2V_1_3B_lora_rank32` |

所有 8G 档工作流共用文本编码器 `umt5-xxl-enc-bf16.safetensors`。

### 14B 档（`-Set v2v` / `-Set all`，需要量化或卸载）

| 场景 | 文件 |
|---|---|
| 人物替换（保动作换人） | `wanvideo_2_1_14B_MoCha_replace_subject_KJ_02.json` |
| 角色替换 / 动作迁移 | `wanvideo_WanAnimate_example_01.json` + `wanvideo_WanAnimate_preprocess_example_02.json` |
| 口型 / 对白改写（V2V） | `wanvideo_2_1_14B_V2V_InfiniteTalk_example_02.json` |
| 姿态驱动动画 | `wanvideo_2_1_14B_OneToAllAnimation_pose_control_example_01.json` |
| 舞蹈姿态驱动 | `wanvideo_2_1_14B_SteadyDancer_pose_control_example_01.json` |
| 姿态 + 角色保持 | `wanvideo_2_1_14B_SCAIL_pose_control_example_01.json` |
| 视频延长 | `wanvideo_2_1_14B_skyreels_diffusion_forcing_extension_example_01.json`、`wanvideo_2_2_14B_Pusa_extension_example_01.json` |
| 运镜控制 | `wanvideo_2_2_Fun_control_camera_example_01.json` |

## 8G 上能跑起来的参数基线

- 分辨率：832×480 或 480×832（边长必须是 16 的倍数），别一上来就 720P
- 帧数：33–49 帧（约 2–3 秒 16fps），先确认能出片再往上加
- 文本编码器：换成 fp8 版本（`umt5-xxl-enc-fp8_e4m3fn` 一类），bf16 的 umt5 单它就接近 11GB，8G 卡装不下
- 显存吃紧时：打开 block swap / 逐层卸载，VAE 解码分段做
- 14B 工作流在 8G 上不要硬试，直接换 1.3B 对应场景，或用 GGUF 量化 + ComfyUI-GGUF

## 依赖节点

| 依赖 | 说明 |
|---|---|
| ComfyUI | 更新到最新版 |
| ComfyUI-WanVideoWrapper | 所有 Wan 视频节点的本体 |
| ComfyUI-VideoHelperSuite | 提供 `VHS_LoadVideo` 等视频读写节点 |
| ComfyUI-GGUF | 只在跑 14B 量化时用 |
| ComfyUI-Manager | 装缺失节点 / 模型 |

## 验证记录

- 2026-12-15，Windows + PowerShell 7.6，`-Set 8g` 实测：6 个文件全部下载成功，下载后 JSON 均可正常解析，文件大小与上游一致（21.3 / 24.0 / 33.7 / 38.2 / 47.0 / 117.5 KB）。
- `raw.githubusercontent.com` 在部分网络下会超时，脚本已自动回退到 GitHub Contents API；未登录的 API 每小时 60 次额度，超限会 403。

## 来源与许可

- 工作流：`kijai/ComfyUI-WanVideoWrapper`，Apache-2.0，版权归原作者
- 模型权重：Wan2.1 系列为 Apache-2.0；MoCha、WanAnimate、UniLumos、FlashVSR、ReCamMaster、EchoShot、InfiniteTalk 等按各自模型卡，商用前请逐个核对
- 本仓库不含任何权重文件
