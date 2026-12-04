# syntax=docker/dockerfile:1
# Basalt engine (Strata fork, sm_120) for Qwen4-35B-A3B NVFP4 serving.
# Pin a released/verified revision — Basalt is young and changes fast.
# The pinned commit is the "fixed build" the kaushikvira pack was benchmarked on.
ARG BASALT_COMMIT=4dbca9ceb6e9578f4a7b2d20bc2d9c5a25036694
FROM nvidia/cuda:13.4.3-devel-ubuntu24.04 AS build
ARG BASALT_COMMIT
ARG BUILD_JOBS=4
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates cmake git python3 python3-venv ninja-build \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
# Build needs no GPU: the engine compiles for sm_120 with no device present.
RUN git init && git remote add origin https://github.com/jesdga95/basalt.git \
    && git fetch --depth 1 origin "${BASALT_COMMIT}" \
    && git checkout --detach FETCH_HEAD \
    && test "$(git rev-parse HEAD)" = "${BASALT_COMMIT}" \
    && cmake -S . -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBASALT_MODELS=all \
    && cmake --build /build --parallel ${BUILD_JOBS} \
    && python3 -m venv /opt/basalt/.venv \
    && /opt/basalt/.venv/bin/pip install --no-cache-dir -r requirements.txt

FROM nvidia/cuda:13.4.3-runtime-ubuntu24.04
ARG BASALT_COMMIT
LABEL org.rig-stack.basalt.upstream="${BASALT_COMMIT}"
# The runtime base carries the CUDA runtime + cuBLAS the engine links.
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl python3 \
    && rm -rf /var/lib/apt/lists/*
# Release-tree layout the binaries expect: bin/, serve/, tools/, data/, .venv/
# under one root; HOME is pinned to /data so per-model cache lands on the mount.
COPY --from=build /src/bin              /opt/basalt/bin
COPY --from=build /src/serve            /opt/basalt/serve
COPY --from=build /src/tools            /opt/basalt/tools
COPY --from=build /src/data             /opt/basalt/data
COPY --from=build /opt/basalt/.venv     /opt/basalt/.venv
COPY --from=build /src/requirements.txt /opt/basalt/requirements.txt
COPY entrypoint.sh /usr/local/bin/rig-basalt-entrypoint
RUN chmod 0755 /usr/local/bin/rig-basalt-entrypoint
ENV HOME=/data \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/basalt/bin:${PATH}"
WORKDIR /workspace
EXPOSE 8080
STOPSIGNAL SIGTERM
# The compose service injects BASALT_* vars (from the active preset) into the
# environment; the entrypoint renders basalt_config.json from them and execs.
ENTRYPOINT ["/usr/local/bin/rig-basalt-entrypoint"]
