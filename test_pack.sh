#!/usr/bin/env bash
# Structural checks for the setup pack; exits non-zero on the first class of failure.
set -euo pipefail
cd "$(dirname "$0")"
fail=0
note() { echo "FAIL: $*"; fail=1; }

for f in $(find . -name '*.sh' ! -name test_pack.sh); do bash -n "$f" || note "syntax $f"; done
for f in $(find . -name '*.service'); do grep -q '^ExecStart=' "$f" || note "no ExecStart in $f"; done
python3 -m py_compile weight-edit/edit_rank1.py || note "py_compile edit_rank1.py"
for f in $(find . \( -name '*.sh' -o -name '*.service' -o -name '*.plist' -o -name '*.json' \) ! -name test_pack.sh); do
  head -15 "$f" | grep -q 'CHANGE THESE' || note "no CHANGE THESE block in first 15 lines of $f"
done
python3 - <<'PY' || fail=1
import re, sys
text = open("README.md").read()
steps = re.split(r"^### Step ", text, flags=re.M)[1:]
if not steps:
    print("FAIL: README has no steps"); sys.exit(1)
bad = [s.splitlines()[0] for s in steps if not all(re.search(rf"^\*\*{k}:\*\*", s, re.M) for k in ("OS", "Run", "Verify", "Expect"))]
for b in bad: print(f"FAIL: step {b} lacks OS/Run/Verify/Expect")
table = [l for l in text.splitlines() if l.startswith("| ") and "@" in l and "| License |" not in l]
rows_bad = [l for l in table if not re.search(r"\| (apache-2\.0|mit|other)[^|]*\| (no|yes) \|", l)]
for r in rows_bad: print(f"FAIL: download row lacks license or gating: {r[:60]}")
if not table: print("FAIL: README has no download table")
sys.exit(1 if bad or rows_bad or not table else 0)
PY
exit $fail
