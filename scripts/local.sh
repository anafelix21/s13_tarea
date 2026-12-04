#!/usr/bin/env bash
# Same manifests as EKS, on minikube with a local PostgreSQL and random passwords.
set -euo pipefail
cd "$(dirname "$0")/.."
K="kubectl --context minikube"
for s in mascotas reservas pagos; do
  docker build -q --build-arg APP_VERSION=v1.0.0 -t huellitas-$s:v1.0.0 services/$s
  minikube image load huellitas-$s:v1.0.0
done
$K apply -f k8s/base/namespace.yaml
for s in master mascotas reservas pagos; do
  u=$s; [ $s = master ] && u=huellitas_admin
  $K -n huellitas get secret db-$s >/dev/null 2>&1 || $K -n huellitas create secret generic db-$s --from-literal=DB_USER=$u --from-literal=DB_PASSWORD="$(openssl rand -hex 16)"
done
$K -n huellitas create configmap db-init --from-file=db/init.sh --dry-run=client -o yaml | $K apply -f -
$K apply -k k8s/overlays/local
$K -n huellitas wait --for=condition=complete job/db-init --timeout=240s
for s in mascotas reservas pagos; do $K -n huellitas rollout status deploy/$s --timeout=180s; done
