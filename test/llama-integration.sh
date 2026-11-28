#!/usr/bin/env bash
# Offline regression checks: no Docker changes or GPU/model load.
set -euo pipefail
export RIG_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$RIG_ROOT/cli/lib/util/display.sh"
source "$RIG_ROOT/cli/lib/util/core.sh"
source "$RIG_ROOT/cli/lib/util/preset.sh"
source "$RIG_ROOT/cli/lib/util/avail.sh"
source "$RIG_ROOT/cli/lib/llama.sh"
source "$RIG_ROOT/cli/lib/benchmark.sh"
source "$RIG_ROOT/cli/lib/test.sh"
fail() { echo "FAIL: $*" >&2; exit 1; }
[[ "$(_endpoint llama)" == /llama/v1 ]] || fail endpoint
[[ "$(_container_avail llama)" == rig-llama ]] || fail container
_service | grep -Fx llama >/dev/null || fail registry
container_running() { [[ "$1" == rig-llama ]]; }
[[ "$(_service_runtime llama)" == GPU ]] || fail runtime
[[ "$(_container_build llama)" == gpu ]] || fail build
[[ "$(_container_running llama)" == rig-llama ]] || fail resolution
source "$RIG_ROOT/presets/llama/bonsai-2.5-27b.sh"
[[ " ${LLAMA_ARGS[*]} " == *" --ctx-size 65536 "* ]] || fail context
[[ " ${LLAMA_ARGS[*]} " == *" --parallel 1 "* ]] || fail slots
[[ " ${LLAMA_ARGS[*]} " == *" --spec-type draft-mtp "* ]] || fail mtp
[[ " ${LLAMA_ARGS[*]} " == *" --jinja "* ]] || fail tools
[[ "$LLAMA_MODEL" == *PTQ1_0-mtp.gguf ]] || fail model
_llama_preset_file ../escape >/dev/null 2>&1 && fail traversal
_model_avail() { echo bonsai-2.5-27b; }
_service_preset_name() { echo bonsai-2.5-27b; }
json="$(_benchmark_build_services_json "" llama)"
python3 -c 'import json,sys; d=json.loads(sys.argv[1]); assert d["llama"]["models"] == ["bonsai-2.5-27b"]; assert d["llama"]["runtime"] == "GPU"' "$json"
# Capture test dispatch rather than executing curl.
bash() { printf '%s\n' "$*"; }
result="$(cmd_test prompt --llama)"
[[ "$result" == *"test/prompt.sh --service llama"* ]] || fail explicit-test
result="$(cmd_test prompt)"
[[ "$result" == *"test/prompt.sh --service llama"* ]] || fail auto-test
unset -f bash
# Missing files must fail before building or changing any preset/container.
require_docker() { :; }
_llama_require_gpu() { :; }
MODELS_ROOT=/nonexistent-rig-test
rig_compose() { fail "unexpected Compose call: $*"; }
set_active_preset() { fail "unexpected preset change"; }
_llama_start bonsai-2.5-27b >/dev/null 2>&1 && fail missing-model
# A live primary backend is stopped (not refused) before llama starts.
_llama_source_metadata() { LLAMA_MODEL=/models/cli/rig; unset LLAMA_MMPROJ; LLAMA_MODEL_ID=test; LLAMA_ARGS=(--ctx-size 65536); }
MODELS_ROOT="$RIG_ROOT"
_stopped=()
_stop_vllm_containers() { _stopped+=(vllm); }
_stop_ninfer_container() { _stopped+=(ninfer); }
_container_running() { [[ "$1" == ninfer ]] && echo rig-ninfer; }
rig_compose() { :; }
set_active_preset() { :; }
set_loaded_preset() { :; }
_llama_start bonsai-2.5-27b >/dev/null 2>&1 || fail active-primary-started
[[ " ${_stopped[*]} " == *" ninfer "* ]] || fail did-not-stop-ninfer
# Exercise actual Bash completion with controlled shell-completion inputs.
source "$RIG_ROOT/cli/completions/rig.bash"
_rig_root() { echo "$RIG_ROOT"; }
_init_completion() { words=(rig llama ""); cword=2; cur=""; prev=llama; }
_rig_completions
[[ " ${COMPREPLY[*]} " == *" bonsai-2.5-27b "* ]] || fail preset-completion
_init_completion() { words=(rig llama start ""); cword=3; cur=""; prev=start; }
_rig_completions
[[ " ${COMPREPLY[*]} " == *" bonsai-2.5-27b "* ]] || fail start-completion
python3 - "$RIG_ROOT" <<'CHECK'
import sys
from pathlib import Path
root = Path(sys.argv[1])
sys.path.insert(0, str(root / 'test'))
from benchmarker.cli import _ENDPOINTS
assert _ENDPOINTS['llama'] == '/llama/v1'
assert _ENDPOINTS['ninfer'] == '/ninfer/v1'
from benchmarker.matrix import build
specs = build({'llama': {'models': ['bonsai-2.5-27b'], 'runtime': 'GPU', 'build': 'gpu'}},
              [{'name': 'smoke', 'type': 'completion', 'max_tokens': 16, 'prompt': 'Hi', 'image_path': ''}])
assert len(specs) == 1 and specs[0].service == 'llama'
compose = (root / 'compose.yaml').read_text()
assert '127.0.0.1:${LLAMA_PORT:-8082}:8080' in compose
assert './.preset.active.llama:/preset/llama.sh:ro' in compose
routing = (root / 'config/traefik/dynamic.yaml').read_text()
assert routing.count('http://rig-llama:8080') == 2
assert 'PathPrefix(`/llama`)' in routing
CHECK
echo "PASS: llama registry, preset, benchmark, test dispatch, preflight, completions, routing"
