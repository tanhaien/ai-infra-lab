# Stage 00 — Docker GPU Passthrough Verification

Verify that Docker containers on the **GPU Compute Node** (NVIDIA GeForce GTX 1050 Ti 4GB, Pascal `sm_61`) can discover and access the host GPU through the **NVIDIA Container Toolkit** before deploying telemetry exporters or Triton Inference Server.

## Mental Model (Feynman Analogy)

> A standard container is a sealed room with no visibility into host hardware. Passing `--gpus all` invokes the `nvidia-container-toolkit` runtime hook, plumbing host device nodes (`/dev/nvidia0`, `/dev/nvidiactl`, `/dev/nvidia-uvm`) and driver libraries directly into the container.

## Passthrough Architecture

```mermaid
flowchart TB
    APP["Container Process\n(gpu-exporter / tritonserver)"]
    CUDA["Injected CUDA / NVML Runtime Libraries"]
    TK["nvidia-container-toolkit\n(activated via --gpus all)"]
    DEV["Host Device Nodes\n/dev/nvidia0 | /dev/nvidiactl | /dev/nvidia-uvm"]
    GPU["NVIDIA GeForce GTX 1050 Ti\n4096 MiB VRAM | Compute Capability 6.1 (sm_61)"]

    APP --> CUDA --> TK --> DEV --> GPU
```

## Verification on the GPU Node

Run `./verify-gpu.sh` or execute directly:

```bash
# 1. Confirm host driver and compute capability
nvidia-smi --query-gpu=name,driver_version,memory.total,compute_cap --format=csv

# 2. Confirm Docker GPU passthrough works
docker run --rm --gpus all nvidia/cuda:12.2.0-base-ubuntu22.04 nvidia-smi
```

## Hardware Constraints to Keep in Mind (`sm_61`)

* **Compute Capability `6.1` (Pascal):** Compatible with Triton `24.07-py3` (`min-compute-capability: 6.0`), but lacks Tensor Cores (introduced in Volta `sm_70` / Turing `sm_75`).
* **VRAM Budget (`4096 MiB`):** Avoid pre-built TensorRT engines targeting newer architectures; prioritize lightweight ONNX Runtime graphs, Dynamic Batching, and continuous VRAM telemetry.

## Completion Checklist

- [x] Host `nvidia-smi` reports `NVIDIA GeForce GTX 1050 Ti`, `4096 MiB`, `compute_cap = 6.1`.
- [x] `docker run --rm --gpus all ... nvidia-smi` succeeds without `could not select device driver`.
- [x] Hardware constraints documented for downstream serving stages.
