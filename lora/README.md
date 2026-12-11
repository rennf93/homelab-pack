# LoRA fine-tuning

A LoRA teaches a model your own data by training a small adapter (a few million parameters) instead of rewriting the whole model. You keep the base weights untouched, you can stack or swap adapters, and you can merge one into the model when it is done.

## What you need

- A base model in Hugging Face format (safetensors), the same one you will serve.
- 200 to a few thousand examples of the behavior you want, as JSONL.
- Apple Silicon with enough unified memory for the base model, or an NVIDIA GPU for the CUDA path.

## Data

Put `train.jsonl` (required) and `valid.jsonl` (optional, reports validation loss) in one folder. One example per line, chat format:

```json
{"messages": [{"role": "user", "content": "the input"}, {"role": "assistant", "content": "the answer you want"}]}
```

Hold out a `test.jsonl` you never train on; it is how you find out whether the adapter learned the task or memorized the examples.

## Apple Silicon (mlx-lm)

```sh
~/venvs/lab/bin/mlx_lm.lora --model ~/models/archive/Qwen__Qwen3-4B-Instruct-2507@cdbee75f17 --train --data ./data \
  --iters 600 --batch-size 1 --num-layers 16 --adapter-path ./adapters
~/venvs/lab/bin/mlx_lm.lora --model ~/models/archive/Qwen__Qwen3-4B-Instruct-2507@cdbee75f17 --test --data ./data --adapter-path ./adapters
```

A quantized `--model` trains a QLoRA instead, using less memory. Merge the adapter into a full model, then convert it with llama.cpp:

```sh
~/venvs/lab/bin/mlx_lm.fuse --model ~/models/archive/Qwen__Qwen3-4B-Instruct-2507@cdbee75f17 --adapter-path ./adapters --save-path ./fused --dequantize
python3 ~/src/llama.cpp/convert_hf_to_gguf.py ./fused --outtype q8_0 --outfile fused-Q8_0.gguf
```

`mlx_lm.fuse --export-gguf` only covers llama, mistral and mixtral architectures, so the llama.cpp converter is the general route.

## NVIDIA (any PEFT trainer)

Train with Hugging Face PEFT (or any trainer that writes a PEFT adapter folder) (`adapter_config.json` plus `adapter_model.safetensors`). Then keep it as a separate adapter instead of merging:

```sh
python3 ~/src/llama.cpp/convert_lora_to_gguf.py --base ./base-model --outfile adapter.gguf ./adapter-folder
llama-server -m base-model-Q8_0.gguf --lora adapter.gguf --port 8080
llama-server -m base-model-Q8_0.gguf --lora-scaled adapter.gguf:0.5 --port 8080
```

`--lora-scaled` dials the adapter's strength without retraining.

## Evaluate it like any other change

1. Test loss on the held-out `test.jsonl` (the `--test` command above), compared with the first validation loss printed during training. On the NVIDIA path, compare `llama-perplexity -f test.txt` on the base GGUF with and without `--lora adapter.gguf`.
2. KL divergence or perplexity on text unrelated to the task (`quantize/kld.sh`), to see what else moved.
3. A handful of unrelated questions answered before and after, the same check `weight-edit/edit_rank1.py save` prints.
