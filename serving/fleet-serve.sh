#!/usr/bin/env bash
# One launcher, one case per model, for a Linux box with one NVIDIA GPU (CUDA build).
# CHANGE THESE:
MODELS=${MODELS:-$HOME/models}                      # where the GGUF files live (Step 7 links them here)
BIN=${BIN:-$HOME/llama.cpp-1579b0254/bin/llama-server}  # CUDA build from build/build-cuda.sh
HOST=${HOST:-127.0.0.1}                             # 127.0.0.1 unless you need LAN access; never 0.0.0.0 on a public network
THREADS=${THREADS:-8}                               # physical cores the box gives llama.cpp
# Ports: pick free ones; some NAS systems reserve ports for their own web UI.
# Per run overrides: CTX=65536 NCMOE=10 EXTRA="--api-key-file /etc/llama.key" fleet-serve.sh qwen4
set -euo pipefail
case "${1:-}" in
  # MoE model bigger than VRAM: keep the experts of NCMOE layers in system RAM, the rest on the GPU.
  # Measured on a 16 GB card at 262144 ctx: NCMOE 20 = 35.2 tok/s, 8 = 50.1 tok/s at 15.4 GB; 6 crashed after 18 min.
  qwen4) F=$MODELS/Qwen4-35B-A3B-UD-IQ2_S-00001-of-00002.gguf; P=9975; A=qwen4-35b-a3b
         X="--n-cpu-moe ${NCMOE:-8} --cache-type-k q8_0 --cache-type-v q8_0"; CTX=${CTX:-262144} ;;
  # Dense-ish model with a separate drafter: offload only large batches to the GPU.
  bigq8) export GGML_OP_OFFLOAD_MIN_BATCH=${GGML_OP_OFFLOAD_MIN_BATCH:-1024}
         F=$MODELS/BIG-MODEL-Q8_0-00001-of-00002.gguf; P=9981; A=big-model
         X="--n-cpu-moe ${NCMOE:-33} --cache-type-k q8_0 --cache-type-v q8_0 --jinja"; CTX=${CTX:-262144} ;;
  small) F=$MODELS/LFM3-Omni-2B-Q4_K_M.gguf; P=9979; A=lfm3-omni-2b
         X="--mmproj $MODELS/mmproj-LFM3-Omni-2B-Q8_0.gguf --jinja"; CTX=${CTX:-32768} ;;
  *) echo "usage: $0 qwen4|bigq8|small" >&2; exit 2 ;;
esac
exec "$BIN" -m "$F" $X ${EXTRA:-} -fa on -c "$CTX" -np 1 -t "$THREADS" --host "$HOST" --port "$P" --alias "$A"
