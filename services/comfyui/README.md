# services/comfyui

ComfyUI — node-based image generation. Supports FLUX, ControlNet, GFPGAN, FaceFusion, and custom workflow pipelines.

## Notice: work in progress

This ComfyUI integration is currently **WIP**.

- ✅ Container build paths have been tested (GPU/CPU images build successfully)
- ⚠️ End-to-end workflow validation is still in progress
- ⚠️ Functional guarantees for full production image pipelines are not yet claimed

At this stage, treat ComfyUI support as an evolving foundation while we complete broader runtime and workflow validation.

## Two containers

### comfyui (GPU)
- Base: `nvidia/cuda:12.8.0-devel-ubuntu24.04` + PyTorch nightly cu130
- PyTorch: `torch 2.11.0.dev+cu130`, cuDNN 9.1.5.01
- Host driver: 580.126.09 confirmed working
- Includes ComfyUI-Manager for custom node installation
- Start: `rig comfy start`
- Build time: 15-25 min

### comfyui-cpu
- Base: `python:3.12-slim` + CPU-only PyTorch
- PyTorch: CPU-only
- Start: `rig comfy start --cpu`
- Use case: lighter workflows, debugging, or keeping the GPU free for vLLM / Ollama

**Why two containers?** The GPU build targets sm_120 (RTX 5090) with nightly PyTorch for native Blackwell diffusion kernels. The CPU build lets lighter workflows run when the GPU is reserved for serving or tuning LLM workloads.

## Access

- Via Traefik: `https://localhost/comfy`

## Volumes

| Host path | Container path | Purpose |
|---|---|---|
| `$MODELS_ROOT` | `/models` | All model weights (read-only) |
| `$DATA_ROOT/outputs/comfyui` | `/outputs` | Generated images |
| `$DATA_ROOT/inputs` | `/inputs` | Input images (read-only) |
| `$DATA_ROOT/workflows/comfyui` | `/workflows` | Saved workflow JSONs |

## Workflows

Save exported ComfyUI workflow JSON files to `$DATA_ROOT/workflows/comfyui/`.  
List them: `rig comfy workflows`

For heavier diffusion pipelines, use `rig comfy start` (GPU). Use `rig comfy start --cpu` for lighter workflows, debugging, or when the GPU should stay dedicated to other services.

- [workflows/](workflows/) — example workflows for various tasks, including ComfyUI pipelines

## Updating

**GPU:** `bash scripts/setup/04-build-gpu-images.sh`  
**CPU:** `docker compose build comfyui-cpu`
