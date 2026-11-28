# services/vllm

vLLM inference server — OpenAI-compatible API for LLM serving.

## Container

### vllm (GPU)
- Base: `nvidia/cuda:13.0.0-devel-ubuntu24.04` + PyTorch cu130
- PyTorch: `torch 2.10.0+cu130` (confirmed working on Blackwell), cuDNN 9.1.5.01
- vLLM: built from latest main branch
- Transformers: pinned to `5.5.0` for compatibility with Qwen 3.5 27B
- CUDA arch list: `8.0 8.6 8.9 9.0 12.0` — sm_120 (Blackwell) included
- Suitable for: **RTX 5090 (Blackwell/sm_120)** — native kernel support
- Host driver: 580.126.09 confirmed working
- Start: `rig serve <preset>`
- Build time: 20-40 min (CUDA extensions compiled from source)

**Why this stack?** The RTX 5090 uses Blackwell architecture (sm_120). Standard CUDA 12.x + PyTorch stable doesn't compile sm_120 kernels and silently falls back to slower compute paths — ~40-60% throughput loss. This container pins the exact stack confirmed working on RTX 5090 with driver 580.

## Endpoints

| Endpoint | Description |
|---|---|
| `GET /health` | Health check |
| `GET /v1/models` | List loaded models |
| `POST /v1/chat/completions` | OpenAI-compatible chat |
| `POST /v1/completions` | OpenAI-compatible completions |
| `GET /metrics` | Prometheus metrics (tokens/sec, VRAM cache usage) |

Via Traefik: `https://localhost/vllm/v1/...`

## Presets

Presets are pre-configured sets of environment variables that define how vLLM should load and serve a model. They specify the model path, tokenizer, context length, KV cache type, GPU memory fraction, and other parameters.

See `presets/README.md` for preset reference and how to create your own.

## Updating

Run `bash scripts/setup/04-build-gpu-images.sh` to pull the latest nightly and rebuild.

## Known issues

- Build requires internet access for PyTorch nightly wheel download.
- If `sm_120` assertion fails during build, the nightly index URL may have changed — check `https://download.pytorch.org/whl/nightly/cu130`.
