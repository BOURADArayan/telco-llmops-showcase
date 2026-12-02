#!/usr/bin/env bash
# Sends one question to the OpenAI-compatible endpoint exposed by llama.cpp.
set -euo pipefail
Q="${1:-Explain Kubernetes in one sentence.}"
URL="${LLM_URL:-http://localhost:8080}"
curl -s "$URL/v1/chat/completions" -H "Content-Type: application/json" -d "$(cat <<JSON
{"messages":[{"role":"user","content":$(printf '%s' "$Q" | python3 -c 'import json,sys;print(json.dumps(sys.stdin.read()))')}],
 "max_tokens":200,"temperature":0.3}
JSON
)" | python3 -c 'import json,sys;r=json.load(sys.stdin);print(r["choices"][0]["message"]["content"].strip());t=r.get("timings",{});print("\n[%.1f tokens/s]"%t["predicted_per_second"]) if "predicted_per_second" in t else None'
