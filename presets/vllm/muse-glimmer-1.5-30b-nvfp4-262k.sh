#!/usr/bin/env bash
# Preset: muse-glimmer-1.5-30b-nvfp4-262k — Muse Glimmer 1.5 30B NVFP4 (262K, no drafter)
# Model:  meta-models/Muse-Glimmer-1.5-30B-NVFP4  (~16.3 GiB weights, QAD NVFP4)
# No DFlash drafter — pure autoregressive generation (~83 tok/s, saves ~1.8 GiB VRAM).
# Muse: 262K context, FP8 KV cache. Video disabled. Image limit: 8.
# GPU budget: 85% (lower VRAM requirement, fits on 24 GB cards).
# Based on willyb23/Muse-Glimmer-1.5-30B-RTX-5090-vLLM recipe + FP8 KV correction.
# Tested for: RTX 5090 32 GB, single GPU, vLLM >= 0.36 (post PR #75696)

VLLM_ARGS=(
  vllm serve /models/hf/meta-models/Muse-Glimmer-1.5-30B-NVFP4
  --served-model-name meta-models/Muse-Glimmer-1.5-30B-NVFP4
  --override-generation-config '{"temperature":1.0,"top_k":64,"top_p":0.95,"min_p":0.0}'
  --tensor-parallel-size 1
  --max-model-len 262144
  --max-num-seqs 1
  --max-num-batched-tokens 4096
  --kv-cache-dtype fp8
  --limit-mm-per-prompt '{"image":8,"video":0}'
  --enable-prefix-caching
  --enable-auto-tool-choice
  --tool-call-parser muse_glimmer
  --reasoning-parser muse_glimmer
  --gpu-memory-utilization 0.70
  --compilation-config '{"cudagraph_mode":"PIECEWISE"}'
  --max-cudagraph-capture-size 32
  --dtype auto
  --trust-remote-code
  --host 0.0.0.0
  --port 8000
)