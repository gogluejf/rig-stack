# services/vllm

vLLM inference server — OpenAI-compatible API for LLM serving.

## Container

### vllm (GPU)
- Base: `nvidia/cuda:13.0.0-devel-ubuntu24.04` + PyTorch cu130
- PyTorch: `torch 2.10.0+cu130` (confirmed working on Blackwell), cuDNN 9.1.5.01
- vLLM: built from latest main branch
- Transformers: resolved with vLLM nightly for dependency compatibility; build verifies Muse configuration registration and dependency consistency.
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

- Muse testing: 85% GPU budget, 512K requested context, NVFP4 global KV with BF16 sliding-window KV. Images enabled; video disabled (zero limit avoids profiling video). GPU startup remains unverified.
- vLLM has a 48 GiB host-RAM cap by default (`VLLM_MEM_LIMIT`, on a 60 GiB host) and no automatic restart. The previous 32 GiB default caused a cgroup OOM during kernel compilation. These limits apply when recreating the container.
- The image pins vLLM `0.36.0rc1.dev463+gdb427dc2d`, containing the merged Muse NVFP4 embedding fix. The CUDA nightly index currently points to an older build.

## Updating

The shared `rig-vllm` image now uses the pinned official RTX 5090 recipe image and applies its Python parser patch. Rebuild and verify with:

```bash
bash scripts/models/install-muse-glimmer.sh --skip-download
rig serve muse-glimmer-1.5-30b-nvfp4
```

The installer skips completed downloads and rebuilds when image checks pass; `--force` explicitly rebuilds. It does not start or restart containers. The upstream image has reported pip dependency conflicts; these are recorded during verification rather than resolved by silently upgrading its CUDA/NCCL stack. Muse GPU startup and compatibility of other model presets still require validation.

## Known issues

- The pinned official image reports dependency warnings for NIXL, LMCache, and NCCL.
- Muse's 512K preset is not the recipe's tested 262K configuration.
- Qwen and other presets sharing `rig-vllm:latest` need compatibility checks after this base-image switch.
