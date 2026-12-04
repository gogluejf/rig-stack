#!/usr/bin/env bash
# cli/lib/basalt.sh — rig basalt subcommand

cmd_basalt() {
    case "${1:-}" in
        --help|-h) _basalt_help ;;
        start) shift; _basalt_start "$@" ;;
        stop) _basalt_stop ;;
        logs) _basalt_logs ;;
        preset) shift; _basalt_preset "$@" ;;
        *) _basalt_start "$@" ;;
    esac
}

_basalt_help() {
    echo -e "\n${BOLD}rig basalt${RESET} — manage Basalt GGUF/NVFP4 serving"
    echo ""
    echo -e "${GREEN}Usage:${RESET}"
    echo "  rig basalt [start] [<preset>]"
    echo "  rig basalt stop"
    echo "  rig basalt logs"
    echo "  rig basalt preset list"
    echo "  rig basalt preset set <name>"
    echo "  rig basalt preset show [<name>]"
    echo ""
    echo -e "${GREEN}Example:${RESET}"
    echo "  rig basalt qwen4-35b-a3b"
}

_basalt_preset_file() {
    [[ "$1" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || { echo "Invalid preset name" >&2; return 1; }
    printf '%s/presets/basalt/%s.sh' "${RIG_ROOT}" "$1"
}

_basalt_source_metadata() {
    local file="$1"
    # shellcheck disable=SC1090
    source "${file}"
    [[ -n "${BASALT_ARTIFACT:-}" && -n "${BASALT_MODEL_ID:-}" ]] || {
        echo -e "${RED}Preset must define BASALT_ARTIFACT and BASALT_MODEL_ID: ${file}${RESET}" >&2
        return 1
    }
}

_basalt_require_gpu() {
    command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1 || {
        echo -e "${RED}Basalt GPU serving requires a working NVIDIA driver.${RESET}"; return 1;
    }
}

_basalt_list() {
    local active models_root="${MODELS_ROOT:-/models}" file
    active="$(get_active_preset_name basalt)"
    echo ""
    print_header "Basalt presets"
    hr 108
    printf "  ${BOLD}%-2s %-28s %-18s %-12s %s${RESET}\n" "" "PRESET" "MODEL" "CONTEXT" "ARTIFACT"
    hr 108
    for file in "${RIG_ROOT}/presets/basalt/"*.sh; do
        [[ -f "${file}" ]] || continue
        unset BASALT_MODEL_ID BASALT_ARTIFACT
        _basalt_source_metadata "${file}" || continue
        local name marker context host_artifact status
        name="$(basename "${file}" .sh)"
        marker=" "
        [[ "${name}" == "${active}" ]] && marker="${GREEN}✓${RESET}"
        context="$(awk -F'=' '/^BASALT_MAX_CONTEXT=/ {print $2; exit}' "${file}")"
        host_artifact="${models_root}${BASALT_ARTIFACT#/models}"
        status="${GREEN}installed${RESET}"
        [[ -f "${host_artifact}" ]] || { status="${RED}missing${RESET}"; marker="${RED}●${RESET}"; }
        printf "  %b %-28s %-18s %-12s %b\n" "${marker}" "${name}" "${BASALT_MODEL_ID}" "${context:--}" "${status}"
    done
    hr 108
    echo -e "  ${DIM}✓ = active  ${RED}●${RESET}${DIM} = exact artifact missing${RESET}"
    echo ""
}

_basalt_start() {
    local preset_name="${1:-}"
    [[ $# -le 1 ]] || { echo -e "${RED}Usage: rig basalt [start] [<preset>]${RESET}"; return 1; }
    if [[ -z "${preset_name}" ]]; then
        preset_name="$(get_active_preset_name basalt)"
        [[ -n "${preset_name}" ]] || {
            echo -e "${RED}No Basalt preset selected. Run: rig basalt preset list${RESET}"; return 1;
        }
        echo -e "${DIM}  Using active preset: ${preset_name}${RESET}"
    fi

    local preset_file
    preset_file="$(_basalt_preset_file "${preset_name}")" || return 1
    [[ -f "${preset_file}" ]] || {
        echo -e "${RED}Basalt preset '${preset_name}' not found.${RESET}"; return 1;
    }

    require_docker
    _basalt_require_gpu || return 1
    unset BASALT_MODEL_ID BASALT_ARTIFACT BASALT_ARTIFACT_SIZE BASALT_ARTIFACT_SHA256
    _basalt_source_metadata "${preset_file}" || return 1

    local host_artifact="${MODELS_ROOT:-/models}${BASALT_ARTIFACT#/models}"
    [[ -f "${host_artifact}" ]] || {
        echo -e "${RED}Basalt artifact not found: ${host_artifact}"
        echo "Install it with: bash install-qwen4-basalt.sh"
        return 1
    }
    if [[ -n "${BASALT_ARTIFACT_SIZE:-}" ]]; then
        local actual_size
        actual_size="$(stat -c '%s' "${host_artifact}")"
        [[ "${actual_size}" == "${BASALT_ARTIFACT_SIZE}" ]] || {
            echo -e "${RED}Artifact size mismatch: expected ${BASALT_ARTIFACT_SIZE}, found ${actual_size}.${RESET}"
            return 1
        }
    fi
    if [[ -n "${BASALT_ARTIFACT_SHA256:-}" ]]; then
        local actual_sha
        actual_sha="$(sha256sum "${host_artifact}" | awk '{print $1}')"
        [[ "${actual_sha}" == "${BASALT_ARTIFACT_SHA256}" ]] || {
            echo -e "${RED}Artifact checksum mismatch for ${host_artifact}.${RESET}"
            return 1
        }
    fi
    if ! docker image inspect rig-basalt:latest >/dev/null 2>&1; then
        echo -e "${CYAN}Building Basalt image for first use...${RESET}"
        echo -e "${DIM}This one-time CUDA build can take a while.${RESET}"
        rig_compose --profile basalt build basalt || return 1
    fi

    # Free the shared GPU and /inference route, same as vLLM/NInfer/llama do.
    _stop_vllm_containers
    _stop_ninfer_container
    _stop_llama_container
    set_active_preset basalt "${preset_file}"

    echo -e "${CYAN}Starting Basalt with preset '${preset_name}'...${RESET}"
    rig_compose --profile basalt up -d --force-recreate basalt || return 1
    set_loaded_preset basalt "${preset_file}"

    echo -e "${GREEN}✓  Basalt starting${RESET}"
    echo -e "  Explicit : $(_avail_proxy_base)/basalt/v1"
    echo -e "  Canonical: $(_avail_proxy_base)/inference/v1"
    echo -e "  Direct   : http://localhost:${BASALT_PORT:-8084}/v1"
    echo -e "  Model    : ${BASALT_MODEL_ID}"
    echo -e "  Preset   : ${preset_name}"
    echo -e "  Runtime  : GPU"
    echo -e "  Build    : gpu"
    echo -e "  Image    : rig-basalt:latest"
    echo -e "  Container: rig-basalt"

    _basalt_preset_show "${preset_name}"

    echo -e "  ${YELLOW}${BOLD}Note: model loading can take time; follow with 'rig basalt logs'.${RESET}"
}

_basalt_stop() {
    require_docker
    echo "Stopping Basalt..."
    _stop_basalt_container
    echo -e "${GREEN}✓  Basalt stopped.${RESET}"
}

_basalt_logs() {
    _follow_container_logs rig-basalt
}

_basalt_preset_show() {
    local name="${1:-$(get_active_preset_name basalt)}" file
    [[ -n "${name}" ]] || { echo -e "${DIM}No active Basalt preset.${RESET}"; return 0; }
    file="$(_basalt_preset_file "${name}")" || return 1
    [[ -f "${file}" ]] || { echo -e "${RED}Preset '${name}' not found.${RESET}"; return 1; }

    echo ""
    print_header "Basalt preset: ${name}"
    hr
    while IFS= read -r line; do
        [[ "${line}" =~ ^#! ]] && continue
        [[ "${line}" =~ ^# ]] && echo -e "  ${DIM}${line}${RESET}"
    done < "${file}"
    echo ""
    print_header "Basalt parameters"
    hr
    while IFS= read -r line; do
        [[ "${line}" =~ ^BASALT_[A-Z_]+= ]] && echo -e "  ${YELLOW_SOFT}${line}"
    done < "${file}"
    echo ""
}

_basalt_preset() {
    case "${1:-list}" in
        list) _basalt_list ;;
        set)
            local name="${2:-}" file
            [[ -n "${name}" ]] || { echo -e "${RED}Preset name required.${RESET}"; return 1; }
            file="$(_basalt_preset_file "${name}")" || return 1
            [[ -f "${file}" ]] || { echo -e "${RED}Preset '${name}' not found.${RESET}"; return 1; }
            set_active_preset basalt "${file}"
            echo -e "${GREEN}✓  Active Basalt preset set to '${name}'${RESET}"
            ;;
        show)
            shift
            _basalt_preset_show "$@"
            ;;
        --help|-h) _basalt_help ;;
        *) echo -e "${RED}Unknown Basalt preset subcommand: ${1}${RESET}"; return 1 ;;
    esac
}
