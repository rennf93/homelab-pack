# Own your models: setup pack

Companion to the X Article "Own your models". Every step below has the OS it runs on, the command, a check, and the output that means it worked. Give this file to your own LLM and have it work through the steps one at a time, stopping at the first check that does not match.

Every script and config template opens with a `CHANGE THESE` block. Nothing here works verbatim on your hardware until you change those values.

Layout this pack assumes (change it in one place, the CHANGE THESE blocks):

- llama.cpp installed to `$HOME/llama.cpp-1579b0254` on Macs and GPU boxes, `/opt/llama` on boards.
- Downloads in `$HOME/models/archive`, files you serve linked into `$HOME/models` (or `/srv/models` on boards).
- This pack cloned to `$HOME/pack`.

Measured on llama.cpp commit 1579b0254 (build 12977). Prices and speeds: `hardware/TIERS.md`.

## What to download

Commit is the repo head on 2026-12-11; heads move, and `archive/mklist.py` pins whatever head you fetch.

| Model | Repo @ commit | License | Gated |
|---|---|---|---|
| Qwen4 35B-A3B (UD-IQ2_S) | unsloth/Qwen4-35B-A3B-GGUF @3260a77d6f | apache-2.0 | no |
| Ornith 1.5 35B-A3B (Q4_K_M) | ornith-ai/Ornith-1.5-35B-A3B-GGUF @12393612fd | mit | no |
| Ternary Bonsai 2 27B (PQ2_0, needs the PrismML fork named on its model card) | prism-ml/Ternary-Bonsai-2-27B-gguf @839bd57023 | apache-2.0 | no |
| LFM3 Omni 2B (Q4_K_M + mmproj) | LiquidAI/LFM3-Omni-2B-GGUF @d508b88f08 | other (read the card) | no |
| Clef Flash (Q4_K_M) | ggml-org/Clef-Flash-GGUF @c3d9254545 | apache-2.0 | no |
| Qwen3.8 9B Distill (boards) | empero-ai/Qwen3.8-9B-Distill-GGUF @760121cd70 | apache-2.0 | no |
| Qwen3.8 4B Distill (boards) | empero-ai/Qwen3.8-4B-Distill-GGUF @391fc7d103 | apache-2.0 | no |
| Qwen3 4B Instruct 2507 (weight-edit and LoRA base, safetensors) | Qwen/Qwen3-4B-Instruct-2507 @cdbee75f17 | apache-2.0 | no |
| Kimi K3.1 Pro (native MXFP4, 1561 GB) | moonshotai/Kimi-K3.1-Pro @80aff651e9 | other (read the card) | no |

### Step 0: Install the tools

**OS:** macOS, Debian or Ubuntu, Raspberry Pi OS 64-bit.

**Run:** macOS: `brew install cmake git aria2 node python`. Debian, Ubuntu, Pi OS: `sudo apt install -y build-essential cmake git aria2 python3-venv nodejs npm`. NVIDIA boxes also need the CUDA toolkit from NVIDIA. For Steps 11 and 12: `python3 -m venv ~/venvs/lab && ~/venvs/lab/bin/pip install torch transformers safetensors huggingface_hub` (add `mlx-lm` on Apple Silicon).

**Verify:** `cmake --version | head -1; aria2c --version | head -1; git --version; node --version`

**Expect:** four version lines; Node 20 or newer.

### Step 1: Build llama.cpp

**OS:** macOS (Metal), Linux with NVIDIA (CUDA), or Raspberry Pi OS 64-bit (arm64, build on the board).

**Run:** `bash build/build-metal.sh` or `bash build/build-cuda.sh`. On a board: `sudo mkdir -p /opt/llama && sudo chown $USER /opt/llama && PREFIX=/opt/llama bash build/build-arm64.sh`.

**Verify:** `$HOME/llama.cpp-1579b0254/bin/llama-server --version` (on a board: `/opt/llama/bin/llama-server --version`)

**Expect:** a line ending in `commit 1579b0254)`.

### Step 2: Mirror the tools you depend on, before you depend on anyone

**OS:** any.

**Run:** `git clone --mirror https://github.com/ggml-org/llama.cpp ~/mirrors/llama.cpp.git` and `~/venvs/lab/bin/pip download -d ~/mirrors/wheels torch transformers safetensors huggingface_hub`.

**Verify:** `git -C ~/mirrors/llama.cpp.git cat-file -t 1579b0254 && ls ~/mirrors/wheels | wc -l`

**Expect:** `commit`, then a non-zero wheel count.

### Step 3: Make a pinned download list

**OS:** any with Python 3.

**Run:** `python3 archive/mklist.py unsloth/Qwen4-35B-A3B-GGUF Qwen/Qwen3-4B-Instruct-2507 > ~/models/list.tsv` (list every repo from the table you want; `mkdir -p ~/models` first).

**Verify:** `cut -f1,2 ~/models/list.tsv | sort -u`

**Expect:** one line per repo with a 40-character commit; the first 10 characters match the table if you fetch on 2026-12-11, and differ if the repo moved since.

### Step 4: Download and verify

**OS:** Linux or macOS.

**Run:** `ARCHIVE_DIR=$HOME/models/archive LIST=$HOME/models/list.tsv bash archive/archive-dl.sh` (one copy at a time; it can run for days).

**Verify:** `awk '/^start/{f=0;o=0} /FAIL hash/{f++} /^OK|^SKIP ok/{o++} END{print f, o}' ~/models/archive/archive-dl.log; wc -l < ~/models/list.tsv`

**Expect:** `0` failures in the last run, and an OK count equal to the line count of the list.

### Step 5: Re-check the archive on a schedule

**OS:** Linux or macOS.

**Run:** `ARCHIVE_DIR=$HOME/models/archive bash archive/verify.sh`, then add the cron line at the top of `archive/verify.sh` with `crontab -e`.

**Verify:** `echo $?` right after the run.

**Expect:** `0`, and one `OK` line per archived repo. It exits 1 if it finds no archived repos at all.

### Step 6: Work offline

**OS:** any.

**Run:** add `export HF_HUB_OFFLINE=1` to the shell profile or service that loads models.

**Verify:** `env | grep HF_HUB_OFFLINE`

**Expect:** `HF_HUB_OFFLINE=1`. Hugging Face libraries then read only local files and fail instead of downloading.

### Step 7: Put the files you serve in place

**OS:** Linux or macOS.

**Run:** `ln -s ~/models/archive/unsloth__Qwen4-35B-A3B-GGUF@3260a77d6f/UD-IQ2_S/*.gguf ~/models/` (repeat per model; on a board, copy into `/srv/models` instead).

**Verify:** `ls -lL ~/models/*.gguf`

**Expect:** every file you plan to serve, with its full size.

### Step 8: Quantize, if no ready quant fits your device

**OS:** any with the Step 1 build and the Step 0 venv.

**Run:** set `SRC`, `NAME` and `QUANT` in `quantize/quantize.sh` (Q4_0 for boards), run it; then set `TEST` to the file it wrote, put a few thousand words of text the model has never seen in `TEXT` (your own notes are ideal), and run `quantize/kld.sh`.

**Verify:** the last lines of `kld.sh`.

**Expect:** a `Mean    KLD` line; under 0.05 against Q8_0 is close to the reference. A `Same top p` line tells you how often the top token still matches.

### Step 9: Serve on a board

**OS:** Raspberry Pi OS 64-bit.

**Run:** `sudo useradd -r -s /usr/sbin/nologin llama; sudo mkdir -p /srv/models /srv/data/slots && sudo chown -R llama /srv/data`, copy `serving/llama-model.service` to `/etc/systemd/system/llama-<name>.service` per model, edit its CHANGE THESE values (including `Conflicts=`), then `sudo systemctl daemon-reload && sudo systemctl start llama-<name>`.

**Verify:** `curl -s http://127.0.0.1:8080/health`

**Expect:** `{"status":"ok"}` once loaded; `{"error":{"code":503,"message":"Loading model",...}}` while it loads.

### Step 10: Serve on a GPU box

**OS:** Linux with NVIDIA.

**Run:** `bash serving/fleet-serve.sh qwen4` (raise `NCMOE` if it runs out of memory; lower it only after a long soak test).

**Verify:** `curl -s http://127.0.0.1:9975/health; nvidia-smi --query-gpu=memory.used,memory.total --format=csv`

**Expect:** `{"status":"ok"}` and used memory at least 400 MiB below the total.

### Step 11: Serve on a Mac

**OS:** macOS.

**Run:** copy `serving/com.example.llama.plist` to `~/Library/LaunchAgents/`, replace `/Users/you/` and the other CHANGE THESE values, then `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.example.llama.plist`.

**Verify:** `curl -s http://127.0.0.1:9975/v1/models`

**Expect:** JSON listing the `--alias` you set.

### Step 12: Edit weights in place

**OS:** macOS (MPS), Linux (CUDA), or any CPU with enough RAM for the model in bf16.

**Run:** edit `TOKENS_A`, `TOKENS_B` and `PREFIX` in `weight-edit/edit_rank1.py` and copy `weight-edit/request.example.json` to `request.json` with your own situation. Sweep: `~/venvs/lab/bin/python weight-edit/edit_rank1.py sweep --src ~/models/archive/Qwen__Qwen3-4B-Instruct-2507@cdbee75f17 --req request.json --layers 26-33 30-35 --alpha 50 100 200`. Save the one you pick: `~/venvs/lab/bin/python weight-edit/edit_rank1.py save --src <same> --req request.json --layers 26-33 --alpha 100 --out ~/models/edited-4b`.

**Verify:** the sweep output, then the save output.

**Expect:** a `base:` line, one line per band and alpha, no `revert drifted` error; then `saved` and identical `base` and `edit` answers to the three unrelated questions. Pick the smallest alpha that flips the log-odds sign without a perplexity jump.

### Step 13: Train a LoRA

**OS:** macOS on Apple Silicon (mlx-lm) or Linux with NVIDIA.

**Run:** follow `lora/README.md`.

**Verify:** the commands in its "Evaluate" section.

**Expect:** a test loss below the first validation loss printed during training, and unrelated answers unchanged.

### Step 14: Wire the fleet

**OS:** macOS or Linux desktop.

**Run:** adapt `fleet/servers.example.json` for Hummin's menubar (or any launcher that runs shell commands), one entry per server.

**Verify:** run each entry's `health` command by hand: `sh -c '<health>'; echo $?`

**Expect:** `0` for every running server.

### Step 15: Coordinate sessions across machines

**OS:** macOS or Linux with Node 20 or newer.

**Run:** follow `fleet/murmur-across-machines.md`.

**Verify:** `MURMUR_HOME=~/.murmur-hub murmur status` on the second machine.

**Expect:** the hub's peers listed and exit code `0` (`2` means the tunnel is down).

### Step 16: Lock it down

**OS:** every machine that serves a model.

**Run:** keep `--host 127.0.0.1`. If a server must be reachable on the LAN: `openssl rand -hex 32 | sudo tee /etc/llama.key`, add `--api-key-file /etc/llama.key`, and bind the LAN address. Never forward a model port to the internet; reach the lab through a tailnet. Load only safetensors and GGUF files you pinned in Step 3.

**Verify:** from another machine, `curl -s -o /dev/null -w "%{http_code}" http://<server>:<port>/v1/models`

**Expect:** a refused connection (loopback bind) or `401` (LAN bind with a key). A `200` means the server is open to your network.
