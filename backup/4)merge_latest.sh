#!/usr/bin/env bash
# merge_latest.sh — Dopo 2 minuti merge dell'ultima immagine differenziale nel FULL
# Criteri:
#   - Considera solo diff con marker READY
#   - Età >= 120s per evitare sovrapposizione con diff in corso
#   - Dopo merge crea marker MERGED
set -euo pipefail

BASE="/root/backup_lab"
FULL="$BASE/full"
DIFFS="$BASE/diffs"
LOG="$BASE/logs/merge.log"
LOCK="$BASE/locks/merge.lock"

exec {lfd}>"$LOCK"
flock -n "$lfd" || { echo "[WARN] merge_latest già in esecuzione"; exit 0; }

now="$(date +%s)"
CANDIDATES=($(ls -1d "$DIFFS"/diff-* 2>/dev/null | sort)) || true

pick=""
for d in "${CANDIDATES[@]:-}"; do
  [ -f "$d/READY" ] || continue
  [ -f "$d/MERGED" ] && continue
  # età in secondi
  mtimesec=$(stat -c %Y "$d")
  age=$(( now - mtimesec ))
  if [ "$age" -ge 120 ]; then
    pick="$d"
  fi
done

if [ -z "${pick:-}" ]; then
  echo "$(date +[%F\ %T]) Nessun differenziale eligibile per il merge" | tee -a "$LOG"
  exit 0
fi

echo "$(date +[%F\ %T]) Merge di: $pick -> $FULL" | tee -a "$LOG"

# 1) Unisci nuovi/modificati nel FULL
rsync -aAXH --numeric-ids \
  --info=stats1,progress2 \
  "$pick/." "$FULL/." | tee -a "$LOG"

# 2) (Opzionale) Applica cancellazioni registrate nel manifest
#    Se vuoi che il FULL rispecchi anche i file eliminati dalla SRC,
#    decommenta il blocco seguente.
# if [ -s "$pick/deleted.list" ]; then
#   echo "$(date +[%F\ %T]) Applico cancellazioni da $pick/deleted.list" | tee -a "$LOG"
#   while IFS= read -r rel; do
#     [ -n "$rel" ] || continue
#     target="$FULL/$rel"
#     if [ -e "$target" ]; then
#       rm -f -- "$target"
#     fi
#   done < "$pick/deleted.list"
# fi

# 3) Marca come già mergiato
touch "$pick/MERGED"
echo "$(date +[%F\ %T]) Merge completato: $pick" | tee -a "$LOG"
