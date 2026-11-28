# llama.cpp / Bonsai

`rig llama` serves GGUF models using the PrismML llama.cpp fork, pinned to
`f70247610e588c7f843349f769c9a6fe7f683695` (release `prism-b12232-f702476`).
The CUDA 12.8.1 build targets RTX 5090 (`120`, normalized by upstream to `120a`).
Bonsai PTQ1_0 requires this fork; do not substitute an arbitrary stock image.

## Install and run

```bash
rig models install prism-ml/Ternary-Bonsai-2.5-27B-GGUF --file Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf
rig models install prism-ml/Ternary-Bonsai-2.5-27B-GGUF --file Ternary-Bonsai-2.5-27B-mmproj-Q8_0.gguf

rig llama bonsai-2.5-27b
rig status --llama
rig test prompt --llama
rig benchmark llama --type completion
```

Both files are included in `rig models init --minimal` (and `--all`).
They use the existing HF downloader/store under `$MODELS_ROOT/hf`, so model
list/show/remove work without a new storage type. The local, Git-ignored
`install-bonsai-2.5-27b.sh` downloads both files, verifies their checksums,
builds the image, and selects the preset without starting or stopping inference.

- Service/profile: `llama`; image/container: `rig-llama`.
- Explicit OpenAI API: `https://localhost/llama/v1`.
- Shared primary API: `https://localhost/inference/v1`.
- Direct localhost-only API: `http://localhost:8082/v1` (`LLAMA_PORT`).
- Health: `/health`; metrics: `/metrics`; logs: `rig llama logs`.
- Presets: `rig llama preset list`, `set <name>`, `show [<name>]`.
- Stop: `rig llama stop`. First start builds a missing image automatically.

## Memory and coexistence

The default preset allocates **65,536 tokens, one request slot**, F16 KV,
full GPU layer offload, and MTP with three draft tokens. The Q8 vision
projector runs on CPU to preserve VRAM. Weight size is not total runtime memory.
64K includes input and generated output, not 64K input plus unlimited output.

ComfyUI is not stopped by `rig llama`. Whether both fit depends on its workflow
and loaded models; check `rig status` and `nvidia-smi`. No hard GPU memory
partition is imposed. For large diffusion workflows use `rig comfy --cpu`,
unload their models, or stop llama. Concurrent GPU workflow validation is
required before assuming a particular workload will fit.

Llama refuses to start while vLLM or NInfer is running, avoiding silently
interrupting an active AI session. Stop the old backend explicitly first.
Starting vLLM/NInfer through the CLI stops llama after their preflight.
Direct Compose bypasses this policy: do not run multiple primary servers behind
`/inference` unless you intend requests to be load-balanced across them.

After deploying routing changes, verify `/llama/v1/models`; if Traefik retains
old config after a bind-mounted file replacement, restart `rig-traefik`.
No container rebuild is needed when editing a preset (restart llama instead).

## Sources

- https://huggingface.co/prism-ml/Ternary-Bonsai-2.5-27B-GGUF
- https://github.com/PrismML-Eng/Bonsai-demo
- https://github.com/PrismML-Eng/llama.cpp/releases/tag/prism-b12232-f702476

Use upstream's recommended thinking sampling (temperature 1, top-p .95,
top-k 20, min-p 0). Reasoning defaults to xhigh; medium is supported for shorter
responses. Performance claims from upstream are not local measurements.
