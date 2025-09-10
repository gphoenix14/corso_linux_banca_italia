#!/usr/bin/env bash
# diff_run.sh — Crea una "immagine differenziale" con rsync --compare-dest
# Struttura:
#   /root/backup_lab/diffs/diff-YYYYMMDD_HHMMSS/
#     ├── [solo file nuovi/modificati rispetto a FULL]
#     ├── deleted.list      (file presenti nel FULL ma non più in SRC)
#     └── READY             (marker: diff completo e pronto per il merge)
set -euo pipefail

BASE="/root/backup_lab"
SRC="$BASE/data"
FULL="$BASE/full"
DIFFS="$BASE/diffs"
LOG="$BASE/logs/diff.log"
LOCK="$BASE/locks/diff.lock"

exec {lfd}>"$LOCK"
flock -n "$lfd" || { echo "[WARN] diff_run già in esecuzione"; exit 0; }

TS="$(date +%F_%H%M%S)"
DIFFDIR="$DIFFS/diff-$TS"
mkdir -p "$DIFFDIR"

date +"[%F %T] Inizio diff -> $DIFFDIR" | tee -a "$LOG"

# 1) Copia solo nuovi/modificati rispetto al FULL
rsync -aAXH --numeric-ids \
  --compare-dest="$FULL" \
  --info=stats1,progress2 \
  "$SRC/." "$DIFFDIR/." | tee -a "$LOG"

# 2) Manifest dei file eliminati (presenti nel FULL ma non in SRC)
FULL_LIST="$DIFFDIR/full_list.txt"
SRC_LIST="$DIFFDIR/src_list.txt"
DELETED_LIST="$DIFFDIR/deleted.list"

( cd "$FULL" && find . -type f -printf "%P\n" | sort -u ) > "$FULL_LIST"
( cd "$SRC"  && find . -type f -printf "%P\n" | sort -u ) > "$SRC_LIST"
comm -23 "$FULL_LIST" "$SRC_LIST" > "$DELETED_LIST"

# 3) Marker di pronto-merge
touch "$DIFFDIR/READY"

date +"[%F %T] Diff completato: $DIFFDIR" | tee -a "$LOG"
