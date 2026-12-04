#!/usr/bin/env bash
# Basalt Qwen4-35B-A3B NVFP4 — experimental 832K context, single-stream preset.
# Use: RTX 5090 long-context text/vision serving with MTP speculative decoding.
# Engine: jesdga95/basalt (Strata fork, sm_120), pinned in services/basalt/Dockerfile.
# Pack: kaushikvira/Qwen4-35B-A3B-nvfp4-basalt (benchmark-verified on the 5090).
#
# The 42 GiB .basalt file includes the ~20B PLE n-gram table; Basalt keeps the
# NVFP4 experts VRAM-resident (~21-24 GiB) and offloads the PLE table + KV
# overflow to host RAM. max-running is 1 so a single stream owns the full KV pool.
#
# Serving config is generated into /data/basalt_config.json by the entrypoint
# from these values (see compose.yaml basalt service).

BASALT_MODEL_ID="qwen4-35b-a3b"
BASALT_ARTIFACT="/models/hf/kaushikvira/Qwen4-35B-A3B-nvfp4-basalt/Qwen4-35B-A3B-NVFP4.basalt"
BASALT_PROFILE="/models/hf/kaushikvira/Qwen4-35B-A3B-nvfp4-basalt/qwen4exp-40x256.prof"
BASALT_ARTIFACT_SIZE=45371275429
BASALT_ARTIFACT_SHA256="48b940416767872aa20e604afdbbb42eab41c8ad4381d96a36045d8ebc98410a"

# Serving parameters (rendered into basalt_config.json v2 by the entrypoint).
BASALT_GPU="0"
BASALT_KV="int8"
BASALT_MAX_CONTEXT=851968
BASALT_MAX_RUNNING=1
BASALT_VISION="dynamic"
BASALT_SPEC=8
BASALT_REASONING_BUDGET=65536
BASALT_REASONING_EFFORT="high"
BASALT_TEMPERATURE=1.0
BASALT_TOP_P=0.95
BASALT_TOP_K=20
# Host-side caches (GiB / MiB). Conversation cache parks prefix/history KV in RAM.
BASALT_PROMPT_CACHE_GIB=24
BASALT_CONVERSATION_CACHE_MIB=65536
BASALT_CONVERSATION_SLOTS=16
BASALT_VRAM_RESERVE_MIB=800
