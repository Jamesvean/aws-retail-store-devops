#!/usr/bin/env bash
# Run as the Ubuntu operator, never as a Jenkins build.
set -euo pipefail
mode=${1:-check}
[[ "$mode" == check || "$mode" == deploy ]] || exit 2
cd "$(git rev-parse --show-toplevel)"
sudo -v
k() { sudo k3s kubectl "$@"; }
k get namespace retail-store
k get node desktop-hckc401
k apply -f "devops/kubernetes/rbac/retail-$mode.yaml"
umask 077
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
ca=$(k config view --minify --raw -o 'jsonpath={.clusters[0].cluster.certificate-authority-data}')
test -n "$ca"
token=$(k create token "jenkins-retail-$mode" -n retail-store --duration=1h)
cat > "$tmp" <<CFG
apiVersion: v1
kind: Config
clusters:
- name: local
  cluster:
    server: https://127.0.0.1:6443
    certificate-authority-data: $ca
users:
- name: retail
  user:
    token: $token
contexts:
- name: retail
  context:
    cluster: local
    user: retail
    namespace: retail-store
current-context: retail
CFG
unset token
sudo install -d -m 0750 -o root -g jenkins /etc/jenkins-retail
dest=/etc/jenkins-retail/$mode.yaml
sudo install -m 0640 -o root -g jenkins "$tmp" "$dest"
sudo -u jenkins env KUBECONFIG="$dest" kubectl get deployments -n retail-store
echo "Access prepared for $mode. Renew with this script when the token expires."
