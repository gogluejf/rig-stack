#!/usr/bin/env bash
# Bonsai 2.5 27B — PrismML PTQ1_0 with built-in MTP, RTX 5090.
# 240K total context, one request slot; leaves more headroom than auto parallelism.
# Model card: https://huggingface.co/prism-ml/Ternary-Bonsai-2.5-27B-GGUF
# CPU vision projector avoids reserving additional GPU memory for image encoding.
LLAMA_MODEL_ID="bonsai-2.5-27b"
LLAMA_MODEL="/models/hf/prism-ml/Ternary-Bonsai-2.5-27B-GGUF/Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf"
LLAMA_MMPROJ="/models/hf/prism-ml/Ternary-Bonsai-2.5-27B-GGUF/Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf"
LLAMA_ARGS=(
    --model "$LLAMA_MODEL"
    --alias "$LLAMA_MODEL_ID"
    --mmproj "$LLAMA_MMPROJ"
    --no-mmproj-offload
    --host 0.0.0.0
    --port 8080
    --ctx-size 245760
    --parallel 1
    --n-gpu-layers 99
    --flash-attn on
    --cache-type-k q8_0
    --cache-type-v q4_0
    --batch-size 512
    --ubatch-size 256
    --jinja
    --metrics
    --spec-type draft-mtp
    --spec-draft-n-min 0
    --spec-draft-n-max 3
    --spec-draft-p-min 0.1
    --spec-draft-type-k q4_0
    --spec-draft-type-v q4_0
    --temp 1.0
    --top-p 0.95
    --top-k 20
    --min-p 0
    --repeat-penalty 1.0
)
