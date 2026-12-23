#!/usr/bin/env bash
# Preset: muse-glimmer-1.5-30b-nvfp4-1m — Muse Glimmer 1.5 30B NVFP4 (1M context, single sequence)
# Model:  meta-models/Muse-Glimmer-1.5-30B-NVFP4  (~16.3 GiB weights, QAD NVFP4)
# Drafter: meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant  (DFlash-2, ~1.8 GiB, W4A16 NVFP4)
# Muse: 1M context, FP8 KV cache, single concurrent sequence.
# Video disabled. Image limit: 1. GPU budget: 94% for headless server.
# Based on willyb23/Muse-Glimmer-1.5-30B-RTX-5090-vLLM recipe + FP8 KV correction.
# Tested for: RTX 5090 32 GB, single GPU, vLLM >= 0.36 (post PR #75696)

VLLM_ARGS=(
  vllm serve /models/hf/meta-models/Muse-Glimmer-1.5-30B-NVFP4
  --served-model-name meta-models/Muse-Glimmer-1.5-30B-NVFP4
  --override-generation-config '{"temperature":1.0,"top_k":64,"top_p":0.95,"min_p":0.0}'
  --tensor-parallel-size 1
  --max-model-len 1048576
  --max-num-seqs 1
  --max-num-batched-tokens 4096
  --kv-cache-dtype fp8
  --limit-mm-per-prompt '{"image":8,"video":0}'
  --enable-prefix-caching
  --enable-auto-tool-choice
  --tool-call-parser muse_glimmer
  --reasoning-parser muse_glimmer
  --gpu-memory-utilization 0.94
  --compilation-config '{"cudagraph_mode":"PIECEWISE"}'
  --max-cudagraph-capture-size 32
  --dtype auto
  --trust-remote-code
  --host 0.0.0.0
  --port 8000
  --speculative-config '{"method":"dflash","model":"/models/hf/meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant","num_speculative_tokens":7}'
)