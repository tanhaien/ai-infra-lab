# 2026-12-24 — Stage 02A & 02B: Triton Inference Server + Dynamic Batching

## Objectives
- [x] Build a minimal Triton Model Repository for `add_sub` (ONNX Runtime backend, `dims: [16]`, `KIND_GPU`).
- [x] Run `nvcr.io/nvidia/tritonserver:24.07-py3` on the GTX 1050 Ti (`sm_61`) and pass HTTP `200` readiness checks.
- [x] Verify live inference via `POST /v2/models/add_sub/infer`.
- [x] Enable `dynamic_batching` (`preferred_batch_size: [4, 8]`, `max_queue_delay_microseconds: 50000`).
- [x] Scrape Triton `:8002/metrics` into Prometheus and add Panel 4 (`Triton Avg Batch Size`) to Grafana.

## Benchmark Results (Stage 02B — Dynamic Batching)
- Configuration: `max_batch_size: 8`, `preferred_batch_size: [4, 8]`, `max_queue_delay_microseconds: 50000`, `16` concurrent requests / `16` workers.
- Latency & Throughput: `total = 23.4 ms`, `p50 = 16.8 ms`, `p95 = 19.9 ms`, `max = 20.6 ms`.
- Batching Telemetry (`:8002/metrics`): `delta_count = 16`, `delta_exec = 3`, `avg_batch_size = 5.33`, `avg_queue = 6.75 ms`, `avg_compute = 0.10 ms`.

## Incidents & Lessons Learned
1. **Lightweight ONNX Generation:** Instead of installing heavy PyTorch on the GPU host, building the identity graph directly with `numpy + onnx` in an isolated venv is faster and cleaner.
2. **Portable Paths:** Always use `$HOME` / `os.path.expanduser("~")` across multi-node setups rather than hardcoding usernames.
3. **ONNX IR vs Opset:** `opset_version` defines operator semantics, while `ir_version` defines the protobuf graph format—Triton `24.07-py3` (`2.48.0`) caps at `ir_version = 10`.
4. **Docker Container Lifecycle:** Stopped containers (`Exited`) still lock their `--name`; run `docker rm` before recreating.

> **Feynman Takeaway:** Dynamic Batching acts like a shuttle bus waiting a few milliseconds (`max_queue_delay`) to fill 4–8 seats per GPU run instead of dispatching 8 separate single-passenger trips.

## Next Steps
- [x] Run `make bench-triton` to log `p50`, `p95`, `exec_count`, and `avg_batch_size` metrics.
- [ ] Add Panel 5 (`Queue Wait vs Compute Latency`) to Grafana.
- [ ] Start **Stage 02C**: 4GB VRAM ceiling stress test and thermal throttling observation.
