#!/usr/bin/env bash
# Smoke test: the rollout is finished and the Service answers inside the cluster.
set -euo pipefail

NS="${NS:-dev}"
SVC="${SVC:-web}"

kubectl rollout status deployment/web -n "$NS" --timeout=120s
kubectl get pods -n "$NS" -o wide

# The "couldn't attach to pod" warning is harmless. The output still comes back.
out="$(kubectl run "curl-smoke-$$" --image=curlimages/curl --restart=Never --rm -i \
  -n "$NS" --command -- curl -sS "http://${SVC}" 2>&1 || true)"

if echo "$out" | grep -q "Welcome to nginx"; then
  echo "PASS: ${SVC} answered with the nginx page"
else
  echo "FAIL: no nginx page from ${SVC}"
  echo "$out"
  exit 1
fi
