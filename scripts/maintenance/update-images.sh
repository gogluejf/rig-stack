#!/usr/bin/env bash
# scripts/maintenance/update-images.sh
#
# What it does: Pulls latest versions of upstream runtime images and
#               refreshes local GPU/cpu images.
#
# Defaults:
#   - Pull upstream images
#   - Rebuild GPU images (prompted per-image unless --force)
#
# Optional flags:
#   --rebuild-cpu    Also rebuild comfyui-cpu
#   --force          Rebuild local images without prompts
#   --help           Show usage
#
# What it expects: Docker running, nvidia-smi working.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="${SCRIPT_DIR}/../.."

GREEN='\033[0;32m'; CYAN='\033[0;36m'; RESET='\033[0m'

REBUILD_CPU=false
FORCE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --rebuild-cpu)
            REBUILD_CPU=true
            shift
            ;;
        --force)
            FORCE=true
            shift
            ;;
        --help|-h)
            echo "Usage: bash scripts/maintenance/update-images.sh [--rebuild-cpu] [--force]"
            exit 0
            ;;
        *)
            echo "Unknown argument: $1"
            echo "Usage: bash scripts/maintenance/update-images.sh [--rebuild-cpu] [--force]"
            exit 1
            ;;
    esac
done

echo -e "${CYAN}Pulling upstream images...${RESET}"
docker pull ollama/ollama:latest
docker pull qdrant/qdrant:latest
docker pull langfuse/langfuse:latest
docker pull postgres:16-alpine
docker pull traefik:v3.1
docker pull python:3.12-slim

echo -e "\n${CYAN}Rebuilding GPU images (Blackwell/sm_120)...${RESET}"
if $FORCE; then
    bash "${ROOT_DIR}/scripts/setup/04-build-gpu-images.sh" --force
else
    bash "${ROOT_DIR}/scripts/setup/04-build-gpu-images.sh"
fi

if $REBUILD_CPU; then
    echo -e "\n${CYAN}Rebuilding CPU local image...${RESET}"
    docker compose --file "${ROOT_DIR}/compose.yaml" --env-file "${ROOT_DIR}/.env" \
        build --pull comfyui-cpu
fi

echo -e "\n${GREEN}All images updated.${RESET}"
echo "Restart running services: docker compose restart"
