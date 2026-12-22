#!/usr/bin/env bash
# Install the Muse Glimmer 1.5 30B NVFP4 model set for vLLM:
#   1. meta-models/Muse-Glimmer-1.5-30B-NVFP4            (main model, ~17.4 GB, QAD NVFP4)
#   2. meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant  (DFlash-2 drafter, ~1.9 GB, W4A16 NVFP4)
#   3. Rebuild rig-vllm if the image lacks Muse Glimmer 1.5 support
#      (upstream PR vllm-project/vllm#75696, merged 2026-12-21 — requires nightly rebuild)
#
# After this script:  rig serve muse-glimmer-1.5-30b-nvfp4

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="${SCRIPT_DIR}/../.."

# ── 1. Download models ─────────────────────────────────────────────────────────
echo "── Downloading Muse Glimmer 1.5 models ──"
rig models install meta-models/Muse-Glimmer-1.5-30B-NVFP4
rig models install meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant

# ── 2. Rebuild rig-vllm if Muse Glimmer support is missing ────────────────────
# The current image may predate the Muse Glimmer 1.5 merge. Check by looking
# for the model architecture in the installed vLLM package.
echo ""
echo "── Checking rig-vllm image for Muse Glimmer support ──"

if ! docker image inspect rig-vllm:latest >/dev/null 2>&1; then
    echo "rig-vllm:latest not found — will build."
    NEED_REBUILD=true
elif docker run --rm --entrypoint sh rig-vllm:latest \
    -c "grep -rl 'MuseGlimmer' /usr/local/lib/python3.12/dist-packages/vllm/model_executor/models/ 2>/dev/null" \
    | grep -q .; then
    echo "✓ Muse Glimmer support already present — no rebuild needed."
    NEED_REBUILD=false
else
    echo "✗ Muse Glimmer support NOT found in rig-vllm:latest."
    NEED_REBUILD=true
fi

if $NEED_REBUILD; then
    echo ""
    echo "── Rebuilding rig-vllm (installs latest vLLM nightly with Muse Glimmer) ──"
    echo "   Expected build time: 20-40 minutes."
    docker build \
        --file "${ROOT_DIR}/services/vllm/Dockerfile" \
        --tag rig-vllm:latest \
        --progress=plain \
        "${ROOT_DIR}/services/vllm"
    echo ""
    echo "✓ rig-vllm rebuilt."
fi

echo ""
echo "── Done ──"
echo "  Serve with:  rig serve muse-glimmer-1.5-30b-nvfp4"