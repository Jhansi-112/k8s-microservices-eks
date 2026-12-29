#!/usr/bin/env bash
# Delete the cluster and check that nothing is left. Run this the same day.
set -euo pipefail

CLUSTER="${CLUSTER:-devops-eks}"
REGION="${REGION:-ap-south-1}"
HERE="$(cd "$(dirname "$0")" && pwd)"

# Delete Services first so AWS removes the load balancer too.
kubectl delete svc --all -n dev --ignore-not-found || true

# --disable-nodegroup-eviction: the drain timed out once ("pods are unevictable").
# Use it only for teardown of a throwaway cluster.
eksctl delete cluster --name "$CLUSTER" --region "$REGION" --disable-nodegroup-eviction --wait

"$HERE/verify-clean.sh"
