#!/usr/bin/env bash
# STEP 3: Prometheus + Grafana, scraping llama.cpp's /metrics endpoint.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v helm >/dev/null || { echo "missing: helm"; exit 1; }

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo update >/dev/null
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace --wait --timeout 10m
kubectl apply -f monitoring/podmonitor.yaml

GPASS=$(kubectl -n monitoring get secret monitoring-grafana -o jsonpath='{.data.admin-password}' | base64 -d)

echo
echo "Step 3 done."
echo "  Grafana:   kubectl -n monitoring port-forward svc/monitoring-grafana 3001:80 &   -> http://localhost:3001"
echo "  login:     admin / $GPASS"
echo "  dashboard: import monitoring/grafana-dashboard.json (or run the curl command in the README)"
