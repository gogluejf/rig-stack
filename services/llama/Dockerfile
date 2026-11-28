# syntax=docker/dockerfile:1
# PrismML fork is required for Bonsai PTQ1_0; pin a released revision.
ARG LLAMA_COMMIT=f70247610e588c7f843349f769c9a6fe7f683695
FROM nvidia/cuda:12.8.1-devel-ubuntu24.04 AS build
ARG LLAMA_COMMIT
ARG CUDA_ARCHITECTURES=120
ARG BUILD_JOBS=4
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates cmake g++ git ninja-build libssl-dev \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
RUN git init && git remote add origin https://github.com/PrismML-Eng/llama.cpp.git \
    && git fetch --depth 1 origin "${LLAMA_COMMIT}" \
    && git checkout --detach FETCH_HEAD \
    && test "$(git rev-parse HEAD)" = "${LLAMA_COMMIT}"
# Docker builds have no host driver. Expose the toolkit stub under its SONAME
# for transitive link resolution only; never copy this stub into the runtime.
RUN mkdir -p /cuda-link-stubs \
    && ln -s /usr/local/cuda/lib64/stubs/libcuda.so /cuda-link-stubs/libcuda.so.1 \
    && cmake -S . -B /build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA=ON -DGGML_NATIVE=OFF \
    -DCMAKE_CUDA_ARCHITECTURES=${CUDA_ARCHITECTURES} \
    -DGGML_CUDA_CCCL_VERSION=v3.4.3 \
    -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath-link,/cuda-link-stubs" \
    -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath-link,/cuda-link-stubs" \
    -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_EXAMPLES=OFF \
    -DLLAMA_BUILD_SERVER=ON -DLLAMA_BUILD_UI=OFF -DLLAMA_USE_PREBUILT_UI=OFF \
    && cmake --build /build --parallel ${BUILD_JOBS} --target llama-server

FROM nvidia/cuda:12.8.1-runtime-ubuntu24.04
ARG LLAMA_COMMIT
LABEL org.rig-stack.llama.upstream="${LLAMA_COMMIT}"
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl libgomp1 libssl3t64 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=build /build/bin/ /opt/llama/
ENV PATH="/opt/llama:${PATH}"
ENV LD_LIBRARY_PATH="/opt/llama:${LD_LIBRARY_PATH}"
COPY entrypoint.sh /usr/local/bin/rig-llama-entrypoint
RUN chmod 0755 /usr/local/bin/rig-llama-entrypoint
WORKDIR /workspace
EXPOSE 8080
STOPSIGNAL SIGTERM
ENTRYPOINT ["/usr/local/bin/rig-llama-entrypoint"]
