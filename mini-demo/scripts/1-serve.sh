#!/usr/bin/env bash
# STEP 1: serve a small model on CPU in a local kind cluster and use it from the terminal.
set -euo pipefail
cd "$(dirname "$0")/.."
for bin in kind kubectl; do command -v "$bin" >/dev/null || { echo "missing: $bin"; exit 1; }; done

# kind needs enough inotify watches/instances, otherwise kube-proxy crashes
# with "too many open files" and pods stay Pending forever.
if [ -r /proc/sys/fs/inotify/max_user_instances ] && \
   { [ "$(cat /proc/sys/fs/inotify/max_user_instances)" -lt 512 ] || [ "$(cat /proc/sys/fs/inotify/max_user_watches)" -lt 524288 ]; }; then
  echo "Your inotify limits are too low for kind. Run this first, then retry:"
  echo "  sudo sysctl fs.inotify.max_user_watches=524288 fs.inotify.max_user_instances=512"
  exit 1
fi

if kind get clusters 2>/dev/null | grep -x llmops-demo >/dev/null; then
  echo ">> cluster llmops-demo already exists"
else
  kind create cluster --name llmops-demo
fi
# Always point kubectl at this cluster (even if the context was removed or changed).
kind export kubeconfig --name llmops-demo
kubectl cluster-info >/dev/null

kubectl apply -k k8s/base
echo ">> waiting for the model server (first start downloads ~400 MB)"
kubectl -n llm-demo rollout status deploy/llm-server --timeout=900s

echo
echo "Step 1 done. Try it from the terminal:"
echo "  kubectl -n llm-demo port-forward svc/llm-server 8080:8080 &"
echo "  ./scripts/ask.sh \"What is a 5G network slice?\""
