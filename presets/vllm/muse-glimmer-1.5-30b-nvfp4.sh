#!/usr/bin/env bash
# Preset: muse-glimmer-1.5-30b-nvfp4 — Muse Glimmer 1.5 30B NVFP4 (single GPU)
# Model:  meta-models/Muse-Glimmer-1.5-30B-NVFP4  (~16.3 GiB weights, QAD NVFP4)
# Drafter: meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant  (DFlash-2, ~1.8 GiB, W4A16 NVFP4)
# Use:    Agentic coding, long-running workflows, 1M-token context, multimodal (text/image/video).
# Notes:  Requires rig-vllm rebuilt with Muse Glimmer 1.5 support (upstream PR vllm-project/vllm#75696,
#         merged 2026-12-21). Rebuild: bash scripts/setup/04-build-gpu-images.sh --force
#         4-bit KV cache (nvfp4_swa_fp8) needs Blackwell + flashinfer-cubin; drop to
#         --kv-cache-dtype auto if the flag is rejected by your vLLM build.
# Context: 1,048,576 tokens (model max). KV budget: 512K+ at 4-bit global / FP8 SWA.
# Tested for: RTX 5090 32 GB, single GPU, vLLM >= 0.24 (post #75696)

VLLM_ARGS=(
  vllm serve /models/hf/meta-models/Muse-Glimmer-1.5-30B-NVFP4
  --served-model-name meta-models/Muse-Glimmer-1.5-30B-NVFP4
  --override-generation-config '{"temperature":1.0,"top_k":64,"top_p":0.95,"min_p":0.0}'
  --tensor-parallel-size 1
  --max-model-len 1048576
  --max-num-seqs 1
  --max-num-batched-tokens 4096
  --kv-cache-dtype nvfp4_swa_fp8
  --enable-prefix-caching
  --gpu-memory-utilization 0.98
  --max-cudagraph-capture-size 32
  --dtype auto
  --trust-remote-code
  --host 0.0.0.0
  --port 8000
  --speculative-config '{"method":"dflash","model":"/models/hf/meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant","num_speculative_tokens":15}'
)