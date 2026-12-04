#!/usr/bin/env bash
# Destroys everything and checks that nothing billable of AP10 is left.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT=docs/evidencias/aws; mkdir -p "$OUT"
BUCKET=$(terraform -chdir=infra/bootstrap output -raw bucket); REGION=$(terraform -chdir=infra/bootstrap output -raw region)
tf() { terraform -chdir=infra/main output -raw "$1"; }
VPC=$(tf vpc_id)
PREV=$(kubectl config current-context 2>/dev/null || true)
aws eks update-kubeconfig --region "$REGION" --name "$(tf cluster_name)" --alias ap10
[ -z "$PREV" ] || kubectl config use-context "$PREV" >/dev/null # keep the default context
terraform -chdir=infra/edge destroy -auto-approve -var "sns_topic_arn=$(tf sns_topic_arn)" | tail -3 | tee "$OUT/f6-destroy.txt"
# The controller must remove the ALB while it still exists
kubectl --context ap10 delete namespace huellitas --ignore-not-found --timeout=600s
terraform -chdir=infra/main destroy -auto-approve | tail -3 | tee -a "$OUT/f6-destroy.txt"
terraform -chdir=infra/bootstrap destroy -auto-approve | tail -3 | tee -a "$OUT/f6-destroy.txt"
{
  echo "== Verificacion $(date)"
  echo "-- Clusters";      aws eks list-clusters --region "$REGION" --query clusters
  echo "-- ALB de la VPC"; aws elbv2 describe-load-balancers --region "$REGION" --query "LoadBalancers[?VpcId=='$VPC'].LoadBalancerName"
  echo "-- NAT AP10";      aws ec2 describe-nat-gateways --region "$REGION" --filter Name=state,Values=pending,available,deleting Name=tag:Proyecto,Values=AP10 --query "NatGateways[].NatGatewayId"
  echo "-- EBS";           aws ec2 describe-volumes --region "$REGION" --query "Volumes[].VolumeId"
  echo "-- RDS";           aws rds describe-db-instances --region "$REGION" --query "DBInstances[].DBInstanceIdentifier"
  echo "-- Snapshots RDS"; aws rds describe-db-snapshots --region "$REGION" --query "DBSnapshots[].DBSnapshotIdentifier"
  echo "-- CloudFront";    aws cloudfront list-distributions --query "DistributionList.Items[].Id"
} | tee "$OUT/f6-limpieza.txt"
