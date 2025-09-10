#!/usr/bin/env bash
# ipv4_ping.sh — Valida un IPv4 con regex e fa ping solo se valido.
# Uso:
#   ./ipv4_ping.sh 192.168.1.10
# Opzioni ping personalizzabili via variabili d'ambiente:
#   COUNT=<n>  (default 4)     es: COUNT=3 ./ipv4_ping.sh 1.1.1.1
#   TIMEOUT=<s> (default 2)    es: TIMEOUT=1 ./ipv4_ping.sh 8.8.8.8

set -euo pipefail

ProgName=${0##*/}

usage() {
  cat <<USAGE
Uso:
  $ProgName <IPv4>

Esempi:
  $ProgName 192.168.1.10
  COUNT=3 TIMEOUT=1 $ProgName 8.8.8.8

Nota:
  - Valida IPv4 con regex "stretta": ogni ottetto 0..255
    senza zeri iniziali (consentito solo "0").
USAGE
}

# Parametri ping (personalizzabili)
COUNT="${COUNT:-4}"
TIMEOUT="${TIMEOUT:-2}"

# Regex IPv4 "stretta" (no leading zero su numeri > 0):
#  Ottetto: 25[0-5] | 2[0-4][0-9] | 1[0-9]{2} | [1-9][0-9]? | 0
#  Interi: 0..255, vieta 01, 001, ecc. (consente solo "0" oppure numeri senza zero iniziale).
IPV4_REGEX='^((25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]?|0)\.){3}(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9][0-9]?|0)$'

# Controlli di base
if [[ $# -ne 1 ]]; then
  echo "Errore: specificare esattamente un IPv4." >&2
  usage
  exit 2
fi

IP="$1"

# Verifica presenza ping
if ! command -v ping >/dev/null 2>&1; then
  echo "Errore: comando 'ping' non trovato nel PATH." >&2
  exit 127
fi

# Validazione con regex bash
if [[ "$IP" =~ $IPV4_REGEX ]]; then
  echo "IPv4 valido: $IP"
  echo "Eseguo ping IPv4 (-c $COUNT -W $TIMEOUT)…"
  # Forza IPv4 con -4 (iputils recente); su sistemi dove non esiste -4, rimuoverlo.
  if ping -4 -c "$COUNT" -W "$TIMEOUT" -- "$IP"; then
    echo "Ping riuscito."
    exit 0
  else
    echo "Ping fallito (host irraggiungibile o timeout)." >&2
    exit 1
  fi
else
  echo "IPv4 NON valido: '$IP' (formato atteso: a.b.c.d con ottetti 0..255, senza zeri iniziali)." >&2
  exit 3
fi

