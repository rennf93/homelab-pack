#!/usr/bin/env bash
# How much does a quant change the model? Mean KL divergence of its token distribution against a Q8_0 reference.
# CHANGE THESE:
LLAMA=${LLAMA:-$HOME/llama.cpp-1579b0254}
REF=${REF:-$HOME/models/gguf/My-Model-Q8_0.gguf}       # reference, the highest precision you can run
TEST=${TEST:-$HOME/models/gguf/My-Model-Q4_K_M.gguf}   # quant under test: the file quantize.sh wrote
TEXT=${TEXT:-$HOME/models/eval.txt}                    # a few thousand words the model has never seen, e.g. cat ~/notes/*.md
CHUNKS=${CHUNKS:-24}                                   # 24 chunks x 512 tokens is what this guide used
set -euo pipefail
"$LLAMA/bin/llama-perplexity" -m "$REF" -f "$TEXT" -c 512 --chunks "$CHUNKS" --kl-divergence-base /tmp/ref.kld
"$LLAMA/bin/llama-perplexity" -m "$TEST" -c 512 --chunks "$CHUNKS" --kl-divergence-base /tmp/ref.kld --kl-divergence | grep -E "Mean +KLD|Same top"
