#!/usr/bin/env bash
# Build llama.cpp pinned to one commit. Raspberry Pi 5 and other arm64 boards: native tuning plus KleidiAI kernels. Build ON the board.
# CHANGE THESE:
LLAMA_COMMIT=${LLAMA_COMMIT:-1579b0254}     # the commit this guide was measured on
PREFIX=${PREFIX:-$HOME/llama.cpp-$LLAMA_COMMIT}  # install folder; keep one folder per build
SRC=${SRC:-$HOME/src/llama.cpp}            # a full clone, ideally your own mirror
set -euo pipefail
[ -d "$SRC/.git" ] || git clone https://github.com/ggml-org/llama.cpp "$SRC"
git -C "$SRC" fetch --all --tags
git -C "$SRC" checkout "$LLAMA_COMMIT"
cmake -S "$SRC" -B "$SRC/build-arm64" -DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=ON -DGGML_CPU_KLEIDIAI=ON -DCMAKE_INSTALL_PREFIX="$PREFIX"
cmake --build "$SRC/build-arm64" -j --config Release
cmake --install "$SRC/build-arm64"
"$PREFIX/bin/llama-server" --version
