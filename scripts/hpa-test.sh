#!/usr/bin/env bash
# Usage: BASE_URL=https://xxxx.cloudfront.net scripts/hpa-test.sh [output-dir]
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=${1:-docs/evidencias/aws}; CTX=${CTX:-ap10}; K="kubectl --context $CTX -n huellitas"; mkdir -p "$OUT"
$K get hpa reservas -w > "$OUT/f6-hpa-watch.txt" & WATCH=$!
trap 'kill $WATCH 2>/dev/null || true' EXIT
docker run --rm -i ${DOCKER_ARGS:-} -e BASE_URL="$BASE_URL" grafana/k6 run --quiet --no-color - < load-test/reservas.js > "$OUT/f6-k6.txt" 2>&1 || echo "k6: umbral no cumplido"
for _ in $(seq 60); do sleep 10; [ "$($K get deploy reservas -o jsonpath='{.status.replicas}')" = 2 ] && break; done
sleep 16; cat "$OUT/f6-hpa-watch.txt" "$OUT/f6-k6.txt"
