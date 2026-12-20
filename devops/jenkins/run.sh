#!/usr/bin/env bash
set -euo pipefail
mode=${1:-check}
[[ "$mode" == check || "$mode" == deploy ]] || exit 2
export KUBECONFIG="/etc/jenkins-retail/$mode.yaml"
test -r "$KUBECONFIG" || { echo "Run access.sh $mode as the operator first"; exit 1; }
ns=retail-store
chart=src/app/chart
values=devops/helm/values-k3s.yaml
k() { kubectl -n "$ns" "$@"; }
h() { helm -n "$ns" "$@"; }
for tool in kubectl helm curl python3; do command -v "$tool"; done
k get deployments
helm dependency build "$chart" --skip-refresh
helm lint "$chart" -f "$values"
images=$(helm template retail-store "$chart" -n "$ns" -f "$values" | awk '$1=="image:" {gsub(/"/,"",$2); print $2}')
for s in ui catalog cart orders checkout; do
  grep -Ex "ghcr[.]io/jamesvean/retail-$s:sha-[0-9a-f]{40}" <<< "$images"
done
verify() {
  for d in ui carts catalog orders checkout; do
    k rollout status "deployment/$d" --timeout=120s || return 1
    live=$(k get "deployment/$d" -o 'jsonpath={.spec.template.spec.containers[0].image}') || return 1
    service=$d
    if [[ "$d" == carts ]]; then service=cart; fi
    expected=$(grep -F "ghcr.io/jamesvean/retail-$service:" <<< "$images") || return 1
    [[ "$live" == "$expected" ]] || { echo "$d image mismatch"; return 1; }
  done
  ip=$(k get svc ui -o 'jsonpath={.spec.clusterIP}') || return 1
  [[ "$ip" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || return 1
  for path in /actuator/health/readiness /; do
    code=$(curl --noproxy '*' -sS --retry 3 --max-time 10 -o /dev/null -w '%{http_code}' "http://$ip$path") || return 1
    echo "$path HTTP $code"
    [[ "$code" == 200 ]] || return 1
  done
}
if [[ "$mode" == check ]]; then verify; exit 0; fi
previous=$(h status retail-store -o json | python3 -c 'import json,sys; r=json.load(sys.stdin); assert r["info"]["status"]=="deployed"; print(int(r["version"]))')
if ! h upgrade retail-store "$chart" -f "$values" --wait --timeout 8m --rollback-on-failure; then
  echo "Upgrade failed. Check Helm history for rollback status."
  exit 1
fi
if ! verify; then
  echo "Verification failed. Restoring revision $previous"
  h rollback retail-store "$previous" --wait --timeout 8m
  exit 1
fi
h history retail-store --max 3
