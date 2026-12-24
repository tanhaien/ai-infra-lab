#!/usr/bin/env bash
set -euo pipefail

echo "==> [1/2] Host GPU info"
nvidia-smi --query-gpu=name,driver_version,memory.total,compute_cap --format=csv

echo "==> [2/2] Docker GPU passthrough check"
docker run --rm --gpus all nvidia/cuda:12.2.0-base-ubuntu22.04 nvidia-smi
