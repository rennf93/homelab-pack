#!/usr/bin/env bash
# Hugging Face safetensors folder -> Q8_0 GGUF -> smaller quant, optionally guided by an importance matrix.
# CHANGE THESE:
SRC=${SRC:-$HOME/models/My-Model}             # folder with config.json, tokenizer and *.safetensors
OUT=${OUT:-$HOME/models/gguf}                  # output folder
NAME=${NAME:-My-Model}
QUANT=${QUANT:-Q4_K_M}                         # Q4_0 for Pi/arm64 (repacked at load), Q4_K_M or IQ types for GPU and Mac
LLAMA=${LLAMA:-$HOME/llama.cpp-1579b0254}      # install prefix from build/
SRCTREE=${SRCTREE:-$HOME/src/llama.cpp}        # source tree, holds convert_hf_to_gguf.py
CALIB=${CALIB:-}                               # optional text file for an importance matrix
set -euo pipefail
mkdir -p "$OUT"
python3 "$SRCTREE/convert_hf_to_gguf.py" "$SRC" --outtype q8_0 --outfile "$OUT/$NAME-Q8_0.gguf"
IMATRIX=()
if [ -n "$CALIB" ]; then
  "$LLAMA/bin/llama-imatrix" -m "$OUT/$NAME-Q8_0.gguf" -f "$CALIB" -o "$OUT/$NAME.imatrix"
  IMATRIX=(--imatrix "$OUT/$NAME.imatrix")
fi
"$LLAMA/bin/llama-quantize" "${IMATRIX[@]}" "$OUT/$NAME-Q8_0.gguf" "$OUT/$NAME-$QUANT.gguf" "$QUANT"
ls -l "$OUT/$NAME-$QUANT.gguf"
