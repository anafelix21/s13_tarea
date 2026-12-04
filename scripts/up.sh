#!/usr/bin/env bash
# Creates everything from zero: state bucket, infrastructure, images, application and CloudFront.
set -euo pipefail
cd "$(dirname "$0")/.."
START=$(date +%s)
terraform -chdir=infra/bootstrap init -input=false
terraform -chdir=infra/bootstrap apply -auto-approve
BUCKET=$(terraform -chdir=infra/bootstrap output -raw bucket); REGION=$(terraform -chdir=infra/bootstrap output -raw region)
BACKEND="-backend-config=bucket=$BUCKET -backend-config=region=$REGION"
terraform -chdir=infra/main init -input=false -reconfigure $BACKEND
terraform -chdir=infra/main apply -auto-approve
tf() { terraform -chdir=infra/main output -raw "$1"; }
REG=$(tf ecr_registry); CLUSTER=$(tf cluster_name)
PREV=$(kubectl config current-context 2>/dev/null || true)
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER" --alias ap10
[ -z "$PREV" ] || kubectl config use-context "$PREV" >/dev/null # keep the default context
K="kubectl --context ap10"

# Windows Credential Manager rejects long ECR tokens: keep it in a temporary config
DOCKER_CONFIG=$(mktemp -d); export DOCKER_CONFIG
trap 'rm -rf "$DOCKER_CONFIG"' EXIT
AUTH=$(printf 'AWS:%s' "$(aws ecr get-login-password --region "$REGION" | tr -d '\r\n')" | base64 -w0)
(umask 077; printf '{"auths":{"%s":{"auth":"%s"}}}' "$REG" "$AUTH" > "$DOCKER_CONFIG/config.json")
for s in mascotas reservas pagos; do
  aws ecr describe-images --region "$REGION" --repository-name huellitas-$s --image-ids imageTag=v1.0.1 >/dev/null 2>&1 && continue
  docker build --platform linux/amd64 --provenance=false --build-arg APP_VERSION=v1.0.1 -t "$REG/huellitas-$s:v1.0.1" services/$s
  docker push "$REG/huellitas-$s:v1.0.1"
done

$K apply -f k8s/base/namespace.yaml
$K -n huellitas create configmap db-init --from-file=db/init.sh --dry-run=client -o yaml | $K apply -f -
PL=$(aws ec2 describe-managed-prefix-lists --region "$REGION" --filters Name=prefix-list-name,Values=com.amazonaws.global.cloudfront.origin-facing --query 'PrefixLists[0].PrefixListId' --output text | tr -d '\r')
$K kustomize k8s/overlays/eks | sed -E "s#image: huellitas-(mascotas|reservas|pagos):#image: $REG/huellitas-\1:#; s#DB_HOST_VALUE#$(tf db_host)#; s#AWS_REGION_VALUE#$REGION#; s#DB_MASTER_SECRET#$(tf db_master_secret)#; s#CLOUDFRONT_PREFIX_LIST#$PL#; s#ALUMNO_TAG#$(tf alumno)#" | $K apply -f -
$K -n huellitas wait --for=condition=complete job/db-init --timeout=300s
for s in mascotas reservas pagos; do $K -n huellitas rollout status deploy/$s --timeout=300s; done
for _ in $(seq 60); do
  [ "$(aws elbv2 describe-load-balancers --region "$REGION" --names huellitas-alb --query 'LoadBalancers[0].State.Code' --output text 2>/dev/null | tr -d '\r')" = active ] && break
  sleep 10
done

terraform -chdir=infra/edge init -input=false -reconfigure $BACKEND
terraform -chdir=infra/edge apply -auto-approve -var "sns_topic_arn=$(tf sns_topic_arn)"
echo "Tienda:        $(terraform -chdir=infra/edge output -raw url)"
echo "AWS_ROLE_ARN:  $(tf github_role_arn)"
echo "Tiempo total:  $(( ($(date +%s) - START) / 60 )) min"
