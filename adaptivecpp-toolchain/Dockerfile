# AdaptiveCpp toolchain image
#
# The single source of truth for the LLVM/Clang + CMake build environment used
# by every AdaptiveCpp image in this repo. It contains *no* AdaptiveCpp build
# and *no* HPC libraries (HDF5/OpenMPI) — it is the toolchain only.
#
# Downstream images use this as their build stage:
#   FROM ghcr.io/thor-rt/adaptivecpp-toolchain:main AS builder
# and pair it with the matching adaptivecpp-runtime image for the final stage.
#
# Produces: ghcr.io/thor-rt/adaptivecpp-toolchain:main

FROM ubuntu:24.04

# Set environment variables to non-interactive (this avoids some prompts)
ENV DEBIAN_FRONTEND=noninteractive

# Define the default Clang version as an argument with a default value
ARG CLANG_VERSION=21

# Install necessary packages and add LLVM repository
RUN apt-get update && apt-get install -y ca-certificates wget gnupg software-properties-common lsb-release \
    # --- LLVM installation ---
    && wget https://apt.llvm.org/llvm.sh \
    && chmod +x llvm.sh \
    && ./llvm.sh ${CLANG_VERSION} \
    && apt-get update \
    && apt-get install -y \
    build-essential \
    ccache \
    git \
    gdb \
    libstdc++6 \
    # Boost without its MPI components: libboost-all-dev minus libboost-mpi-dev,
    # libboost-mpi-python-dev and libboost-graph-parallel-dev, which pull in
    # Ubuntu's Open MPI 4.1. adaptivecpp-runtime provides Open MPI 5.
    libboost-dev libboost-tools-dev libboost-atomic-dev libboost-chrono-dev \
    libboost-container-dev libboost-context-dev libboost-coroutine-dev \
    libboost-date-time-dev libboost-exception-dev libboost-fiber-dev \
    libboost-filesystem-dev libboost-graph-dev libboost-iostreams-dev \
    libboost-json-dev libboost-locale-dev libboost-log-dev libboost-math-dev \
    libboost-numpy-dev libboost-program-options-dev libboost-python-dev \
    libboost-random-dev libboost-regex-dev libboost-serialization-dev \
    libboost-stacktrace-dev libboost-system-dev libboost-test-dev \
    libboost-thread-dev libboost-timer-dev libboost-type-erasure-dev \
    libboost-url-dev libboost-wave-dev libboost-nowide-dev \
    python3-pip \
    clang-${CLANG_VERSION} \
    clang-tools-${CLANG_VERSION} \
    libclang-${CLANG_VERSION}-dev \
    llvm-${CLANG_VERSION} \
    llvm-${CLANG_VERSION}-tools \
    llvm-${CLANG_VERSION}-dev \
    libomp-${CLANG_VERSION}-dev \
    ninja-build \
    && rm -rf /var/lib/apt/lists/*

# Kitware recommends release binaries for CI. Keep its APT source out of
# downstream images and verify the archive before extraction. [AI-Codex/GPT-6]
RUN set -eu; \
    version=3.31.8; \
    case "$(dpkg --print-architecture)" in \
        amd64) arch=x86_64; sha=630615d8e98ac33eba7fbe472626dff5c899c85af3c024585ae109166a6909d0 ;; \
        arm64) arch=aarch64; sha=609735983e3bdf24b6ab379d918458d64196fe72b98226f62dd5e9fe7b2997cc ;; \
        *) echo "No pinned CMake archive for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac; \
    wget -nv -O /tmp/cmake.tar.gz "https://github.com/Kitware/CMake/releases/download/v${version}/cmake-${version}-linux-${arch}.tar.gz"; \
    echo "${sha}  /tmp/cmake.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/cmake.tar.gz -C /usr/local --strip-components=1 --no-same-owner; \
    rm /tmp/cmake.tar.gz; \
    cmake --version | grep -Fx "cmake version ${version}"

# Set clang and llvm-config binaries to the installed version
RUN update-alternatives --install /usr/bin/clang clang /usr/bin/clang-${CLANG_VERSION} 100 \
    && update-alternatives --install /usr/bin/llvm-config llvm-config /usr/bin/llvm-config-${CLANG_VERSION} 100 \
    && if [ -x /usr/bin/llvm-cov-${CLANG_VERSION} ]; then \
         ln -sf /usr/bin/llvm-cov-${CLANG_VERSION} /usr/local/bin/llvm-cov; \
       elif [ -x /usr/lib/llvm-${CLANG_VERSION}/bin/llvm-cov ]; then \
         ln -sf /usr/lib/llvm-${CLANG_VERSION}/bin/llvm-cov /usr/local/bin/llvm-cov; \
       fi

# Set the default command to bash
CMD ["bash"]
