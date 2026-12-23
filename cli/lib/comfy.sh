#!/usr/bin/env bash
# cli/lib/comfy.sh — rig comfy subcommand

cmd_comfy() {
    case "${1:-}" in
        --help|-h)
            echo -e "\n${BOLD}rig comfy${RESET} — manage ComfyUI"
            echo ""
            echo -e "${GREEN}Usage:${RESET}"
            echo -e "  rig comfy ${BOLD}[start]${RESET} ${YELLOW_SOFT}[--cpu]${RESET} ${YELLOW_SOFT}[--reserved-vram <GB>]${RESET} ${YELLOW_SOFT}[--reserved-current-use]${RESET}"
            echo -e "                              ${DIM}start ComfyUI (default: GPU)${RESET}"
            echo -e "    ${YELLOW_SOFT}--cpu${RESET}                            ${DIM}use CPU mode${RESET}"
            echo -e "    ${YELLOW_SOFT}--reserved-vram <GB>${RESET}         ${DIM}leave N GB VRAM for other applications${RESET}"
            echo -e "    ${YELLOW_SOFT}--reserved-current-use${RESET}       ${DIM}auto-reserve current GPU usage + 200 MB headroom${RESET}"
            echo ""
            echo -e "  rig comfy ${BOLD}stop${RESET}                     ${DIM}stop ComfyUI${RESET}"
            echo -e "  rig comfy ${BOLD}logs${RESET}                     ${DIM}follow logs for the running ComfyUI container${RESET}"
            echo ""
            echo -e "  rig comfy ${BOLD}list${RESET}                     ${DIM}list installed ComfyUI models${RESET}"
            echo ""
            echo -e "  rig comfy ${BOLD}workflows${RESET}                ${DIM}list saved workflow files${RESET}"
            echo ""
            echo -e "${GREEN}Examples:${RESET}"
            echo "  rig comfy"
            echo -e "  rig comfy ${YELLOW_SOFT}--cpu${RESET}"
            echo -e "  rig comfy start ${YELLOW_SOFT}--reserved-vram 12.6${RESET}"
            echo -e "  rig comfy start ${YELLOW_SOFT}--reserved-current-use${RESET}"
            echo "  rig comfy list"
            echo "  rig comfy workflows"
            echo ""
            ;;
        start)
            shift
            _comfy_start "$@"
            ;;
        stop)
            _comfy_stop
            ;;
        logs)
            _comfy_logs
            ;;
        list)
            _comfy_list
            ;;
        workflows)
            _comfy_workflows
            ;;
        --cpu|--reserved-vram|--reserved-current-use|"")
            _comfy_start "$@"
            ;;
        *)
            echo -e "${RED}Unknown comfy subcommand: ${1}${RESET}"
            echo "Run 'rig comfy --help' for usage."
            exit 1
            ;;
    esac
}

_comfy_start() {
    local cpu=false
    local reserve_vram=""
    local arg prev=""

    for arg in "$@"; do
        if [[ "${prev}" == "--reserved-vram" ]]; then
            reserve_vram="${arg}"
            prev=""
            continue
        fi
        case "${arg}" in
            --cpu)
                cpu=true
                ;;
            --reserved-vram)
                # value comes next
                ;;
            --reserved-current-use)
                local used_mb
                used_mb=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits 2>/dev/null | head -1)
                if [[ -z "${used_mb}" ]]; then
                    echo -e "${RED}Could not read GPU memory usage. Is nvidia-smi available?${RESET}"
                    exit 1
                fi
                reserve_vram=$(( (used_mb + 200) / 1024 ))
                echo -e "${DIM}Auto-reserving ${reserve_vram} GB (current usage: ${used_mb} MB + 200 MB)${RESET}"
                ;;
            *)
                echo -e "${RED}Unknown flag for 'rig comfy start': ${arg}${RESET}"
                echo "Usage: rig comfy start [--cpu] [--reserved-vram <GB>] [--reserved-current-use]"
                exit 1
                ;;
        esac
        prev="${arg}"
    done

    if [[ "${prev}" == "--reserved-vram" ]]; then
        echo "Missing value for --reserved-vram (expected non-negative GB)." >&2
        return 1
    fi
    if [[ -n "${reserve_vram}" && ! "${reserve_vram}" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
        echo "Invalid --reserved-vram: expected non-negative GB." >&2
        return 1
    fi

    require_docker

    local profile="comfyui"
    local runtime_label="GPU"
    local other_services=()
    local service

    if $cpu; then
        profile="comfyui-cpu"
        runtime_label="CPU"
    fi

    for service in comfyui comfyui-cpu; do
        [[ "${service}" == "${profile}" ]] && continue
        if container_running "rig-${service}"; then
            other_services+=("${service}")
        fi
    done

    if [[ ${#other_services[@]} -gt 0 ]]; then
        echo -e "${DIM}Stopping other ComfyUI variants: ${other_services[*]}${RESET}"
        rig_compose --profile comfyui --profile comfyui-cpu stop "${other_services[@]}" 2>/dev/null || true
    fi

    # Build a missing local image before switching.
    if ! docker image inspect "rig-${profile}:latest" >/dev/null 2>&1; then
        echo -e "${CYAN}Building ${profile} image for first use...${RESET}"
        rig_compose --profile "${profile}" build "${profile}"
    fi

    echo -e "${CYAN}Starting ${profile}...${RESET}"
    if [[ -n "${reserve_vram}" ]]; then
        COMFY_RESERVE_VRAM="${reserve_vram}" rig_compose --profile "${profile}" up -d "${profile}"
        echo -e "  VRAM reserve: ${reserve_vram} GB"
    else
        rig_compose --profile "${profile}" up -d "${profile}"
    fi
    echo -e "${GREEN}✓  ComfyUI running${RESET}"
    echo -e "  Endpoint : $(_avail_proxy_base)/comfy"
    echo -e "  Runtime  : ${runtime_label}"
    echo -e "  Container: rig-${profile}"
}

_comfy_stop() {
    require_docker
    echo "Stopping ComfyUI..."
    rig_compose --profile comfyui --profile comfyui-cpu stop comfyui comfyui-cpu 2>/dev/null || true
    echo -e "${GREEN}✓  ComfyUI stopped.${RESET}"
}

_comfy_logs() {
    local container
    container="$(_container_running comfyui 2>/dev/null || true)"
    [[ -n "${container}" ]] || {
        echo -e "${RED}No ComfyUI container is running. Start it first with: rig comfy${RESET}"
        return 1
    }
    _follow_container_logs "${container}"
}

_comfy_list() {
    local container
    container=$(docker ps --format '{{.Names}}' 2>/dev/null | grep -m1 '^rig-comfyui' || true)
    if [[ -z "${container}" ]]; then
        echo -e "${RED}ComfyUI is not running.${RESET}"
        echo -e "  Start it first: rig comfy start"
        exit 1
    fi
    docker exec "${container}" comfy model list
}

_comfy_workflows() {
    echo -e "${DIM}Workflows not implemented yet.${RESET}"
    return 0

    local scaffold_dir="${RIG_ROOT}/workflows/comfyui"
    local data_dir="${DATA_ROOT:-/data}/workflows/comfyui"

    print_header "ComfyUI workflows"
    hr

    # ── Scaffolds (repo — always available) ───────────────────────────────────
    echo -e "  ${BOLD}Scaffolds${RESET}  ${DIM}(docs + setup — ${scaffold_dir})${RESET}"
    for d in "${scaffold_dir}"/*/; do
        [[ -d "${d}" ]] || continue
        local name
        name=$(basename "${d}")
        printf "  %-30s %s\n" "${name}" "rig comfy start [--cpu]"
    done

    # ── Saved JSONs (data dir — user exports from ComfyUI) ────────────────────
    echo ""
    echo -e "  ${BOLD}Saved workflows${RESET}  ${DIM}(ComfyUI exports — ${data_dir})${RESET}"
    local found_json=false
    for f in "${data_dir}"/*.json "${data_dir}"/*.yaml; do
        [[ -f "${f}" ]] || continue
        printf "  %-40s %s\n" "$(basename "${f}")" "$(du -sh "${f}" 2>/dev/null | cut -f1)"
        found_json=true
    done
    $found_json || echo -e "  ${DIM}None yet — export workflows from ComfyUI UI and save here.${RESET}"

    hr
    echo -e "  ${DIM}Read setup: cat ${scaffold_dir}/<workflow>/README.md${RESET}"
}
