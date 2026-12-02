#!/usr/bin/env bash
# STEP 2: install Argo CD and hand the deployment over to Git.
# Argo CD deploys k8s/gitops = the model server + the chat interface.
set -euo pipefail
cd "$(dirname "$0")/.."

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
# --server-side is required: the ApplicationSet CRD is too large for a
# client-side apply ("metadata.annotations: Too long").
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s

kubectl apply -f argocd/application.yaml
echo ">> waiting for Argo CD to deploy the chat interface"
until kubectl -n llm-demo get deploy/chat-ui >/dev/null 2>&1; do sleep 3; done
kubectl -n llm-demo rollout status deploy/chat-ui --timeout=300s

echo
echo "Step 2 done."
echo "  Chat UI:   kubectl -n llm-demo port-forward svc/chat-ui 8081:80   -> http://localhost:8081"
echo "  Argo CD:   kubectl -n argocd port-forward svc/argocd-server 8443:443 -> https://localhost:8443"
echo "  password:  kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
echo
echo "Now edit k8s/base/model.env, commit and push: Argo CD rolls out the change."
