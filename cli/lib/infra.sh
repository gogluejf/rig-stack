# cli/lib/infra.sh — rig infra subcommand
#
# Manages infrastructure/support services (not AI workloads).
# AI workloads have their own dedicated commands.

cmd_infra() {
    local svc="${1:-}"
    case "${svc}" in
        --help|-h)
            echo -e "\n${BOLD}rig infra${RESET} — manage infrastructure services"
            echo ""
            echo -e "${GREEN}Usage:${RESET}"
            echo "  rig infra [status]                 show all infrastructure services"
            echo "  rig infra start <service|all>      start hf or traefik, or both"
            echo "  rig infra stop <service|all>       stop hf or traefik, or both"
            echo "  rig infra logs <service>           follow hf or traefik logs"
            echo ""
            ;;
        status|"") _infra_status ;;
        start|stop)
            shift
            local action="${1:-}"
            [[ -z "${action}" ]] && {
                echo -e "${RED}Service name required.${RESET}"
                echo "  Valid: hf traefik all"
                return 1
            }
            require_docker
            case "${action}" in
                hf)
                    if [[ "${1}" == "start" ]]; then
                        rig_compose --profile hf up -d hf && _infra_wait_ready rig-hf
                    else
                        rig_compose --profile hf stop hf
                    fi
                    ;;
                traefik)
                    if [[ "${1}" == "start" ]]; then rig_compose up -d traefik
                    else rig_compose stop traefik; fi
                    ;;
                all)
                    for service in hf traefik; do
                        if [[ "${1}" == "start" ]]; then _infra_start "${service}"
                        else _infra_stop "${service}"; fi
                    done
                    ;;
                *) echo -e "${RED}Unknown service: ${1}${RESET}"; return 1 ;;
            esac
            ;;
        logs)
            local container="${2:-}"
            case "${container}" in
                hf) container=rig-hf ;;
                traefik) container=rig-traefik ;;
                *) echo -e "${RED}Valid services: hf traefik${RESET}"; return 1 ;;
            esac
            _follow_container_logs "${container}"
            ;;
        *) echo -e "${RED}Unknown infra subcommand: ${svc}${RESET}"; return 1 ;;
    esac
}

_infra_indicator() {
    if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${1}$"; then
        echo -e "${GREEN}●${RESET}"
    else
        echo -e "${DIM}○${RESET}"
    fi
}

_infra_status() {
    require_docker
    echo ""
    print_header "Infrastructure Services"
    echo -e "  ${DIM}Routing and model downloads${RESET}"
    echo ""
    _infra_row "rig-traefik" "traefik" "Unified API gateway & reverse proxy" "rig-traefik"
    _infra_row "rig-hf" "hf" "HuggingFace model downloader" "rig-hf"
    echo ""
}

_infra_row() {
    local check="$1" name="$2" desc="$3" containers="$4"
    printf "  %s %-14s ${DIM}%-38s${RESET} %s\n" \
        "$(_infra_indicator "${check}")" "${name}" "${desc}" "${containers}"
}

_infra_start() {
    case "${1:-}" in
        hf) rig_compose --profile hf up -d hf && _infra_wait_ready rig-hf ;;
        traefik) rig_compose up -d traefik ;;
        *) echo -e "${RED}Unknown service: ${1:-}${RESET}"; return 1 ;;
    esac
}

_infra_stop() {
    case "${1:-}" in
        hf) rig_compose --profile hf stop hf ;;
        traefik) rig_compose stop traefik ;;
        *) echo -e "${RED}Unknown service: ${1:-}${RESET}"; return 1 ;;
    esac
}

_infra_wait_ready() {
    local container="${1}" attempts=0
    until docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${container}$"; do
        (( attempts++ ))
        if [[ ${attempts} -ge 30 ]]; then
            echo -e "${YELLOW}  ${container} not ready after 30s${RESET}"
            return
        fi
        sleep 1
    done
}

# Called transparently by install-model.sh / models list when rig-hf is needed.
infra_ensure_hf() {
    if ! container_running rig-hf; then
        echo -e "${CYAN}Starting rig-hf...${RESET}"
        rig_compose --profile hf up -d hf
        _infra_wait_ready rig-hf
        sleep 3
    fi
}

# Backward-compatible alias for old internal name.
service_ensure_hf() {
    infra_ensure_hf "$@"
}

