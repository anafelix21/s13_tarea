#!/usr/bin/env bash
# Provokes the ALB 5XX alarm: pagos without pods returns 503. Restores it at the end.
set -uo pipefail
K="kubectl --context ap10 -n huellitas"
trap '$K scale deploy/pagos --replicas=2' EXIT
$K scale deploy/pagos --replicas=0
$K wait --for=delete pod -l app=pagos --timeout=120s
for i in $(seq 90); do curl -s -o /dev/null -w '%{http_code} ' "$BASE_URL/api/pagos"; sleep 1; done; echo
