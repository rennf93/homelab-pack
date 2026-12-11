#!/usr/bin/env bash
# Re-check every archived repo against its MANIFEST.sha256. Run it on a schedule to catch silent corruption.
# CHANGE THESE:
ARCHIVE_DIR=${ARCHIVE_DIR:-$HOME/models/archive}
# Weekly from cron: 0 4 * * 0 ARCHIVE_DIR=$HOME/models/archive bash $HOME/pack/archive/verify.sh >> $HOME/models/verify.log 2>&1
set -u
bad=0
for d in "$ARCHIVE_DIR"/*@*/; do
  [ -f "$d/MANIFEST.sha256" ] || continue
  if (cd "$d" && { command -v sha256sum >/dev/null && sha256sum -c --quiet MANIFEST.sha256 || shasum -a 256 -c --quiet MANIFEST.sha256; }); then
    echo "OK   $d"
  else
    echo "BAD  $d"; bad=1
  fi
done
[ -n "$(ls -d "$ARCHIVE_DIR"/*@*/ 2>/dev/null)" ] || { echo "no archived repos in $ARCHIVE_DIR"; exit 1; }
exit $bad
