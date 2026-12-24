#!/usr/bin/env bash
set -euo pipefail

MODEL_REPO="${1:-$HOME/triton-lab/model_repo}"

echo "==> Recreating Triton container with model repo: ${MODEL_REPO}"
docker rm -f triton 2>/dev/null || true

docker run -d \
  --name triton \
  --restart unless-stopped \
  --gpus all \
  -p 8000:8000 -p 8001:8001 -p 8002:8002 \
  -v "${MODEL_REPO}:/models" \
  nvcr.io/nvidia/tritonserver:24.07-py3 \
  tritonserver --model-repository=/models

echo "==> Waiting for Triton readiness..."
for _ in $(seq 1 20); do
  if [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8000/v2/health/ready)" = "200" ]; then
    echo "OK: Triton server is READY (HTTP 200)"
    curl -s -o /dev/null -w "add_sub ready=%{http_code}\n" http://localhost:8000/v2/models/add_sub/ready
    exit 0
  fi
  sleep 1
done

echo "ERROR: Triton did not become ready in time. Last logs:"
docker logs --tail 30 triton
exit 1
