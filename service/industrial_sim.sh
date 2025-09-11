#!/usr/bin/env bash
# /usr/local/bin/industrial_sim.sh
# Simulatore di macchina industriale: emette un log/secondo su stdout (catturato da journal).
# Parametri configurabili via env:
#   SIM_MACHINE   (default: M1)
#   SIM_INTERVAL  (secondi, default: 1)

set -euo pipefail

: "${SIM_MACHINE:=M1}"
: "${SIM_INTERVAL:=1}"

RUNNING=true
on_term() {
  echo "[$(date '+%F %T')] machine=$SIM_MACHINE event=shutdown status=OK note=received_SIGTERM"
  RUNNING=false
}
trap on_term TERM INT

echo "[$(date '+%F %T')] machine=$SIM_MACHINE event=startup status=OK note=boot"

while $RUNNING; do
  ts="$(date '+%F %T')"

  # Telemetrie intere per robustezza; range indicativi
  temp=$(( 60 + RANDOM % 61 ))       # 60..120 °C
  pressure=$(( 10 + RANDOM % 11 ))   # 10..20 bar
  rpm=$(( 1200 + RANDOM % 901 ))     # 1200..2100 rpm

  status="OK"
  note="nominal"

  # Soglie semplici: WARN sopra 95°C o sopra 1800 rpm, ALARM sopra 105°C o sopra 2000 rpm
  if (( temp > 105 || rpm > 2000 )); then
    status="ALARM"; note="threshold_exceeded"
  elif (( temp > 95 || rpm > 1800 )); then
    status="WARN"; note="upper_band"
  fi

  echo "[$ts] machine=$SIM_MACHINE temp=$temp pressure=$pressure rpm=$rpm status=$status note=$note"

  sleep "${SIM_INTERVAL}"
done

echo "[$(date '+%F %T')] machine=$SIM_MACHINE event=terminated status=OK note=clean_exit"
