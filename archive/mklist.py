#!/usr/bin/env python3
"""Print one TSV row per file of each Hugging Face repo, pinned to the repo's current commit.

Usage: python3 mklist.py owner/repo [owner/repo ...] > list.tsv
Columns: repo, commit, path, size, kind (lfs or git), expected hash (LFS sha256 or git blob sha1).
"""
import json
import sys
import urllib.request

for repo in sys.argv[1:]:
    info = json.load(urllib.request.urlopen(f"https://huggingface.co/api/models/{repo}?blobs=true"))
    for item in info["siblings"]:
        lfs = item.get("lfs")
        kind, oid = ("lfs", lfs["sha256"]) if lfs else ("git", item["blobId"])
        print(repo, info["sha"], item["rfilename"], item["size"], kind, oid, sep="\t")
