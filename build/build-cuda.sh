#!/usr/bin/env bash
# Build llama.cpp pinned to one commit. Linux with an NVIDIA card and the CUDA toolkit installed.
# CHANGE THESE:
LLAMA_COMMIT=${LLAMA_COMMIT:-1579b0254}     # the commit this guide was measured on
PREFIX=${PREFIX:-$HOME/llama.cpp-$LLAMA_COMMIT}  # install folder; keep one folder per build
SRC=${SRC:-$HOME/src/llama.cpp}            # a full clone, ideally your own mirror
set -euo pipefail
[ -d "$SRC/.git" ] || git clone https://github.com/ggml-org/llama.cpp "$SRC"
git -C "$SRC" fetch --all --tags
git -C "$SRC" checkout "$LLAMA_COMMIT"
cmake -S "$SRC" -B "$SRC/build-cuda" -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA=ON -DCMAKE_INSTALL_PREFIX="$PREFIX"
cmake --build "$SRC/build-cuda" -j --config Release
cmake --install "$SRC/build-cuda"
"$PREFIX/bin/llama-server" --version
