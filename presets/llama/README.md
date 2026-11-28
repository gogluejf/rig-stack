# llama.cpp presets

Trusted shell files define `LLAMA_MODEL_ID`, `LLAMA_MODEL`, optional
`LLAMA_MMPROJ`, and a `LLAMA_ARGS` array of llama-server arguments (without
the executable). Container model paths start with `/models/` and map to
`MODELS_ROOT` on the host.

`bonsai-2.5-27b` is the 64K, single-slot PTQ1_0 MTP preset with CPU vision.
Copy it to add another GGUF model; remove projector/drafting flags if that
model does not support them. Select with `rig llama preset set <name>`;
`rig llama [<name>]` starts it. See `services/llama/README.md` for installation,
compatibility and GPU-sharing limits.
