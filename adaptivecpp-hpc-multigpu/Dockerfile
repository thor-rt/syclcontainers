# AdaptiveCpp HPC container with CUDA, ROCm and Intel GPU OpenCL support
#
# Dev/CI-only image: it carries CUDA and ROCm runtime slices and the Intel
# GPU OpenCL driver. CUDA comes from the (~5 GB)
# nvidia/cuda devel image; ROCm is installed from AMD's apt repo (only the
# components needed, like adaptivecpp-hpc-rocm) rather than the ~30 GB
# rocm/dev *-complete image.
#
# Pick the backend at exec time, e.g.:
#   apptainer run --nv   --env ACPP_VISIBILITY_MASK=cuda  thor-multigpu.sif ...
#   apptainer run --rocm --env ACPP_VISIBILITY_MASK=hip   thor-multigpu.sif ...
#   apptainer run --env 'ACPP_VISIBILITY_MASK=ocl:Graphics.*' thor-multigpu.sif ...
#
# Produces: ghcr.io/thor-rt/adaptivecpp-hpc-multigpu:main

ARG TOOLCHAIN_IMAGE=ghcr.io/thor-rt/adaptivecpp-toolchain:main
ARG RUNTIME_IMAGE=ghcr.io/thor-rt/adaptivecpp-runtime:main
ARG CUDA_IMAGE=nvidia/cuda:12.8.1-devel-ubuntu24.04

# ============================================================
# Stage 1: CUDA toolkit source (devel image, used only to copy from)
# ============================================================
FROM ${CUDA_IMAGE} AS cuda-toolkit

# ============================================================
# Stage 2: Build AdaptiveCpp with CUDA, ROCm and OpenCL backends
# ============================================================
FROM ${TOOLCHAIN_IMAGE} AS builder

ENV DEBIAN_FRONTEND=noninteractive
ARG CLANG_VERSION=21

# THOR toolchain revision, shared across CPU and GPU variants.
ARG ACPP_REPO=https://github.com/cbyrohl/AdaptiveCpp.git
ARG ACPP_VERSION=c794b5be727581dabe7dd4c19611aa941d173043
ARG ROCM_VERSION=7.2.4

# Bring in the CUDA toolkit for the build only (discarded with this stage)
COPY --from=cuda-toolkit /usr/local/cuda /usr/local/cuda

# Add AMD's ROCm apt repo and install only the build-time components
# (see adaptivecpp-hpc-rocm for the rationale, package list, and apt pin)
RUN apt-get update && apt-get install -y --no-install-recommends wget gnupg ca-certificates \
    && wget -qO - https://repo.radeon.com/rocm/rocm.gpg.key | gpg --dearmor -o /usr/share/keyrings/rocm.gpg \
    && echo "deb [arch=amd64 signed-by=/usr/share/keyrings/rocm.gpg] https://repo.radeon.com/rocm/apt/${ROCM_VERSION} noble main" > /etc/apt/sources.list.d/rocm.list \
    && printf 'Package: *\nPin: origin repo.radeon.com\nPin-Priority: 600\n' > /etc/apt/preferences.d/rocm-pin-600 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
       ocl-icd-opencl-dev \
       rocm-llvm \
       rocm-device-libs \
       hip-dev \
       hsa-rocr-dev \
       comgr \
       hipcc \
    && rm -rf /var/lib/apt/lists/*

ENV ROCM_PATH=/opt/rocm
ENV PATH="/usr/local/cuda/bin:/opt/rocm/bin:${PATH}"
RUN echo "/opt/rocm/lib" > /etc/ld.so.conf.d/rocm.conf && ldconfig

RUN mkdir /hipsycl && cd /hipsycl \
    && git init -q \
    && git remote add origin "${ACPP_REPO}" \
    && git fetch --depth 1 origin "${ACPP_VERSION}" \
    && git checkout -q FETCH_HEAD

# Match acpp's Clang driver: mixed OpenMP runtimes can break CPU binding. [AI-Codex]
RUN cmake -S /hipsycl -B /hipsycl/build \
    -DCMAKE_C_COMPILER=/usr/bin/clang-${CLANG_VERSION} \
    -DCMAKE_CXX_COMPILER=/usr/bin/clang++-${CLANG_VERSION} \
    -DCMAKE_INSTALL_PREFIX=/opt/hipsycl \
    -DCMAKE_BUILD_TYPE=Release \
    -DWITH_CPU_BACKEND=ON \
    -DWITH_CUDA_BACKEND=ON \
    -DWITH_OPENCL_BACKEND=ON \
    -DWITH_ROCM_BACKEND=ON \
    -DCUDA_TOOLKIT_ROOT_DIR=/usr/local/cuda \
    -DROCM_PATH=/opt/rocm \
    -DROCM_CLANG_PATH=/opt/rocm/lib/llvm/bin/clang++ \
    -DLLVM_DIR=/usr/lib/llvm-${CLANG_VERSION} \
    -DCLANG_EXECUTABLE_PATH=/usr/bin/clang++-${CLANG_VERSION}

RUN cmake --build /hipsycl/build --target install

# ============================================================
# Stage 3: Runtime image + both vendor slices + AdaptiveCpp
# ============================================================
FROM ${RUNTIME_IMAGE}

# Ubuntu 24.04 ships an Intel GPU driver that misses Arrow Lake. [AI-Codex/GPT-6]
# Pin the GPU ICD and its matching compiler without installing a CPU ICD.
ARG NEO_URL=https://github.com/intel/compute-runtime/releases/download/26.44.40734.8
ARG IGC_URL=https://github.com/intel/intel-graphics-compiler/releases/download/v2.43.9
RUN mkdir -p /tmp/intel-gpu \
    && cd /tmp/intel-gpu \
    && wget -q -O intel-opencl-icd.deb "${NEO_URL}/intel-opencl-icd_26.44.40734.8-0_amd64.deb" \
    && echo "9d54a23957cb695a9602d389e70d124b3734331a732e7e20074bb6894e221d22  intel-opencl-icd.deb" | sha256sum -c - \
    && wget -q -O libigdgmm12.deb "${NEO_URL}/libigdgmm12_22.10.2_amd64.deb" \
    && echo "053fceadb84a1d2f9a30a0d1bc9b16424b3f1a90cc49900fcd80aadcf25c8a4d  libigdgmm12.deb" | sha256sum -c - \
    && wget -q -O intel-igc-core-2.deb "${IGC_URL}/intel-igc-core-2_2.43.9%2B23453_amd64.deb" \
    && echo "552916f771d8ec69a04e88f7c5a760f29c9cb2302dbf721ebde2144eae94817f  intel-igc-core-2.deb" | sha256sum -c - \
    && wget -q -O intel-igc-opencl-2.deb "${IGC_URL}/intel-igc-opencl-2_2.43.9%2B23453_amd64.deb" \
    && echo "aec09bf2e1f30f6bfb79597a42b3f7d9935c5835c5cfbf863f28ceff48fc88d6  intel-igc-opencl-2.deb" | sha256sum -c - \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
       libdrm2 libdrm-amdgpu1 ocl-icd-libopencl1 ./*.deb \
    && ldconfig \
    && cd / \
    && rm -rf /tmp/intel-gpu /var/lib/apt/lists/*

# --- Slim CUDA runtime slice (see adaptivecpp-hpc-cuda for rationale) ---
COPY --from=cuda-toolkit /usr/local/cuda/lib64/libcudart*.so* /usr/local/cuda/lib64/
COPY --from=cuda-toolkit /usr/local/cuda/lib64/stubs/libcuda.so /usr/local/cuda/lib64/stubs/
COPY --from=cuda-toolkit /usr/local/cuda/include /usr/local/cuda/include
COPY --from=cuda-toolkit /usr/local/cuda/nvvm /usr/local/cuda/nvvm
COPY --from=cuda-toolkit /usr/local/cuda/bin/ptxas /usr/local/cuda/bin/ptxas
COPY --from=cuda-toolkit /usr/local/cuda/bin/fatbinary /usr/local/cuda/bin/fatbinary
COPY --from=cuda-toolkit /usr/local/cuda/bin/bin2c /usr/local/cuda/bin/bin2c
COPY --from=cuda-toolkit /usr/local/cuda/bin/crt /usr/local/cuda/bin/crt

# --- Slim ROCm runtime slice from the builder (see adaptivecpp-hpc-rocm) ---
COPY --from=builder /opt/rocm/lib/libamdhip64.so* /opt/rocm/lib/
COPY --from=builder /opt/rocm/lib/libhsa-runtime64.so* /opt/rocm/lib/
COPY --from=builder /opt/rocm/lib/libhiprtc*.so* /opt/rocm/lib/
COPY --from=builder /opt/rocm/lib/libamd_comgr.so* /opt/rocm/lib/
COPY --from=builder /opt/rocm/lib/librocprofiler-register.so* /opt/rocm/lib/
# ROCm 7.2.4 keeps device bitcode within its Clang resource directory. [AI-Codex]
COPY --from=builder /opt/rocm/lib/llvm/lib/clang/22/lib/amdgcn /opt/rocm/amdgcn
COPY --from=builder /opt/rocm/lib/llvm/bin/lld /opt/rocm/lib/llvm/bin/lld
COPY --from=builder /opt/rocm/include /opt/rocm/include

RUN echo "/usr/local/cuda/lib64" > /etc/ld.so.conf.d/cuda.conf \
    && echo "/usr/local/cuda/nvvm/lib64" >> /etc/ld.so.conf.d/cuda.conf \
    && echo "/opt/rocm/lib" > /etc/ld.so.conf.d/rocm.conf \
    && ldconfig

# Copy AdaptiveCpp installation
COPY --from=builder /opt/hipsycl /opt/hipsycl

# Check the OpenCL plugin and JIT tools even on builders without a GPU. [AI-Codex/GPT-6]
RUN test -s /opt/hipsycl/lib/hipSYCL/librt-backend-ocl.so \
    && test -s /opt/hipsycl/lib/hipSYCL/bitcode/libkernel-sscp-spirv-full.bc \
    && test -x /opt/hipsycl/lib/hipSYCL/ext/llvm-spirv/bin/llvm-spirv

# Environment (no fixed ACPP_VISIBILITY_MASK — pick the backend at exec time)
ENV ROCM_PATH=/opt/rocm
ENV HIPSYCL_INSTALL_DIR=/opt/hipsycl
ENV PATH="${HIPSYCL_INSTALL_DIR}/bin:/usr/local/cuda/bin:/opt/rocm/bin:${PATH}"
ENV CPATH="${HIPSYCL_INSTALL_DIR}/include:${CPATH}"
ENV LD_LIBRARY_PATH="${HIPSYCL_INSTALL_DIR}/lib:/usr/local/cuda/lib64:/opt/rocm/lib:${LD_LIBRARY_PATH}"
ENV LIBRARY_PATH="${HIPSYCL_INSTALL_DIR}/lib:/usr/local/cuda/lib64:/opt/rocm/lib:${LIBRARY_PATH}"
ENV CC=clang
ENV CXX=acpp
ENV LLVM_COV=/usr/local/bin/llvm-cov

CMD ["bash"]
