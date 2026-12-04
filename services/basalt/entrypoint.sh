#!/usr/bin/env bash
# Render /data/basalt_config.json (v2) from the active preset, then exec the server.
# The compose service mounts the active preset at /preset/basalt.sh; we source it
# here so every BASALT_* var is set regardless of how CMD/ENTRYPOINT chain.
set -euo pipefail

PRESET=/preset/basalt.sh
if [[ ! -r "${PRESET}" ]]; then
    echo "Missing Basalt preset: ${PRESET} (run: rig basalt preset set <name>)" >&2
    exit 1
fi
# shellcheck disable=SC1090
set -a; . "${PRESET}"; set +a

: "${BASALT_MODEL_ID:?preset must set BASALT_MODEL_ID}"
: "${BASALT_ARTIFACT:?preset must set BASALT_ARTIFACT}"
: "${BASALT_MAX_CONTEXT:?preset must set BASALT_MAX_CONTEXT}"
: "${BASALT_MAX_RUNNING:?preset must set BASALT_MAX_RUNNING}"

CONFIG=/data/basalt_config.json

cat > "${CONFIG}" <<JSON
{
  "version": 2,
  "engine": {
    "resident-experts": true,
    "spec": ${BASALT_SPEC:-8},
    "prefill": "auto",
    "relaxed-drafting": 0.5,
    "prompt-cache": ${BASALT_PROMPT_CACHE_GIB:-24},
    "checkpoint-pool-mib": 8192,
    "vram-reserve-mib": ${BASALT_VRAM_RESERVE_MIB:-800},
    "conversation-cache-mib": ${BASALT_CONVERSATION_CACHE_MIB:-65536},
    "conversation-cache-slots": ${BASALT_CONVERSATION_SLOTS:-16},
    "conversation-cache-min-free-mib": 8192,
    "conversation-cache-min-tokens": 10000
  },
  "models": [
    {
      "alias": "${BASALT_MODEL_ID}",
      "model": "${BASALT_ARTIFACT}",
      "gpu": "${BASALT_GPU:-0}",
      "kv": "${BASALT_KV:-int8}",
      "max-context": ${BASALT_MAX_CONTEXT},
      "max-running": ${BASALT_MAX_RUNNING},
      "vision": "${BASALT_VISION:-dynamic}",
      "reasoning-budget-tokens": ${BASALT_REASONING_BUDGET:-65536},
      "reasoning-effort": "${BASALT_REASONING_EFFORT:-high}",
      "thinking-loop-tokens": 1024,
      "temperature": ${BASALT_TEMPERATURE:-1.0},
      "top-p": ${BASALT_TOP_P:-0.95},
      "top-k": ${BASALT_TOP_K:-20}
    }
  ],
  "server": {
    "host": "0.0.0.0",
    "port": 8080
  }
}
JSON

echo "Rendered Basalt config:" >&2
cat "${CONFIG}" >&2
exec basalt serve --config "${CONFIG}" --host 0.0.0.0 --allowed-host rig-basalt
