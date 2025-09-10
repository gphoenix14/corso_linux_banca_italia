#!/usr/bin/env bash
# full_init.sh — Backup completo iniziale con cp
set -euo pipefail

BASE="/root/backup_lab"
SRC="$BASE/data"
FULL="$BASE/full"
LOG="$BASE/logs/full_init.log"
LOCK="$BASE/locks/full.lock"

exec {lfd}>"$LOCK"
flock -n "$lfd" || { echo "[WARN] full_init già in esecuzione"; exit 0; }

date +"[%F %T] Inizio full" | tee -a "$LOG"

# Pulisci il full e ricopia tutto (cp richiesto dall'esercizio)
rm -rf "$FULL"
mkdir -p "$FULL"
cp -a "$SRC/." "$FULL/"

date +"[%F %T] Full completato in $FULL" | tee -a "$LOG"

#Esegui una volta
#chmod +x /root/backup_lab/full_init.sh
#/root/backup_lab/full_init.sh
