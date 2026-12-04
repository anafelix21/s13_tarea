#!/usr/bin/env bash
# Failure test: drains one node while a curl loop checks the service.
set -uo pipefail
cd "$(dirname "$0")/.."
OUT=docs/evidencias/aws; K="kubectl --context ap10"; LOG=$(mktemp)
( while true; do curl -s -m 5 -o /dev/null -w '%{http_code}\n' "$BASE_URL/api/reservas"; sleep 0.3; done ) > "$LOG" & LOOP=$!
NODE=$($K get nodes -o jsonpath='{.items[0].metadata.name}')
trap 'kill $LOOP 2>/dev/null; $K uncordon "$NODE"' EXIT
$K drain "$NODE" --ignore-daemonsets --delete-emptydir-data --timeout=300s 2>&1 | tail -15 | tee "$OUT/b-drain.txt"
sleep 20; kill $LOOP 2>/dev/null
{ echo "Respuestas durante el drain:"; sort "$LOG" | uniq -c; } | tee -a "$OUT/b-drain.txt"
