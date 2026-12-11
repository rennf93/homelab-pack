# Murmur across machines, accounts and CLIs

Murmur (https://github.com/rennf93/murmur, docs at https://rennf93.github.io/murmur/) is a local message bus for AI CLI sessions: Claude Code, Codex, Gemini CLI, zcode, opencode and Hummin. One broker owns a SQLite store and one Unix socket; it listens on no TCP port.

## One machine, several CLIs

```sh
npm install -g murmur-it
murmur init
murmur install claude      # repeat for: codex, gemini, zcode, opencode, hummin
murmur status
```

Each CLI joins through the deepest hook it offers. Sessions are named after their CLI and folder, threads fan one message out to many sessions, and replies carry a verdict (agree, disagree, info, choice).

## A second machine

Keep one broker (the hub) and forward its socket to the other machine over SSH. Replace `user`, `hub` and `laptop` with your own.

On the laptop:

```sh
npm install -g murmur-it
murmur install claude
mkdir -m 700 -p ~/.murmur-hub
touch ~/.murmur-hub/remote
```

The empty `remote` file marks this home as remote: no broker ever starts on the laptop, so it cannot split off onto a bus of its own. Node 20 or newer provides `npm`.

From the hub, copy the token and forward the socket:

```sh
scp ~/.murmur/token user@laptop:.murmur-hub/token
ssh user@laptop 'chmod 600 ~/.murmur-hub/token; rm -f ~/.murmur-hub/bus.sock'
ssh -N -o BatchMode=yes -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
  -R /home/user/.murmur-hub/bus.sock:/Users/user/.murmur/bus.sock user@laptop
```

Point every murmur process on the laptop at the hub home in `~/.claude/settings.json`:

```json
{ "env": { "MURMUR_HOME": "/home/user/.murmur-hub" } }
```

Check from the laptop: `MURMUR_HOME=~/.murmur-hub murmur status` lists the hub's peers; exit code 2 means the tunnel is down.

## Accounts and providers

The broker never sees which account a session uses, so the second machine can run a different Claude account, and a Codex or Gemini session sits on the same bus as a Claude one. The trust boundary across machines is your SSH login plus the token file.
