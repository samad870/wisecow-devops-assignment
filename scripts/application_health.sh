#!/usr/bin/env bash
set -euo pipefail
URL=${1:-http://localhost:30499/}
LOG_FILE=${LOG_FILE:-./application_health.log}
TIMEOUT=${TIMEOUT:-10}
log() { printf '[%s] %s\n' "$(date '+%F %T %Z')" "$*" | tee -a "$LOG_FILE"; }
args=(--silent --show-error --location --max-redirs 5 --max-time "$TIMEOUT" --output /dev/null --write-out '%{http_code}')
if [[ -n "${CA_CERT:-}" ]]; then args+=(--cacert "$CA_CERT"); fi
if code=$(curl "${args[@]}" -- "$URL"); then
  if [[ "$code" =~ ^2[0-9][0-9]$ ]]; then
    log "UP: HTTP $code"
    exit 0
  fi
  log "DOWN: HTTP $code"
else
  log "DOWN: connection or TLS failure (HTTP ${code:-000})"
fi
exit 1
