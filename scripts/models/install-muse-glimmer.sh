#!/usr/bin/env bash
# Install Muse and verify the pinned RTX 5090 vLLM recipe image.
# Downloads and image prerequisite checks are idempotent; no JIT build or launch.
# This shared vLLM image also serves other presets; validate them after changes.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# Load settings explicitly without overwriting variables already exported by the shell.
set -a
source "${ROOT_DIR}/.env"
set +a
FORCE=false
usage() {
    echo "Usage: bash scripts/models/install-muse-glimmer.sh [--force]"
    echo "--force  Rebuild/verify the pinned image even when checks pass."
    echo "No model download with --skip-download. Does not start or restart services."
}
while [[ $# -gt 0 ]]; do
    case "$1" in
        --force) FORCE=true; shift ;;
        --skip-download) SKIP_DOWNLOAD=true; shift ;;
        --help|-h) usage; exit 0 ;;
        *) echo "Unknown argument: $1" >&2; usage >&2; exit 1 ;;
    esac
done
SKIP_DOWNLOAD="${SKIP_DOWNLOAD:-false}"
for cmd in rig docker curl; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "Required command missing: $cmd" >&2; exit 1; }
done
docker info >/dev/null 2>&1 || { echo "Docker daemon unavailable or access denied." >&2; exit 1; }

check_image() {
    docker image inspect rig-vllm:latest >/dev/null 2>&1 || return 1
    # No GPU, network, model weights, or kernel compilation for this check.
    # Match Compose's host UID/GID and persistent cache layout.
    docker run --rm --network none --user "$(id -u):$(id -g)" --entrypoint python3 \
        --mount "type=bind,src=${DATA_ROOT:-/data}/.cache/vllm,dst=/root/.cache" \
        --mount "type=bind,src=${DATA_ROOT:-/data}/.cache/torch,dst=/root/.cache/torch" \
        --mount "type=bind,src=${DATA_ROOT:-/data}/.cache/flashinfer,dst=/root/.cache/flashinfer" \
        rig-vllm:latest -c '
import ast
import importlib.metadata as metadata
import importlib.util
import subprocess
from transformers.models.auto.configuration_auto import CONFIG_MAPPING
from vllm.model_executor.models import ModelRegistry
# The pinned upstream image contains unrelated pip dependency conflicts.
# Record them; do not silently upgrade its CUDA/NCCL stack to make checks pass.
print(subprocess.run(["python3", "-m", "pip", "check"], capture_output=True, text=True).stdout.strip())
assert metadata.version("vllm") == "0.36.0rc1.dev217+g124544149"
assert CONFIG_MAPPING["muse_glimmer"].model_type == "muse_glimmer"
architectures = ModelRegistry.get_supported_archs()
for name in ("MuseGlimmerForConditionalGeneration", "DFlash2DraftModel"):
    assert name in architectures, f"Missing architecture: {name}"
parser_source = importlib.util.find_spec("vllm.reasoning.muse_glimmer_reasoning_parser").origin
tree = ast.parse(open(parser_source).read())
names = {cls.name for cls in tree.body if isinstance(cls, ast.ClassDef)}
assert "MuseGlimmerGrammarGate" in names, "Recipe parser patch missing; rebuild required"
print("vLLM:", metadata.version("vllm"))
print("Transformers:", metadata.version("transformers"))
'
}

if [[ "$SKIP_DOWNLOAD" == false ]]; then
    echo "── Downloading Muse Glimmer models (existing downloads are reused) ──"
    rig models install meta-models/Muse-Glimmer-1.5-30B-NVFP4
    rig models install meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant
fi

echo "── Checking pinned vLLM image and parser patch ──"
if ! $FORCE && check_image; then
    echo "✓ Image prerequisites pass — rebuild skipped."
else
    echo "── Building rig-vllm from the pinned RTX 5090 recipe image ──"
    docker build --file "${ROOT_DIR}/services/vllm/Dockerfile" \
        --tag rig-vllm:latest --progress=plain "${ROOT_DIR}/services/vllm"
    if ! check_image; then
        echo "Image verification failed; installation incomplete." >&2
        exit 1
    fi
    echo "✓ Image prerequisites and parser patch verified."
fi
echo "── Prerequisites ready; GPU startup still needs a serving test ──"
echo "Running containers were not changed."
echo "Serve with: rig serve muse-glimmer-1.5-30b-nvfp4"
