#!/usr/bin/env bash
set -euo pipefail

# Run on the GPU compute node to expose nvidia_smi_* metrics on port 9835
docker rm -f gpu-exporter 2>/dev/null || true
docker run -d \
  --name gpu-exporter \
  --restart unless-stopped \
  --gpus all \
  -p 9835:9835 \
  utkuozdemir/nvidia_gpu_exporter:latest

echo "==> Checking local metrics endpoint"
sleep 2
curl -s http://localhost:9835/metrics | grep -E "^nvidia_smi_(memory_used_bytes|memory_total_bytes|temperature_gpu|utilization_gpu_ratio)" | head -n 10
