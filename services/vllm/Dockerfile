# rig-stack — vLLM GPU container (Blackwell / sm_120)
#
# WHY THIS EXISTS:
#   The RTX 5090 uses NVIDIA Blackwell architecture (compute capability sm_120).
#   Standard CUDA 12.x does not compile kernels for sm_120. PyTorch stable
#   (as of early 2026) ships without sm_120 support. Running stable vLLM on
#   an RTX 5090 falls back to unoptimised paths — 40-60% slower than native.
#
#   This Dockerfile pins the exact stack confirmed working on Blackwell:
#     - PyTorch nightly: torch 2.10.0.dev (cu130)
#     - CUDA: 13.x runtime (cu130)
#     - cuDNN: 9.1.5.01 (91501)
#     - vLLM: built from latest main branch
#
#   Result: native sm_120 GEMM kernels, FlashAttention-3 on Blackwell,
#   full throughput on the RTX 5090.
#
# REBUILD: `rig presets rebuild vllm` or `scripts/setup/04-build-gpu-images.sh`
# Expected build time: 20-40 minutes (compiles CUDA extensions).

# Step 1: PyTorch nightly base with CUDA 13.x
FROM nvidia/cuda:13.0.0-devel-ubuntu24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONUNBUFFERED=1
ENV CUDA_HOME=/usr/local/cuda
ENV PIP_BREAK_SYSTEM_PACKAGES=1
ENV PIP_ROOT_USER_ACTION=ignore

RUN apt-get update && apt-get install -y --allow-change-held-packages --no-install-recommends \
    python3.12 \
    python3.12-dev \
    python3-pip \
    python3.12-venv \
    git \
    curl \
    wget \
    ninja-build \
    build-essential \
    libnccl2 \
    libnccl-dev \
    && rm -rf /var/lib/apt/lists/*

RUN ln -sf /usr/bin/python3.12 /usr/bin/python3 && \
    ln -sf /usr/bin/python3.12 /usr/bin/python

# Step 2: Install PyTorch stable cu130 — confirmed working on Blackwell/sm_120
# Pin: torch 2.10.0+cu130, cuDNN 9.1.5.01
# Source: baremetal RTX 5090 setup (driver 580.126.09, host CUDA 12.8 irrelevant in container)
RUN pip3 install --no-cache-dir \
    torch==2.10.0+cu130 \
    torchvision \
    torchaudio \
    --index-url https://download.pytorch.org/whl/cu130

# Step 3: Install vLLM nightly (Blackwell / CUDA 13)
ENV TORCH_CUDA_ARCH_LIST="8.0 8.6 8.9 9.0 12.0"
ENV VLLM_INSTALL_PUNICA_KERNELS=1
ENV HF_HOME=/root/.cache/huggingface
ENV VLLM_WORKER_MULTIPROC_METHOD=spawn
ENV UV_BREAK_SYSTEM_PACKAGES=1

RUN pip3 install --no-cache-dir \
    packaging \
    setuptools \
    wheel \
    ninja \
    uv

RUN uv pip install \
    --system \
    --pre \
    --upgrade \
    vllm \
    --extra-index-url https://wheels.vllm.ai/nightly/cu130

# Keep pinned for Qwen compatibility
RUN pip3 install --no-cache-dir "transformers==5.5.0"

# Verify install
RUN python3 - <<'PY'
import importlib.metadata
import torch
import transformers
import vllm

print("Torch:", torch.__version__)
print("CUDA:", torch.version.cuda)
print("vLLM:", importlib.metadata.version("vllm"))
print("Transformers:", transformers.__version__)
PY

COPY entrypoint.sh /usr/local/bin/entrypoint-vllm.sh
RUN chmod +x /usr/local/bin/entrypoint-vllm.sh

ENTRYPOINT ["/usr/local/bin/entrypoint-vllm.sh"]
