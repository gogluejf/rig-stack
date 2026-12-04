#!/usr/bin/env bash
# cli/lib/llama.sh — rig llama subcommand

cmd_llama() {
    case "${1:-}" in
        --help|-h) _llama_help ;;
        start) shift; _llama_start "$@" ;;
        stop) _llama_stop ;;
        logs) _llama_logs ;;
        preset) shift; _llama_preset "$@" ;;
        *) _llama_start "$@" ;;
    esac
}

_llama_help() {
    echo -e "\n${BOLD}rig llama${RESET} — manage llama.cpp GGUF serving"
    echo ""
    echo -e "${GREEN}Usage:${RESET}"
    echo "  rig llama [start] [<preset>]"
    echo "  rig llama stop"
    echo "  rig llama logs"
    echo "  rig llama preset list"
    echo "  rig llama preset set <name>"
    echo "  rig llama preset show [<name>]"
    echo ""
    echo -e "${GREEN}Example:${RESET}"
    echo "  rig llama bonsai-2.5-27b"
}

_llama_preset_file() {
    [[ "$1" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || { echo "Invalid preset name" >&2; return 1; }
    printf '%s/presets/llama/%s.sh' "${RIG_ROOT}" "$1"
}

_llama_source_metadata() {
    local file="$1"
    # shellcheck disable=SC1090
    source "${file}"
    [[ -n "${LLAMA_MODEL:-}" && -n "${LLAMA_MODEL_ID:-}" ]] || {
        echo -e "${RED}Preset must define LLAMA_MODEL and LLAMA_MODEL_ID: ${file}${RESET}" >&2
        return 1
    }
    [[ "$(declare -p LLAMA_ARGS 2>/dev/null)" == "declare -a "* ]] || {
        echo -e "${RED}Preset must define LLAMA_ARGS: ${file}${RESET}" >&2
        return 1
    }
    [[ ${#LLAMA_ARGS[@]} -gt 0 && "$LLAMA_MODEL" == /models/* ]] || {
        echo "Preset needs nonempty LLAMA_ARGS and a model beneath /models/." >&2; return 1;
    }
    [[ -z "${LLAMA_MMPROJ:-}" || "$LLAMA_MMPROJ" == /models/* ]] || {
        echo "Projector must be beneath /models/." >&2; return 1;
    }
}

_llama_require_gpu() {
    command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1 || {
        echo "llama.cpp GPU serving requires a working NVIDIA driver." >&2; return 1;
    }
}

_llama_list() {
    local active models_root="${MODELS_ROOT:-/models}" file
    active="$(get_active_preset_name llama)"
    echo ""
    print_header "llama.cpp presets"
    hr 108
    printf "  ${BOLD}%-2s %-28s %-18s %-12s %s${RESET}\n" "" "PRESET" "MODEL" "CONTEXT" "ARTIFACT"
    hr 108
    for file in "${RIG_ROOT}/presets/llama/"*.sh; do
        [[ -f "${file}" ]] || continue
        unset LLAMA_MODEL_ID LLAMA_MODEL LLAMA_MMPROJ LLAMA_ARGS
        _llama_source_metadata "${file}" || continue
        local name marker context host_artifact status
        name="$(basename "${file}" .sh)"
        marker=" "
        [[ "${name}" == "${active}" ]] && marker="${GREEN}✓${RESET}"
        context="$(awk '$1 == "--ctx-size" {print $2; exit}' "${file}")"
        host_artifact="${models_root}${LLAMA_MODEL#/models}"
        status="${GREEN}installed${RESET}"
        [[ -f "${host_artifact}" ]] || { status="${RED}missing${RESET}"; marker="${RED}●${RESET}"; }
        printf "  %b %-28s %-18s %-12s %b\n" "${marker}" "${name}" "${LLAMA_MODEL_ID}" "${context:--}" "${status}"
    done
    hr 108
    echo -e "  ${DIM}✓ = active  ${RED}●${RESET}${DIM} = exact artifact missing${RESET}"
    echo ""
}

_llama_start() {
    local preset_name="${1:-}"
    [[ $# -le 1 ]] || { echo -e "${RED}Usage: rig llama [start] [<preset>]${RESET}"; return 1; }
    if [[ -z "${preset_name}" ]]; then
        preset_name="$(get_active_preset_name llama)"
        [[ -n "${preset_name}" ]] || {
            echo -e "${RED}No llama.cpp preset selected. Run: rig llama preset list${RESET}"; return 1;
        }
        echo -e "${DIM}  Using active preset: ${preset_name}${RESET}"
    fi

    local preset_file
    preset_file="$(_llama_preset_file "${preset_name}")" || return 1
    [[ -f "${preset_file}" ]] || {
        echo -e "${RED}llama.cpp preset '${preset_name}' not found.${RESET}"; return 1;
    }

    require_docker
    _llama_require_gpu || return 1
    unset LLAMA_MODEL_ID LLAMA_MODEL LLAMA_MMPROJ LLAMA_ARGS
    _llama_source_metadata "${preset_file}" || return 1

    local host_artifact="${MODELS_ROOT:-/models}${LLAMA_MODEL#/models}"
    [[ -f "${host_artifact}" ]] || {
        echo -e "${RED}llama.cpp artifact not found: ${host_artifact}${RESET}"
        echo "Install it with: bash install-bonsai-2.5-27b.sh"
        return 1
    }
    if [[ -n "${LLAMA_MMPROJ:-}" && ! -f "${MODELS_ROOT:-/models}${LLAMA_MMPROJ#/models}" ]]; then
        echo "Missing vision projector. Run: bash install-bonsai-2.5-27b.sh" >&2
        return 1
    fi
    # Free the shared GPU and /inference route, same as vLLM/NInfer do.
    _stop_vllm_containers
    _stop_ninfer_container
    _stop_basalt_container
    if ! docker image inspect rig-llama:latest >/dev/null 2>&1; then
        echo -e "${CYAN}Building llama.cpp image for first use...${RESET}"
        echo -e "${DIM}This one-time CUDA build can take a while.${RESET}"
        rig_compose --profile llama build llama || return 1
    fi

    set_active_preset llama "${preset_file}"

    echo -e "${CYAN}Starting llama.cpp with preset '${preset_name}'...${RESET}"
    rig_compose --profile llama up -d --force-recreate llama || return 1
    set_loaded_preset llama "${preset_file}"

    echo -e "${GREEN}✓  llama.cpp starting${RESET}"
    echo -e "  Explicit : $(_avail_proxy_base)/llama/v1"
    echo -e "  Canonical: $(_avail_proxy_base)/inference/v1"
    echo -e "  Direct   : http://localhost:${LLAMA_PORT:-8082}/v1"
    echo -e "  Model    : ${LLAMA_MODEL_ID}"
    echo -e "  Preset   : ${preset_name}"
    echo -e "  Runtime  : GPU"
    echo -e "  Build    : gpu"
    echo -e "  Image    : rig-llama:latest"
    echo -e "  Container: rig-llama"

    _llama_preset_show "${preset_name}"

    echo -e "  ${YELLOW}${BOLD}Note: model loading can take time; follow with 'rig llama logs'.${RESET}"
}

_llama_stop() {
    require_docker
    echo "Stopping llama.cpp..."
    _stop_llama_container
    echo -e "${GREEN}✓  llama.cpp stopped.${RESET}"
}

_llama_logs() {
    _follow_container_logs rig-llama
}

_llama_preset_show() {
    local name="${1:-$(get_active_preset_name llama)}" file
    [[ -n "${name}" ]] || { echo -e "${DIM}No active llama.cpp preset.${RESET}"; return 0; }
    file="$(_llama_preset_file "${name}")" || return 1
    [[ -f "${file}" ]] || { echo -e "${RED}Preset '${name}' not found.${RESET}"; return 1; }

    echo ""
    print_header "llama.cpp preset: ${name}"
    hr
    while IFS= read -r line; do
        [[ "${line}" =~ ^#! ]] && continue
        [[ "${line}" =~ ^# ]] && echo -e "  ${DIM}${line}${RESET}"
    done < "${file}"
    echo ""
    print_header "llama.cpp arguments"
    hr
    while IFS= read -r line; do
        [[ -z "${line// }" ]] && continue
        [[ "${line}" =~ ^[[:space:]]*# ]] && continue
        local trimmed="${line#"${line%%[! ]*}"}"
        if [[ "${line}" =~ LLAMA_ARGS ]] || [[ "${trimmed}" == ")" ]]; then
            echo -e "  ${DIM}${line}${RESET}"
        elif [[ "${trimmed}" =~ ^-- ]]; then
            local flag="${trimmed%% *}" val="${trimmed#"${trimmed%% *}"}"
            val="${val# }"
            echo -e "  ${YELLOW_SOFT}${flag}${RESET}${val:+ ${val}}"
        fi
    done < "${file}"
    echo ""
}

_llama_preset() {
    case "${1:-list}" in
        list) _llama_list ;;
        set)
            local name="${2:-}" file
            [[ -n "${name}" ]] || { echo -e "${RED}Preset name required.${RESET}"; return 1; }
            file="$(_llama_preset_file "${name}")" || return 1
            [[ -f "${file}" ]] || { echo -e "${RED}Preset '${name}' not found.${RESET}"; return 1; }
            set_active_preset llama "${file}"
            echo -e "${GREEN}✓  Active llama.cpp preset set to '${name}'${RESET}"
            ;;
        show)
            shift
            _llama_preset_show "$@"
            ;;
        --help|-h) _llama_help ;;
        *) echo -e "${RED}Unknown llama.cpp preset subcommand: ${1}${RESET}"; return 1 ;;
    esac
}
