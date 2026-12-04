#compdef rig
# Zsh completion for the rig CLI
# Install: sudo cp rig.zsh /usr/local/share/zsh/site-functions/_rig
# Then run: autoload -Uz compinit && compinit

# ── Helpers ───────────────────────────────────────────────────────────────────

_rig_root() {
    local bin
    bin="$(command -v rig 2>/dev/null)" || return 1
    echo "$(dirname "$(dirname "$(readlink -f "${bin}")")")"
}

_rig_preset_items() {
    # _rig_preset_items <service>
    # Emits "name:description" pairs; marks the active preset.
    local root service="$1"
    root="$(_rig_root)" || return
    local active_name=""
    local link="${root}/.preset.active.${service}"
    [[ -L "${link}" ]] && active_name="$(basename "$(readlink "${link}")" .sh)"

    local f name desc
    local -a items=()
    for f in "${root}/presets/${service}/"*.sh; do
        [[ -f "${f}" ]] || continue
        name="$(basename "${f}" .sh)"
        desc="$(grep -m1 '^# Use:' "${f}" 2>/dev/null | sed 's/^# Use: *//')"
        [[ "${name}" == "${active_name}" ]] && desc="(active) ${desc}"
        items+=("${name}:${desc}")
    done
    printf '%s\n' "${items[@]}"
}

_rig_complete_presets() {
    # _rig_complete_presets <service>  — call from within a completion function
    local service="$1"
    local -a items=()
    local line
    while IFS= read -r line; do
        [[ -n "${line}" ]] && items+=("${line}")
    done < <(_rig_preset_items "${service}")
    _describe "preset" items
}

# ── Top-level commands ────────────────────────────────────────────────────────

_rig_commands() {
    local -a cmds=(
        'serve:Start vLLM inference server'
        'ninfer:Manage RTX 5090 NInfer serving'
        'llama:Manage llama.cpp GGUF serving'
        'basalt:Manage Basalt Qwen4 NVFP4 serving'
        'comfy:Manage ComfyUI image generation'
        'ollama:Manage Ollama (local models)'
        'rag:Manage RAG API and Qdrant'
        'models:Install and manage models'
        'infra:Manage infrastructure services (hf, qdrant, langfuse, traefik)'
        'status:Show active services and models'
        'stats:Show GPU stats and container metrics'
        'benchmark:Run benchmark matrix and view logs'
        'test:Run quick test calls against OpenAI-compatible services'
    )
    _describe 'command' cmds
}

_rig_test() {
    local subcmd="${words[2]:-}"
    if (( CURRENT == 2 )); then
        _values 'test' \
            'chat[Interactive chat loop]' \
            'prompt[Single non-streaming prompt]' \
            'chunk[Stream raw JSONL chunks]' \
            'vision[Vision inference test]' \
            '--help[Show help]'
        return
    fi

    local -a flags=(
        '--vllm[Target vLLM]'
        '--ninfer[Target NInfer]'
        '--llama[Target llama.cpp]'
        '--ollama[Target Ollama]'
        '--rag[Target RAG]'
        '--thinking[Enable model thinking]'
        '--help[Show help]'
    )
    if [[ "${subcmd}" == "vision" ]]; then
        _arguments -s '1:image path:_files' "${flags[@]}"
    else
        _arguments -s "${flags[@]}"
    fi
}

_rig_benchmark() {
    # Live service list — only running, benchmark-compatible services.
    local raw_services avail_services=()
    raw_services="$(rig benchmark _service_avail 2>/dev/null)"
    while IFS= read -r svc; do
        [[ -n "${svc}" ]] && avail_services+=("${svc}")
    done <<< "${raw_services}"

    # Find the service argument: first non-flag, non-"logs" word after 'benchmark'.
    local service_arg=""
    local w
    for (( w=2; w<CURRENT; w++ )); do
        local ww="${words[w]}"
        if [[ "${ww}" != --* && "${ww}" != "logs" && -z "${service_arg}" ]]; then
            service_arg="${ww}"
        fi
    done

    if (( CURRENT == 2 )); then
        _describe 'running service' avail_services
        _values 'benchmark keyword/flags' \
            'logs[View benchmark JSONL logs]' \
            '--model[Explicit model name]' \
            '--type[Filter benchmark tests by type]' \
            '--test[Run a single named test]' \
            '--log[Enable/disable logging]' \
            '--help[Show help]'
        return
    fi

    case "${words[CURRENT-1]}" in
        --type)
            _values 'test type' completion vision
            return
            ;;
        --log)
            _values 'logging' on off
            return
            ;;
        --model)
            local raw model_names=()
            if [[ -n "${service_arg}" ]]; then
                # Scope to models loaded by the selected service.
                raw=$(rig benchmark _models "${service_arg}" 2>/dev/null)
            else
                raw=$(rig models _names 2>/dev/null)
            fi
            while IFS= read -r name; do
                [[ -n "${name}" ]] && model_names+=("${name}")
            done <<< "${raw}"
            _describe 'model' model_names
            return
            ;;
        --test)
            local raw test_names=()
            raw=$(rig benchmark _tests 2>/dev/null)
            while IFS= read -r name; do
                [[ -n "${name}" ]] && test_names+=("${name}")
            done <<< "${raw}"
            _describe 'test' test_names
            return
            ;;
    esac

    if [[ "${words[2]}" == "logs" ]]; then
        if [[ "${words[CURRENT-1]}" == "--service" ]]; then
            _values 'service' vllm ninfer llama basalt ollama rag
        else
            _values 'logs flags' '--service[Filter log by service name]'
        fi
        return
    fi

    _values 'benchmark flags' \
        '--model[Explicit model name]' \
        '--type[Filter benchmark tests by type]:type:(completion vision)' \
        '--test[Run a single named test]' \
        '--log[Enable/disable logging]:mode:(on off)' \
        '--help[Show help]'
}

# ── Per-command completions ───────────────────────────────────────────────────

_rig_serve() {
    # rig serve [<preset>|stop|preset] [--help]
    local -a subcmds=(
        'stop:Stop vLLM container'
        'logs:Follow logs for the running vLLM container'
        'preset:Manage active preset'
    )
    local -a opts=(
        '--help[Show help]'
    )
    _arguments -C \
        "${opts[@]}" \
        '1: :->arg1' \
        '*:: :->args'

    case "${state}" in
    arg1)
        _describe 'subcommand' subcmds
        _rig_complete_presets vllm
        ;;
    args)
        if [[ "${words[1]}" == "preset" ]]; then
            local -a preset_subcmds=(
                'list:List available presets'
                'set:Set active preset (used on next start)'
                'show:Show active preset config'
            )
            case "${#words[@]}" in
            2)
                _describe 'preset subcommand' preset_subcmds
                ;;
            3)
                if [[ "${words[2]}" == "set" || "${words[2]}" == "show" ]]; then
                    _rig_complete_presets vllm
                fi
                ;;
            esac
        fi
        ;;
    esac
}

_rig_ninfer() {
    local -a subcmds=(
        'start:Start NInfer with a preset'
        'stop:Stop NInfer'
        'logs:Follow NInfer logs'
        'preset:Manage NInfer presets'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->arg1' \
        '*:: :->args'
    case "${state}" in
    arg1)
        _describe 'subcommand' subcmds
        _rig_complete_presets ninfer
        ;;
    args)
        if [[ "${words[1]}" == "start" ]]; then
            _rig_complete_presets ninfer
        elif [[ "${words[1]}" == "preset" ]]; then
            local -a preset_subcmds=('list:List presets' 'set:Set active preset' 'show:Show preset')
            if (( CURRENT == 3 )); then
                _describe 'preset subcommand' preset_subcmds
            elif [[ "${words[2]}" == "set" || "${words[2]}" == "show" ]]; then
                _rig_complete_presets ninfer
            fi
        fi
        ;;
    esac
}

_rig_llama() {
    local -a subcmds=(
        'start:Start llama.cpp with a preset'
        'stop:Stop llama.cpp'
        'logs:Follow llama.cpp logs'
        'preset:Manage llama.cpp presets'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->arg1' \
        '*:: :->args'
    case "${state}" in
    arg1)
        _describe 'subcommand' subcmds
        _rig_complete_presets llama
        ;;
    args)
        if [[ "${words[1]}" == "start" ]]; then
            _rig_complete_presets llama
        elif [[ "${words[1]}" == "preset" ]]; then
            local -a preset_subcmds=('list:List presets' 'set:Set active preset' 'show:Show preset')
            if (( CURRENT == 3 )); then
                _describe 'preset subcommand' preset_subcmds
            elif [[ "${words[2]}" == "set" || "${words[2]}" == "show" ]]; then
                _rig_complete_presets llama
            fi
        fi
        ;;
    esac
}

_rig_basalt() {
    local -a subcmds=(
        'start:Start Basalt with a preset'
        'stop:Stop Basalt'
        'logs:Follow Basalt logs'
        'preset:Manage Basalt presets'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->arg1' \
        '*:: :->args'
    case "${state}" in
    arg1)
        _describe 'subcommand' subcmds
        _rig_complete_presets basalt
        ;;
    args)
        if [[ "${words[1]}" == "start" ]]; then
            _rig_complete_presets basalt
        elif [[ "${words[1]}" == "preset" ]]; then
            local -a preset_subcmds=('list:List presets' 'set:Set active preset' 'show:Show preset')
            if (( CURRENT == 3 )); then
                _describe 'preset subcommand' preset_subcmds
            elif [[ "${words[2]}" == "set" || "${words[2]}" == "show" ]]; then
                _rig_complete_presets basalt
            fi
        fi
        ;;
    esac
}

_rig_comfy() {
    # rig comfy start [--cpu] [--reserved-vram <GB>] [--reserved-current-use] | stop | list | workflows
    local -a subcmds=(
        'start:Start ComfyUI'
        'stop:Stop ComfyUI container'
        'logs:Follow logs for the running ComfyUI container'
        'list:List installed ComfyUI models'
        'workflows:List saved workflow JSON files'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->subcmd' \
        '*:: :->args'

    case "${state}" in
    subcmd)
        _describe 'subcommand' subcmds
        ;;
    args)
        if [[ "${words[1]}" == "start" || "${words[1]}" == "--cpu" || "${words[1]}" == "--reserved-vram" || "${words[1]}" == "--reserved-current-use" ]]; then
            _arguments \
                '--cpu[Use CPU-only container]' \
                '--reserved-vram[Reserve N GB VRAM for ComfyUI]:GB:' \
                '--reserved-current-use[Auto-reserve current GPU usage + 200 MB headroom]'
        fi
        ;;
    esac
}

_rig_ollama() {
    # rig ollama start [--gpu] | stop | list
    local -a subcmds=(
        'start:Start Ollama server'
        'stop:Stop Ollama container'
        'logs:Follow Ollama logs'
        'list:List installed Ollama models'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->subcmd' \
        '*:: :->args'

    case "${state}" in
    subcmd)
        _describe 'subcommand' subcmds
        ;;
    args)
        if [[ "${words[1]}" == "start" ]]; then
            _arguments '--gpu[Enable GPU/NVIDIA runtime]'
        fi
        ;;
    esac
}

_rig_rag() {
    local -a subcmds=(
        'start:Start RAG API + Qdrant'
        'stop:Stop RAG API + Qdrant'
        'logs:Follow RAG API logs'
        'status:Show RAG API health'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->subcmd'

    case "${state}" in
    subcmd) _describe 'subcommand' subcmds ;;
    esac
}

_rig_models_cmd() {
    # rig models [list] | init <mode> | install <src> [--file] [--type] | show <source> | remove <source>
    local -a subcmds=(
        'list:List installed models (HF, Ollama, ComfyUI) — supports --type and --subdir'
        'init:Install a curated model bundle'
        'install:Install a single model from HuggingFace, Ollama, or ComfyUI'
        'show:Show files and size for a model'
        'remove:Delete a model from disk or Ollama'
        'scan:Scan all HF models for malicious code'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->subcmd' \
        '*:: :->args'

    case "${state}" in
    subcmd)
        _describe 'subcommand' subcmds
        ;;
    args)
        case "${words[1]}" in
        init)
            local -a modes=(
                '--minimal:Core LLMs + essential Ollama models'
                '--all:All HF and Ollama models'
            )
            _describe 'mode' modes
            ;;
        list)
            local _type_is_comfy=false
            local i
            for ((i=1; i<${#words[@]}; i++)); do
                [[ "${words[i]}" == "--type" && "${words[i+1]:-}" == "comfy" ]] && _type_is_comfy=true
            done
            if [[ "${_type_is_comfy}" == true ]]; then
                _arguments \
                    '--type[Filter by backend type]:type:(hf ollama comfy)' \
                    '--subdir[Filter ComfyUI models by subdirectory]:subdir:(checkpoints diffusion_models loras vae clip clip_vision controlnet upscale_models embeddings hypernetworks style_models unet)'
            else
                _arguments '--type[Filter by backend type]:type:(hf ollama comfy)'
            fi
            ;;
        install)
            local _type_is_comfy=false
            local i
            for ((i=1; i<${#words[@]}; i++)); do
                [[ "${words[i]}" == "--type" && "${words[i+1]:-}" == "comfy" ]] && _type_is_comfy=true
            done
            if [[ "${_type_is_comfy}" == true ]]; then
                _arguments \
                    '--file[Filename to download from the HuggingFace repo]:filename:' \
                    '--type[Force model type]:type:(hf ollama comfy)' \
                    '--subdir[ComfyUI model subdirectory]:subdir:(checkpoints diffusion_models loras vae clip clip_vision controlnet upscale_models embeddings hypernetworks style_models unet)'
            else
                _arguments \
                    '--file[Filename to download from the HuggingFace repo]:filename:' \
                    '--type[Force model type]:type:(hf ollama comfy)'
            fi
            ;;
        show|remove)
            local type_val=""
            for ((i=1; i<${#words[@]}; i++)); do
                [[ "${words[i]}" == "--type" ]] && type_val="${words[i+1]:-}"
            done
            local raw model_names=()
            raw=$(rig models _names ${type_val:+--type "${type_val}"} 2>/dev/null)
            while IFS= read -r name; do
                [[ -n "${name}" ]] && model_names+=("${name}")
            done <<< "${raw}"
            _arguments -C \
                '--type[Backend type]:type:(hf ollama comfy)' \
                '*: :->model'
            [[ "${state}" == "model" ]] && _describe 'installed model' model_names
            ;;
        esac
        ;;
    esac
}

_rig_infra() {
    # rig infra status | start <svc> | stop <svc>
    local -a subcmds=(
        'status:Show all infrastructure services (running / stopped)'
        'start:Start an infrastructure service'
        'stop:Stop an infrastructure service'
        'logs:Follow one infrastructure container'
    )
    local -a services=(
        'hf:HuggingFace downloader (rig-hf)'
        'qdrant:Vector database (rig-qdrant)'
        'langfuse:LLM observability (rig-langfuse + rig-postgres)'
        'traefik:Unified gateway (rig-traefik)'
        'all:All of the above'
    )
    _arguments -C \
        '--help[Show help]' \
        '1: :->subcmd' \
        '*:: :->args'

    case "${state}" in
    subcmd)
        _describe 'subcommand' subcmds
        ;;
    args)
        case "${words[1]}" in
        start|stop)
            _describe 'service' services
            ;;
        logs)
            local -a log_services=(
                'hf:HuggingFace downloader'
                'qdrant:Vector database'
                'langfuse:Observability application'
                'postgres:Langfuse database'
                'traefik:Unified gateway'
            )
            _describe 'service' log_services
            ;;
        esac
        ;;
    esac
}

# ── Entry point ───────────────────────────────────────────────────────────────

_rig() {
    local context state line
    typeset -A opt_args

    _arguments -C \
        '--help[Show help]' \
        '1: :_rig_commands' \
        '*:: :->subcmd'

    case "${state}" in
    subcmd)
        case "${words[1]}" in
        serve)   _rig_serve ;;
        ninfer)  _rig_ninfer ;;
        llama)   _rig_llama ;;
        basalt)  _rig_basalt ;;
        comfy)   _rig_comfy ;;
        ollama)  _rig_ollama ;;
        rag)     _rig_rag ;;
        models)  _rig_models_cmd ;;
        infra)   _rig_infra ;;
        benchmark) _rig_benchmark ;;
        test)    _rig_test ;;
        status)
            _arguments '--vllm[Detailed vLLM view]' '--ninfer[Detailed NInfer view]' '--llama[Detailed llama.cpp view]' '--ollama[Detailed Ollama view]' '--comfy[Detailed ComfyUI view]' '--rag[Detailed RAG view]' '--help[Show help]'
            ;;
        stats) ;;

        esac
        ;;
    esac
}

_rig "$@"
