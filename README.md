<p align="center">
  <img src="docs/assets/rig-stack-logo-header.png" alt="rig-stack" width="400">
</p>

# Turn your GPU into a managed private AI cloud.

Built for developers and researchers who want production-grade local inference on NVIDIA hardware — without cloud overhead, per-token costs, or vendor lock-in.

RigStack is an open-source CLI that unifies NInfer, Ollama, vLLM, and ComfyUI behind a single interface and routes everything through one endpoint using Traefik.

It is designed to have your private AI stack running in minutes — secure by default, fully observable, so you can focus on building rather than configuring.

Run models on CPU or GPU, manage presets, install models easily, benchmark and monitor your entire setup with a simple, idempotent, Unix-friendly CLI.

No cloud. No per-token costs. Just fast, secure local inference that unleashes your creative work.

![rig CLI](docs/assets/cli.png)

*Powerful, friendly CLI with bash and zsh completion — manage your entire private AI server in one command.*

## Features

- **Native CLI**
  Manage your entire AI stack with a single command. Switch presets, move models between CPU/GPU, and control all services with a fast, composable CLI.

- **Single endpoint**
  Multiple inference services routed through Traefik on port 80 and 443. One host, one entry point.

- **Observability**
  One command to see endpoint availability, current system configuration, and memory distribution: `rig status`.

- **Unified model registry**
  Manage models across vLLM, Ollama, and ComfyUI from one interface — no more model sprawl.

- **Inference presets**
  Define multiple configs for the same model (quantization, context length, throughput) and switch instantly with `rig serve <preset>`.

- **Smart GPU/CPU split**
  Place each model on GPU or CPU based on your needs. Optimize your rig for the current workload and switch configurations in one command.

- **Native Blackwell builds**
  Unlock 40–60% more performance on modern GPUs (e.g. RTX 5090) with containerized nightly PyTorch builds targeting sm_120.

- **Trusted-network design**
  No auth overhead, no cloud dependency.

- **Containerized stack**
  Docker-based, reproducible, easy to start, easy to evolve.

---

## Architecture

A single endpoint, multiple services. Traefik routes incoming requests to the right backend — vLLM for LLM inference, ComfyUI for image generation, Ollama for utility models, and Basalt for long-context inference. All traffic flows through port 80 (or 443 with TLS).

![architecture](docs/assets/architecture-diagram.png)

---

## Field-tested configurations

> Results on RTX 5090 (32 GB VRAM), single-stream throughput with greedy decoding. This project is actively evolving — configurations are validated as new models and builds are tested.

| Service | Model | Container | Throughput | KV Cached |
|---|---|---|---|---|
| Basalt | kaushikvira/Qwen4-35B-A3B-nvfp4-basalt | gpu | ~302 tok/s | 832K (configured) |
| llama.cpp | prism-ml/Ternary-Bonsai-2.5-27B-GGUF | llama | ~270 tok/s | ~240k |
| NInfer | neroued/Qwen3.8-27B-nvfp4-NInfer | gpu | ~220 tok/s | ~240k |
| vLLM | unsloth/Qwen3.8-27B-NVFP4 | gpu | ~130 tok/s | ~170k |
| vLLM | meta-models/Muse-Glimmer-1.5-30B-NVFP4 | gpu | ~160 tok/s | 1M |

Basalt: user-reported throughput with speculative decoding; 832K = 851,968 tokens of configured context, not a verified full-cache benchmark.

**Ollama** — Gemma, Llama (CPU and GPU offload)

**Coming soon**

| Component | Status |
|---|---|
| ComfyUI | Benchmarks pending |

**Test your inference**

![rig test](docs/assets/rig-test.gif)

*Run `rig test` for quick checks and `rig benchmark` to measure completion speed across text and vision tasks. Both validate your inference stack; benchmark logs compile the results.*

---

## Benchmark

![cli benchmark](docs/assets/cli-benchmark.png)

*Use `rig benchmark logs` to compare recent runs, view performance summaries, and track improvements across benchmark runs.*

---

## What's included

All services are exposed under a single Traefik gateway on port 80, or with TLS termination on port 443:

| Component | Stack | Route |
|---|---|---|
| GGUF inference | llama.cpp (PrismML Bonsai) | `/llama/v1` |
| LLM inference | vLLM (Blackwell/sm_120 build) | `/vllm/v1` |
| Specialized RTX 5090 inference | NInfer (pinned CUDA 13.1 build) | `/ninfer/v1` |
| Long-context Qwen4 inference | Basalt (Qwen4-35B-A3B NVFP4, text + image input) | `/basalt/v1` |
| Active primary inference | vLLM, NInfer, llama.cpp or Basalt | `/inference/v1` |
| Image/Video generation | ComfyUI (GPU + CPU) | `/comfy` |
| Utility models | Ollama (CPU/GPU) | `/ollama/v1/` |
| Gateway | Traefik | `http://localhost:80`, `https://localhost:443` |

---

## Prerequisites

### System requirements
- Ubuntu or Debian-family with `OS_FAMILY=debian` in `.env` (Tested on Ubuntu 24.04)
- 16GB+ RAM (32GB+ recommended for larger models)
- 2tb+ disk (for models, data, and Docker storage)
- NVIDIA RTX 5090 (or any NVIDIA GPU ≥ RTX 30xx; the GPU builds target Blackwell/sm_120 and require RTX 50xx)

### Package requirements
- NVIDIA driver ≥ 580
- Docker CE (not snap)
- NVIDIA Container Toolkit

Or just run `./install.sh` — it handles all of the above.

---

## Quick start

```bash
# 1. Clone and configure
git clone https://github.com/gogluejf/rig-stack.git && cd rig-stack
cp .env.example .env
# Edit .env — set MODELS_ROOT, DATA_ROOT, DOCKER_ROOT to match your server

# 2. Install everything (driver, Docker, toolkit, CLI)
./install.sh

# 3. Download models
rig models init --minimal

# 4. Start serving
rig serve qwen3-8-27b-nvfp4-unsloth
```

The vLLM endpoint is live at `https://localhost/vllm/v1`.

### Bonsai 2.5 / llama.cpp

Bonsai's GGUF and vision projector are included in `rig models init --minimal`.

```bash
rig llama bonsai-2.5-27b
rig status --llama
rig test prompt --llama
rig benchmark llama --type completion
```

The preset uses a 64K context and one request slot. Stop vLLM/NInfer before
starting llama; ComfyUI can stay running if the workloads fit in VRAM.
See [llama.cpp setup and memory notes](services/llama/README.md).

### Basalt — long-context Qwen4 on RTX 5090

Basalt serves Qwen4-35B-A3B NVFP4 with text and image input. The preset is configured for **851,968 tokens** of context with one active request. This is a capacity limit, not a guarantee that a full-length conversation will fit in available memory.

Download the model and expert profile, then start serving. The pinned Basalt image builds automatically on first use:

```bash
rig models install kaushikvira/Qwen4-35B-A3B-nvfp4-basalt \
  --file Qwen4-35B-A3B-NVFP4.basalt

rig models install kaushikvira/Qwen4-35B-A3B-nvfp4-basalt \
  --file qwen4exp-40x256.prof

# Stop the other primary backends before starting Basalt.
rig basalt qwen4-35b-a3b
rig status --basalt
rig test prompt --basalt
rig benchmark basalt --type completion
```

The context limit is experimental on a 32 GB GPU: monitor memory while filling the context, and reduce `BASALT_MAX_CONTEXT` in the preset if needed. The current Dockerfile builds all Basalt model targets with `BASALT_MODELS=all`.

Endpoints:

- Explicit proxy: `https://localhost/basalt/v1`
- Active primary proxy: `https://localhost/inference/v1`
- Direct host endpoint: `http://localhost:8084/v1`
- Models and configured context: `http://localhost:8084/v1/models`

Model loading can take time; follow it with `rig basalt logs`.

### NInfer on RTX 5090

NInfer requires 64-bit Linux, an NVIDIA GeForce RTX 5090 (`sm_120a`), and CUDA 13.1+. The initial Qwen3.8-27B NVFP4 artifact is 20.02 GiB.

```bash
# Download the exact self-contained version-2 artifact
rig models install neroued/Qwen3.8-27B-nvfp4-NInfer \
  --file qwen3_8_27b_nvfp4.ninfer

# Start the resident model; the pinned image builds automatically on first use
rig ninfer qwen3-8-27b-nvfp4
```

Endpoints:

- Explicit proxy: `https://localhost/ninfer/v1`
- Active primary proxy: `https://localhost/inference/v1`
- Direct host endpoint: `http://localhost:8081/v1`

`rig ninfer` stops vLLM after NInfer preflight succeeds. `rig serve` similarly stops NInfer after vLLM preflight succeeds. Direct Compose usage bypasses this mutual-exclusion policy. ComfyUI and GPU Ollama capacity remain the operator's responsibility.

The initial NInfer preset enables Vision, MTP3, two active request lanes, FP8 KV, and a 240,000-token logical context/shared KV pool. These allocations are startup-fixed. If local runtime validation shows memory pressure, reduce context and KV capacity together.

Try `curl https://localhost/vllm/v1/models | jq` to see your available vLLM models

You can test completions with `rig test chat`:


![rig presets](docs/assets/rig-presets.png)

*Switch models and presets in one command — tune quantization, context length, and throughput on the fly.*

---

## CLI reference

`rig` is your command center for managing the whole stack — services, models, presets, and more.

```
rig <command> [subcommand] [flags]
```

**Services availability**

![rig status](docs/assets/cli-status.png)

*Every endpoint in your stack at a glance — gateway, services, and live availability in one command.*

**Hardware usage**

![rig stats](docs/assets/cli-stats.png)

*Full visibility on your setup — gateway status, active services, GPU and CPU memory utilisation for your running model.*

---

## How to add a model

Models management made easy. `rig models install` handles Hugging Face, Ollama, and ComfyUI models — just provide the source and type.

```bash
# Install a full Hugging Face repository
rig models install <huggingface-repo-id>

# Install an Ollama model
rig models install phi3:mini --type ollama

# Install a model via ComfyUI (requires rig comfy start)
rig models install black-forest-labs/FLUX.1-dev --type comfy

# Install a single file from a ComfyUI model repo
rig models install TencentARC/GFPGAN --file GFPGANv1.4.pth --type comfy

```

For gated models (some Llama, Qwen variants), and faster download,  set `HF_TOKEN` in your `.env`.

---

## How to add a preset

A **preset** is an env file in `presets/vllm/` with operational parameters for vLLM.

Presets let you manage different vLLM configurations and switch from one setup to another without headache.

Create one by copying an existing preset and adjusting the values:

```bash
cp presets/vllm/qwen3-8-27b-nvfp4-unsloth.sh presets/vllm/my-preset.sh
# Edit my-preset.sh
rig serve my-preset
```

See `presets/README.md` for the full parameter reference.

---

## NInfer source pinning

NInfer is pinned because upstream is young and active. Its Docker build fetches and verifies the exact commit declared by `NINFER_UPSTREAM_COMMIT` in `compose.yaml` and `services/ninfer/Dockerfile`. Users do not need Git submodules or a separate image-build command. Updating the pin requires reviewing upstream changes, changing both declarations, and revalidating the Dockerfile, executable `--help`, server flags, API routes, model compatibility, and runtime memory profile.

## How to rebuild GPU images

GPU images (Blackwell/sm_120) need to be rebuilt when PyTorch nightly or vLLM updates significantly:

```bash
bash scripts/setup/04-build-gpu-images.sh
```

Or to update all images:

```bash
bash scripts/maintenance/update-images.sh
```

**Need to rebuild just one image?** You can target any service directly with Docker — useful when you've changed a Dockerfile and don't want to wait for a full rebuild:

```bash
# Rebuild only the ComfyUI GPU image
docker build --file services/comfyui/Dockerfile --tag rig-comfyui:latest services/comfyui

# Rebuild only the vLLM GPU image
docker build --file services/vllm/Dockerfile --tag rig-vllm:latest services/vllm
```

The tag must match exactly — that's how `rig comfy start` and `rig serve` find the image.

---

## Accessing from another machine

**Simple — SSH tunnel over HTTP (recommended for private networks)**

Traffic is encrypted by the SSH tunnel itself. No certificate setup needed.

```bash
ssh -L 8080:localhost:80 user@<server-ip>
# then access via http://localhost:8080
curl http://localhost:8080/vllm/v1/models
```

**Secure — SSH tunnel over HTTPS (with trusted certificate)**

Full end-to-end TLS. Requires trusting the mkcert CA on the remote machine once.

```bash
# 1. Create the destination directory (if it doesn't exist)
mkdir -p ~/.local/share/mkcert

# 2. Copy the CA from the server (one-time)
scp user@<server-ip>:~/.local/share/mkcert/rootCA.pem ~/.local/share/mkcert/rootCA.pem
scp user@<server-ip>:~/.local/share/mkcert/rootCA-key.pem ~/.local/share/mkcert/rootCA-key.pem

# 3. Install it (handles browser + system store)
sudo apt install -y mkcert libnss3-tools
mkcert -install

# 4. Open an SSH tunnel
ssh -L 8443:localhost:443 user@<server-ip>

# 5. Access via the tunnel
curl https://localhost:8443/vllm/v1/models
```

For VS Code extensions (Roo Code, Copilot, etc.) add to `~/.bashrc` and restart VS Code:

```bash
export NODE_EXTRA_CA_CERTS="$HOME/.local/share/mkcert/rootCA.pem"
```

**Alternatively — bring your own certificate**

If you plan to access the stack from many machines or expose it externally, replace the mkcert cert with a properly signed one (Let's Encrypt, commercial CA, etc.):

```bash
# Replace these two files with your own cert and key
config/traefik/certs/local.crt
config/traefik/certs/local.key

# Then restart Traefik
docker compose restart traefik
```

Note: Traefik reads `config/traefik/dynamic.yaml` only at startup — restart it after editing.

---

## Storage layout

Keep models, data, and Docker storage separate from the inference services themselves.
I would recommend at least 2 TB of free space for a smooth experience, especially if you plan to work with larger models or multiple models simultaneously.
Docker by itself with cache and images can easily consume 130 GB+. on my setup.
I keep 800 GB free for models, the rest for my data and Docker storage, though this will be used for ComfyUI workflows.

If your server uses different paths than `/models`, `/data`, `/docker`, edit `.env`:

```bash
MODELS_ROOT=/your/models/path
DATA_ROOT=/your/data/path
DOCKER_ROOT=/your/docker/path

```

`DOCKER_ROOT` has two roles:

- **Always used** for rig-stack control-plane bind mounts (for example Traefik configuration and active preset files).
- **Optionally used** for Docker engine + containerd storage during setup step 02, only if you explicitly confirm the relocation prompt.

If Docker already runs other workloads on the host, keep existing engine/containerd roots unless you intentionally migrate data first.

Run `bash scripts/setup/00-init-dirs.sh` to create the subdirectory tree at the new paths.

---

## Extending to other GPUs / OS

| Variable | Options | Effect |
|---|---|---|
| `GPU_MODEL` | `rtx5090`, `rtx4090`, etc. | Validation messaging in setup scripts |
| `OS_FAMILY` | `ubuntu`, `debian` | Apt codename resolution in setup scripts |
| `OS_VERSION` | `24.04`, `22.04`, etc. | Apt codename resolution |

The GPU builds target Blackwell/sm_120 (RTX 5090). For other NVIDIA GPUs, expect fallback kernels with reduced throughput.

---

## Roadmap

- **MCP server** — expose your private AI cloud as an MCP tool layer, pluggable into any MCP-compatible client
- **SGLang support** — add SGLang as an alternative inference backend alongside vLLM
- **ComfyUI workflows** — manage and trigger workflows via `rig comfy workflow`
- **API key authentication** — optional key-based auth for external access with zero overhead on localhost
- **Broader GPU support** — extend nightly PyTorch builds beyond Blackwell / RTX 50xx
- **Multi-distro support** — expand the installer beyond Debian/Ubuntu
- **Model metadata endpoint** — a gateway route that surfaces model capabilities and descriptions dynamically

---

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE).
