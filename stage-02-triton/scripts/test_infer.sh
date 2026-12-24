#!/usr/bin/env bash
set -euo pipefail

HOST="${1:-localhost}"

echo "==> Checking readiness on ${HOST}:8000"
curl -s -o /dev/null -w "health=%{http_code}\n" "http://${HOST}:8000/v2/health/ready"
curl -s -o /dev/null -w "model=%{http_code}\n" "http://${HOST}:8000/v2/models/add_sub/ready"

echo "==> Sending sample inference request [1, 16]"
curl -s -X POST "http://${HOST}:8000/v2/models/add_sub/infer" \
  -H "Content-Type: application/json" \
  -d '{
    "inputs": [{
      "name": "INPUT0",
      "shape": [1, 16],
      "datatype": "FP32",
      "data": [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16]
    }]
  }'
echo ""
