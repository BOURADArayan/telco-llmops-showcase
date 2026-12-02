#!/usr/bin/env bash
# Sends one question to the OpenAI-compatible endpoint exposed by llama.cpp.
# Usage: ./scripts/ask.sh "your question"   (needs a port-forward on 8080)
set -euo pipefail
Q="${1:-Explain Kubernetes in one sentence.}"
URL="${LLM_URL:-http://localhost:8080}"

# Wait up to 30 s for the server (the port-forward may still be starting).
for _ in $(seq 1 30); do
  curl -sf "$URL/health" >/dev/null 2>&1 && break
  sleep 1
done
if ! curl -sf "$URL/health" >/dev/null 2>&1; then
  echo "The model server is not reachable at $URL."
  echo "Start the port-forward first:  kubectl -n llm-demo port-forward svc/llm-server 8080:8080 &"
  exit 1
fi

BODY=$(python3 -c 'import json,sys; print(json.dumps({"messages":[{"role":"user","content":sys.argv[1]}],"max_tokens":200,"temperature":0.3}))' "$Q")
RESP=$(curl -s "$URL/v1/chat/completions" -H "Content-Type: application/json" -d "$BODY")

printf '%s' "$RESP" | python3 -c '
import json, sys
raw = sys.stdin.read()
try:
    r = json.loads(raw)
    print(r["choices"][0]["message"]["content"].strip())
    t = r.get("timings", {})
    if "predicted_per_second" in t:
        print("\n[%.1f tokens/s]" % t["predicted_per_second"])
except (ValueError, KeyError, IndexError):
    print("Unexpected answer from the server:\n" + (raw or "(empty)"))
    sys.exit(1)
'
