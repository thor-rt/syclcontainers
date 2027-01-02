#!/usr/bin/env bash
# Check that downstream CI can configure, build and test offline. [AI-Codex/GPT-6]
set -euo pipefail

# Inspect active sources even after the image has cleared /var/lib/apt/lists.
sources=$(apt-get indextargets --no-release-info --format '$(URI)')
if [[ $sources == *apt.kitware.com* ]]; then
    echo "Unexpected Kitware APT source inherited by downstream images" >&2
    exit 1
fi

clang --version
cmake --version
ccache --version
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export CCACHE_DIR="$work/cache"
cat > "$work/CMakeLists.txt" <<'CMAKE'
cmake_minimum_required(VERSION 3.29)
project(toolchain_smoke LANGUAGES C)
enable_testing()
add_executable(smoke main.c)
add_test(NAME smoke COMMAND smoke)
CMAKE
echo 'int main(void) { return 0; }' > "$work/main.c"
cmake -S "$work" -B "$work/build" -G Ninja -DCMAKE_C_COMPILER=clang -DCMAKE_C_COMPILER_LAUNCHER=ccache
cmake --build "$work/build"
ctest --test-dir "$work/build" --no-tests=error --output-on-failure
