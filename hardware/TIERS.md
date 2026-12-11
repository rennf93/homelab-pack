# Hardware tiers

Prices are December 2026 listings (sources in the article). Speeds are what I measured on my own units; yours will differ with model, quant and context.

| Tier | Example | Price | What it runs well | Measured |
|---|---|---|---|---|
| Board | Raspberry Pi 5, 8 GB or 16 GB, 27 W supply, NVMe | $175 (8 GB), $385 (16 GB) | 4B Q8_0, 9B Q4_0 for background jobs | first 8,130-token question in 615 s (Q4_0) against 939 s (Q4_K_M); a 4B model writes about 1.6 to 1.7 tok/s; 2.3 W to 3.2 W idle |
| Small desktop | Mac mini M2 Pro 32 GB (refurbished) | from $924 | 35B-A3B MoE at 2 bits, 27B ternary | Qwen4 35B-A3B: prefill 340.3 tok/s, decode 30.0 to 35.4 tok/s; 53.4 W in use |
| Storage plus GPU | UGREEN DXP6800 Pro + 128 GB RAM + RTX 5060 Ti 16 GB in a Minisforum DEG2 | $1,099.99 + $1,194.99 + $580 (lowest listing found; $429 at launch, $804.99 Newegg median in August 2026) + $239.90, plus an ATX supply | 35B-A3B at 262k context with experts split between GPU and RAM; 122B MoE slowly | Qwen4 35B-A3B: prefill 157.1 tok/s, decode 50.1 tok/s at 15.4 GB VRAM; card 29.8 W |

Rules of thumb:

1. Decode speed is roughly memory bandwidth divided by the bytes read per token. A mixture-of-experts model reads only its active experts, which is why a 35B-A3B model decodes fast on hardware that could never hold a dense 35B in fast memory.
2. KV cache bytes = 2 x layers x KV heads x head_dim x context x bytes per element. At long context it can outgrow the weights.
3. Check the link, not the box: a Thunderbolt 5 dock on a Thunderbolt 4 port runs at 40 Gb/s, and every expert copied between RAM and GPU pays for it.
