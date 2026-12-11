#!/usr/bin/env python3
"""Rank-one weight edit: make a model prefer one set of next tokens over another in one situation.

CHANGE THESE: TOKENS_A (what you want more of), TOKENS_B (what you want less of), PREFIX (text the model
is about to continue, e.g. the start of a tool call), NEUTRAL (text used to check general quality).

How it works, in three moves:
1. Run the model on your request and record the input of every layer's MLP down_proj at the last position (the key).
2. Build a direction in the residual stream: mean unembedding of TOKENS_A minus mean of TOKENS_B, scaled by the final norm.
3. For a band of layers, add alpha/len(layers) * outer(direction, key / |key|^2) to down_proj. When the MLP input
   matches the key again, the layer pushes the residual toward TOKENS_A; unrelated inputs barely move.

sweep: try layer bands and alphas in memory, print log-odds (A vs B) and perplexity on NEUTRAL, revert exactly.
save:  write an edited copy of the safetensors folder plus EDIT.json, then compare a few unrelated answers.
Then convert the saved folder with llama.cpp's convert_hf_to_gguf.py and evaluate it like any other model.

Usage:
  python3 edit_rank1.py sweep --src MODEL_DIR --req request.json --layers 26-33 30-35 --alpha 50 100 200
  python3 edit_rank1.py save  --src MODEL_DIR --req request.json --layers 26-33 --alpha 100 --out EDITED_DIR
request.json holds an OpenAI-style {"messages": [...], "tools": [...]} body, the situation you want to change.
"""

import argparse
import json
import math
import pathlib
import shutil

import torch
from safetensors.torch import load_file, save_file
from transformers import AutoModelForCausalLM, AutoTokenizer

TOKENS_A = ["act", "run", "do"]
TOKENS_B = ["ask", "wait", "check"]
PREFIX = '<tool_call>\n{"name": "'
NEUTRAL = (
    "The Raspberry Pi is a series of small single-board computers developed in the United Kingdom. "
    "It is widely used in education, home automation and industrial control. "
    "To bake bread, mix flour, water, salt and yeast, knead the dough, let it rise, then bake it until golden. "
    "def add(a, b):\n    return a + b\n\nprint(add(2, 3))\n"
)
SANITY = [
    "What is 17 * 23? Answer with the number only.",
    "Name the capital of Japan in one word.",
    "Write a Python one-liner that reverses a string s.",
]
DEVICE = "mps" if torch.backends.mps.is_available() else "cuda" if torch.cuda.is_available() else "cpu"
ORIGINAL = {}


def load(src):
    tok = AutoTokenizer.from_pretrained(src)
    model = AutoModelForCausalLM.from_pretrained(src, dtype=torch.bfloat16).to(DEVICE).eval()
    return tok, model


def first_ids(tok, words):
    return [tok(w, add_special_tokens=False).input_ids[0] for w in words]


def prompt_ids(tok, req):
    text = tok.apply_chat_template(
        req["messages"], tools=req.get("tools"), add_generation_prompt=True, tokenize=False,
        **req.get("chat_template_kwargs", {}),
    )
    return tok(text + PREFIX, return_tensors="pt").input_ids.to(DEVICE)


@torch.no_grad()
def log_odds(model, ids, a_ids, b_ids):
    lp = torch.log_softmax(model(ids).logits[0, -1].float(), -1)
    a, b = torch.logsumexp(lp[a_ids], 0), torch.logsumexp(lp[b_ids], 0)
    return (a - b).item(), a.exp().item()


@torch.no_grad()
def mlp_inputs(model, ids):
    got = {}
    hooks = [
        layer.mlp.down_proj.register_forward_hook(lambda m, i, o, k=k: got.__setitem__(k, i[0][0, -1].float()))
        for k, layer in enumerate(model.model.layers)
    ]
    model(ids)
    for h in hooks:
        h.remove()
    return got


@torch.no_grad()
def push_direction(model, a_ids, b_ids):
    w_u = model.lm_head.weight.float()
    d = (w_u[a_ids].mean(0) - w_u[b_ids].mean(0)) * model.model.norm.weight.float()
    return d / d.norm()


@torch.no_grad()
def perplexity(model, tok, text):
    ids = tok(text, return_tensors="pt").input_ids.to(DEVICE)
    return math.exp(model(ids, labels=ids).loss.item())


def deltas(keys, layers, alpha, direction):
    return {k: (alpha / len(layers)) * torch.outer(direction, keys[k] / keys[k].dot(keys[k])) for k in layers}


@torch.no_grad()
def apply(model, ds, sign):
    """+1 edits from the saved original; -1 restores the original exactly (bf16 add then subtract does not round-trip)."""
    for k, d in ds.items():
        w = model.model.layers[k].mlp.down_proj.weight
        if sign > 0:
            ORIGINAL.setdefault(k, w.detach().clone())
            w.copy_((ORIGINAL[k].float() + d.to(w.device)).to(w.dtype))
        else:
            w.copy_(ORIGINAL[k])


def parse_layers(text):
    a, b = text.split("-")
    return list(range(int(a), int(b) + 1))


def setup(a):
    tok, model = load(a.src)
    req = json.loads(pathlib.Path(a.req).read_text())
    a_ids, b_ids = first_ids(tok, TOKENS_A), first_ids(tok, TOKENS_B)
    ids = prompt_ids(tok, req)
    return tok, model, a_ids, b_ids, ids, mlp_inputs(model, ids), push_direction(model, a_ids, b_ids)


def cmd_sweep(a):
    tok, model, a_ids, b_ids, ids, keys, direction = setup(a)
    base_ppl = perplexity(model, tok, NEUTRAL)
    base_lo, base_p = log_odds(model, ids, a_ids, b_ids)
    print(f"base: ppl {base_ppl:.3f} | log-odds {base_lo:+.2f} p_A {base_p:.3f}")
    for spec in a.layers:
        for alpha in a.alpha:
            ds = deltas(keys, parse_layers(spec), alpha, direction)
            apply(model, ds, +1)
            lo, p = log_odds(model, ids, a_ids, b_ids)
            ppl = perplexity(model, tok, NEUTRAL)
            apply(model, ds, -1)
            print(f"layers {spec} alpha {alpha:g}: ppl {ppl:.3f} ({(ppl / base_ppl - 1) * 100:+.1f}%) | log-odds {lo:+.2f} p_A {p:.3f}", flush=True)
    after, _ = log_odds(model, ids, a_ids, b_ids)
    assert abs(after - base_lo) < 0.05, "revert drifted"


def cmd_save(a):
    tok, model, a_ids, b_ids, ids, keys, direction = setup(a)
    ds = {k: d.cpu() for k, d in deltas(keys, parse_layers(a.layers[0]), a.alpha[0], direction).items()}
    src, out = pathlib.Path(a.src), pathlib.Path(a.out)
    out.mkdir(parents=True, exist_ok=False)
    index = json.loads((src / "model.safetensors.index.json").read_text())["weight_map"]
    names = {f"model.layers.{k}.mlp.down_proj.weight": k for k in ds}
    for shard in sorted(set(index.values())):
        tensors = load_file(src / shard)
        for name, k in names.items():
            if index[name] == shard:
                tensors[name] = (tensors[name].float() + ds[k]).to(tensors[name].dtype)
        save_file(tensors, out / shard, metadata={"format": "pt"})
    for f in src.iterdir():
        if not f.name.endswith(".safetensors"):
            shutil.copy2(f, out / f.name)
    edit = {"layers": a.layers[0], "alpha": a.alpha[0], "tokens_a": TOKENS_A, "tokens_b": TOKENS_B, "prefix": PREFIX}
    (out / "EDIT.json").write_text(json.dumps(edit, indent=1))
    print("saved", out, "edited", sorted(names))
    for q in SANITY:
        q_ids = tok.apply_chat_template([{"role": "user", "content": q}], add_generation_prompt=True, return_tensors="pt").to(DEVICE)
        for tag, sign in (("base", -1), ("edit", +1)):
            if sign > 0:
                apply(model, {k: d.to(DEVICE) for k, d in ds.items()}, +1)
            with torch.no_grad():
                g = model.generate(q_ids, max_new_tokens=30, do_sample=False)
            print(f"{tag} | {q} -> {tok.decode(g[0, q_ids.shape[1]:], skip_special_tokens=True)!r}")
            if sign > 0:
                apply(model, ds, -1)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("cmd", choices=["sweep", "save"])
    p.add_argument("--src", required=True)
    p.add_argument("--req", required=True)
    p.add_argument("--layers", nargs="+", required=True)
    p.add_argument("--alpha", nargs="+", type=float, required=True)
    p.add_argument("--out")
    args = p.parse_args()
    {"sweep": cmd_sweep, "save": cmd_save}[args.cmd](args)
