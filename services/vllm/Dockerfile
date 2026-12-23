# rig-stack vLLM — official RTX 5090 Muse recipe stack.
# Image digest pins the recipe used by willyb23/Muse-Glimmer-1.5-30B-RTX-5090-vLLM.
# Apply both recipe patches (0001: Muse Glimmer PR #75696, 0002: JSON schema fix).
# Also wire Muse's input embeddings to its existing NVFP4 embedding loader.
# The shared rig-vllm tag is also used by other model presets; validate them
# after switching bases. No custom CUDA/PyTorch compilation is performed here.
FROM vllm/vllm-openai@sha256:1e677792c92d1d34b53a2c26da904c039db035924cb5e36e41a158128c0f2c46

USER root
ENV PIP_BREAK_SYSTEM_PACKAGES=1
ENV PIP_ROOT_USER_ACTION=ignore
ENV HF_HOME=/root/.cache/huggingface
COPY patches /tmp/patches
RUN set -eux; \
    python3 -m pip install --no-cache-dir 'patch>=1.0'; \
    site="$(python3 -c 'import importlib.util; s=importlib.util.find_spec("vllm").submodule_search_locations[0]; print(s[:s.rfind("/vllm")])')"; \
    cd "$site"; \
    for patch in /tmp/patches/*.patch; do \
        patch -p1 --fuzz=0 --no-backup-if-mismatch < "$patch"; \
    done; \
    python3 /tmp/patches/wire_muse_embedding.py; \
    python3 -m compileall -q \
        vllm/model_executor/models/muse_glimmer.py \
        vllm/reasoning/muse_glimmer_reasoning_parser.py \
        vllm/v1/structured_output/__init__.py; \
    rm -rf /tmp/patches; \
    python3 -m pip check > /tmp/rig-vllm-dependencies.txt 2>&1 || \
        echo 'WARNING: upstream image has pip dependency warnings; see /tmp/rig-vllm-dependencies.txt'; \
    cat /tmp/rig-vllm-dependencies.txt

COPY entrypoint.sh /usr/local/bin/entrypoint-vllm.sh
RUN chmod +x /usr/local/bin/entrypoint-vllm.sh
USER vllm
ENTRYPOINT ["/usr/local/bin/entrypoint-vllm.sh"]
