#!/usr/bin/env bash
# Sequential, commit-pinned archive of Hugging Face repos listed in a TSV made by mklist.py.
# CHANGE THESE:
ARCHIVE_DIR=${ARCHIVE_DIR:-$HOME/models/archive}  # where repos land, one owner__repo@commit10 folder each
LIST=${LIST:-$ARCHIVE_DIR/list.tsv}               # output of mklist.py
ARIA2C=${ARIA2C:-aria2c}                          # aria2c binary
# LFS files are checked by sha256 against the LFS oid, small files by git blob sha1.
# Never deletes anything. Writes PROVENANCE.txt and a MANIFEST.sha256 of every verified file per repo.
# Run one copy at a time; a home uplink is the bottleneck, parallel copies only split it.
set -u
mkdir -p "$ARCHIVE_DIR"
LOG=$ARCHIVE_DIR/archive-dl.log
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -c1-64; else shasum -a 256 "$1" | cut -c1-64; fi; }
sha1() { if command -v sha1sum >/dev/null; then sha1sum | cut -c1-40; else shasum -a 1 | cut -c1-40; fi; }
{
echo "start $(date)"
cur=""
while IFS=$'\t' read -r repo sha path size kind oid; do
  dir="$ARCHIVE_DIR/${repo/\//__}@${sha:0:10}"
  if [ "$repo" != "$cur" ]; then
    [ -n "$cur" ] && echo "REPO DONE $cur $(date)"
    cur=$repo; mkdir -p "$dir"; echo "REPO START $repo @ $sha"
    printf 'repo: %s\ncommit: %s\nsource: https://huggingface.co/%s/tree/%s\nfetched: %s\nverified: sha256 = LFS oid for LFS files, git blob sha1 for others\n' \
      "$repo" "$sha" "$repo" "$sha" "$(date)" > "$dir/PROVENANCE.txt"
  fi
  f="$dir/$path"; mkdir -p "$(dirname "$f")"
  verify() {
    if [ "$kind" = lfs ]; then [ "$(sha256 "$f")" = "$oid" ]
    else [ "$({ printf 'blob %d\0' "$size"; cat "$f"; } | sha1)" = "$oid" ]; fi
  }
  if [ -f "$f" ] && [ ! -f "$f.aria2" ] && verify; then echo "SKIP ok $path"; else
    "$ARIA2C" -q -x16 -s16 -k1M --file-allocation=none --continue=true --max-tries=50 --retry-wait=10 \
      -d "$(dirname "$f")" -o "$(basename "$f")" "https://huggingface.co/$repo/resolve/$sha/$path" || echo "WARN aria2c exit $? $path"
    if verify; then echo "OK $path"; else echo "FAIL hash $path"; fi
  fi
  verify && echo "$(sha256 "$f")  $path" >> "$dir/MANIFEST.sha256.tmp"
done < "$LIST"
echo "REPO DONE $cur $(date)"
for d in "$ARCHIVE_DIR"/*@*/; do
  [ -f "$d/MANIFEST.sha256.tmp" ] && sort -u -k2 "$d/MANIFEST.sha256.tmp" > "$d/MANIFEST.sha256" && rm "$d/MANIFEST.sha256.tmp"
done
echo "ALL DONE $(date)"
} >> "$LOG" 2>&1
