#!/usr/bin/env bash
# /usr/local/bin/industrial_report.sh
# Segue i log di industrial-sim.service con journalctl e filtra via AWK gli eventi non-OK.
# Output su /var/log/industrial/report.txt

set -euo pipefail

OUT_DIR="/var/log/industrial"
OUT_FILE="$OUT_DIR/report.txt"
SERVICE_NAME="industrial-sim.service"

sudo mkdir -p "$OUT_DIR" 2>/dev/null || true
# In caso il servizio giri come utente non-root e serva scrivere senza sudo, regolare i permessi:
# sudo chown root:adm "$OUT_DIR"; sudo chmod 0775 "$OUT_DIR"

# Gestione terminazione
cleanup() { echo "[$(date '+%F %T')] reporter stopped" >> "$OUT_FILE"; }
trap cleanup TERM INT

# Header file
if [ ! -s "$OUT_FILE" ]; then
  echo "# report generated: $(date '+%F %T')" >> "$OUT_FILE"
  echo "# format: <timestamp> STATUS=<status> TEMP=<°C> RPM=<rpm> MACHINE=<id>" >> "$OUT_FILE"
fi

# Segui solo d'ora in poi (--since "now") e solo il contenuto dei messaggi (-o cat)
journalctl -u "$SERVICE_NAME" -f -o cat --since "now" | \
awk '
{
  # Righe del tipo:
  # [2025-09-11 10:05:01] machine=M1 temp=97 pressure=14 rpm=1875 status=WARN note=upper_band
  ts = ""; status = ""; temp = ""; rpm = ""; machine="";
  # Timestamp tra parentesi quadre nei primi due campi
  if ($1 ~ /^\[/ && $2 ~ /:$/) { ts = substr($1,2) " " substr($2,1,length($2)-1) }
  # Estrai key=val
  for (i=1; i<=NF; i++) {
    if ($i ~ /^status=/)  { split($i,a,"="); status=a[2] }
    if ($i ~ /^temp=/)    { split($i,a,"="); temp=a[2] }
    if ($i ~ /^rpm=/)     { split($i,a,"="); rpm=a[2] }
    if ($i ~ /^machine=/) { split($i,a,"="); machine=a[2] }
  }
  if (status != "" && status != "OK") {
    printf "%s STATUS=%s TEMP=%s RPM=%s MACHINE=%s\n", ts, status, temp, rpm, machine
    fflush()
  }
}' >> "$OUT_FILE"
