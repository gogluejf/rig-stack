#!/usr/bin/env bash
# Single prompt: get a clean, complete response (no streaming)
# Run: ./test/prompt.sh [--service vllm|ninfer|llama|basalt|ollama] [--thinking] [optional custom prompt]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/curl/common.sh"

SERVICE="${SERVICE:-vllm}"
ENABLE_THINKING=false
SYSTEM_PROMPT="${SYSTEM_PROMPT:-You are a story telling assistant. Tell engaging stories in response to user prompts.}"
USER_PROMPT="${USER_PROMPT:-Tell me a story about a mouse knight and a cat dragon.}"

CUSTOM_PROMPT_ARGS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --service)
        [[ $# -lt 2 ]] && { echo "Error: --service requires an argument" >&2; exit 1; }
        SERVICE="$2"; shift 2 ;;
    --thinking) ENABLE_THINKING=true; shift ;;
    *) CUSTOM_PROMPT_ARGS+=("$1"); shift ;;
  esac
done
[[ ${#CUSTOM_PROMPT_ARGS[@]} -gt 0 ]] && USER_PROMPT="${CUSTOM_PROMPT_ARGS[*]}"

if [[ -z "${API_URL:-}" ]]; then
  require_service "${SERVICE}"
  API_URL="$(resolve_api_url "${SERVICE}")"
fi
MODEL="${MODEL:-$(detect_model)}"
require_model "${MODEL}"

_DATA="$(jq -nc \
  --arg model "${MODEL}" \
  --arg system "${SYSTEM_PROMPT}" \
  --arg user "${USER_PROMPT}" \
  --arg service "${SERVICE}" \
  --argjson enable_thinking "${ENABLE_THINKING}" \
  '({model:$model,stream:false,max_tokens:5000,messages:[{role:"system",content:$system},{role:"user",content:$user}]})
   + (if $service == "ninfer"
      then {enable_thinking:$enable_thinking}
      else {chat_template_kwargs:{enable_thinking:$enable_thinking}}
      end)')"

save_curl "${_DATA}" "-s"
show_curl_line

_response="$(curl -s "${API_URL}" \
  -H "Content-Type: application/json" \
  -d @/tmp/curl/body.json)"

if printf '%s' "${_response}" | jq -e '.error' >/dev/null 2>&1; then
  show_curl_error "${_response}"
  exit 1
fi

printf '%s' "${_response}" | jq -r '.choices[0].message.content // .'
