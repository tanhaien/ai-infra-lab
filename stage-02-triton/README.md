# Stage 02 — NVIDIA Triton Inference Server & Dynamic Batching (`sm_61`)

Deploy **NVIDIA Triton Inference Server (`24.07-py3` / v2.48.0)** on the GPU compute node (GTX 1050 Ti 4GB), load an ONNX Runtime model (`add_sub`) onto GPU (`KIND_GPU`), enable **Dynamic Batching**, and stream internal `:8002/metrics` telemetry to Prometheus and Grafana.

## Mental Model (Feynman Analogy)

* **Model Repository (`model_repo/`):** A filing cabinet—`config.pbtxt` is the index card defining tensor contracts, while `1/model.onnx` is version `1` of the weights.
* **Triton Server:** The head chef receiving orders via HTTP (`:8000`) or gRPC (`:8001`), scheduling batches on the GPU, and publishing kitchen throughput on `:8002`.
* **Dynamic Batching:** Like a shuttle bus waiting a few milliseconds (`max_queue_delay_microseconds`) to group 4–8 passengers into one GPU execution instead of running 8 single-rider trips.

## Dynamic Batching Sequence

```mermaid
sequenceDiagram
    participant C as 16 Concurrent Clients
    participant Q as Triton Dynamic Batcher
    participant G as GTX 1050 Ti (ONNX Runtime)
    participant M as Metrics :8002 -> Grafana

    C->>Q: 16 requests (shape [1, 16])
    Note over Q: preferred_batch_size: [4, 8]<br/>max_queue_delay: 50,000 us
    Q->>G: Batch #1 (up to 8)
    G-->>Q: Output #1
    Q->>G: Batch #2 (up to 8)
    G-->>Q: Output #2
    Q-->>C: 16 responses
    G->>M: nv_inference_count=16, exec_count=2..5
```

## Key Engineering Notes

1. **ONNX IR Version Ceiling:** The ONNX Runtime backend bundled in Triton `24.07-py3` supports up to **`ir_version = 10`**. `scripts/export_add_sub.py` explicitly pins `model.ir_version = 10` (while keeping `opset = 14`) to avoid `Unsupported model IR version: 14`.
2. **No Binary Weights in Git:** `*.onnx` files are gitignored. Commit only `config.pbtxt` and the deterministic generator script (`scripts/export_add_sub.py`).
3. **Config Reloading:** Under `MODE_NONE`, editing `config.pbtxt` requires `docker restart triton` to reload model configuration and reset `:8002` counters cleanly.

## Quick Start (GPU Node)

```bash
# 1. Generate model.onnx (IR=10) into ~/triton-lab/model_repo/add_sub/1/model.onnx
python3 scripts/export_add_sub.py --out "$HOME/triton-lab/model_repo/add_sub/1/model.onnx"

# 2. Launch Triton container and wait for HTTP 200 readiness
./scripts/run-triton.sh

# 3. Verify healthcheck and run a single [1, 16] inference check
./scripts/test_infer.sh

# 4. Run 16 concurrent requests and inspect Average Batch Size from :8002
python3 scripts/bench_batching.py --host localhost --requests 16 --workers 16
```
