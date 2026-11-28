#!/usr/bin/env bash
set -euo pipefail
preset=/preset/llama.sh
[[ -r "$preset" ]] || { echo "Missing llama preset: $preset" >&2; exit 1; }
source "$preset"
[[ "$(declare -p LLAMA_ARGS 2>/dev/null)" == "declare -a "* ]] || {
    echo "Preset must define LLAMA_ARGS as an array" >&2; exit 1;
}
[[ ${#LLAMA_ARGS[@]} -gt 0 ]] || { echo "Empty LLAMA_ARGS" >&2; exit 1; }
[[ -f "${LLAMA_MODEL:-}" ]] || { echo "Missing model: ${LLAMA_MODEL:-}" >&2; exit 1; }
if [[ -n "${LLAMA_MMPROJ:-}" && ! -f "$LLAMA_MMPROJ" ]]; then
    echo "Missing vision projector: $LLAMA_MMPROJ" >&2
    exit 1
fi
exec llama-server "${LLAMA_ARGS[@]}"
