# rig-stack — ComfyUI GPU container (Blackwell / sm_120)
#
# WHY THIS EXISTS:
#   Same reason as vllm/Dockerfile — the RTX 5090 (sm_120) requires
#   PyTorch nightly cu130 to run native Blackwell kernels. Standard PyTorch
#   stable falls back to unoptimised paths on Blackwell, giving ~40-60% less
#   throughput on diffusion workloads.
#
# Pinned stack (same as vllm for consistency):
#   - PyTorch nightly: torch 2.10.0.dev (cu130)
#   - CUDA: 13.x runtime (cu130)
#   - cuDNN: 9.1.5.01 (91501)
#   - ComfyUI: latest main branch
#
# REBUILD: `rig presets rebuild comfyui` or `scripts/setup/04-build-gpu-images.sh`

FROM nvidia/cuda:12.8.0-devel-ubuntu24.04 AS base

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONUNBUFFERED=1
ENV PIP_BREAK_SYSTEM_PACKAGES=1

RUN apt-get update && apt-get install -y --allow-change-held-packages --no-install-recommends \
    python3.12 \
    python3.12-dev \
    python3-pip \
    python3.12-venv \
    git \
    curl \
    wget \
    libgl1 \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender-dev \
    && rm -rf /var/lib/apt/lists/*

RUN ln -sf /usr/bin/python3.12 /usr/bin/python3 && \
    ln -sf /usr/bin/python3.12 /usr/bin/python

# Install PyTorch nightly cu130 for current Blackwell support.
# Note: nightly wheel versions rotate frequently, so avoid hard pinning date tags.
RUN pip3 install --no-cache-dir \
    torch \
    torchvision \
    torchaudio \
    --index-url https://download.pytorch.org/whl/nightly/cu130

# Clone and install ComfyUI
WORKDIR /comfyui
RUN git clone https://github.com/comfyanonymous/ComfyUI.git . && \
    pip3 install --no-cache-dir -r requirements.txt

# Runtime dependencies for all supported workflows
RUN pip3 install --no-cache-dir \
    # FaceFusion — face swap via inswapper_128
    onnxruntime-gpu \
    insightface \
    # StarVector — SVG generation
    cairosvg \
    # General vision/image utilities
    opencv-python-headless \
    Pillow \
    scipy


ENV COMFYUI_MODEL_PATH=/models
ENV COMFYUI_OUTPUT_DIR=/outputs
ENV COMFYUI_INPUT_DIR=/inputs

EXPOSE 8188

RUN python -m pip install --no-cache-dir --upgrade --pre comfyui-manager

COPY entrypoint.sh /usr/local/bin/entrypoint-comfyui.sh
RUN chmod +x /usr/local/bin/entrypoint-comfyui.sh

CMD ["/usr/local/bin/entrypoint-comfyui.sh"]
