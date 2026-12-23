#!/usr/bin/env bash
# Shared preset entrypoint. No model loading or kernel JIT during installation.
set -euo pipefail
source /preset/vllm.sh
exec "${VLLM_ARGS[@]}"
