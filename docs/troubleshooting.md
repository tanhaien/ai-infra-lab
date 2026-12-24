# Bug Postmortems — Real-World Troubleshooting Log

Every incident below occurred hands-on while building this cluster, documented with **Symptom -> Diagnostic Command -> Root Cause -> Fix**.

---

## Incident #1: Grafana UI Shows Zero Dashboards Despite Provisioning Files Existing

* **Stage:** Stage 01 (Monitoring)
* **Symptom:** `prometheus.yml`, `dashboards.yml`, and the dashboard JSON existed on disk, yet Grafana's `/dashboards` index returned `0` dashboards.
* **Diagnostic:**
  ```bash
  docker inspect grafana --format '{{json .Mounts}}'
  # Output: []
  ```
* **Root Cause:** The initial `docker-compose.yml` omitted the `volumes` mount under the `grafana` service, so the container never saw the host provisioning directory.
* **Fix:** Mount `./grafana/provisioning:/etc/grafana/provisioning:ro` and recreate with `docker compose up -d --force-recreate grafana`.

---

## Incident #2: Dashboard Loads Correctly, but All GPU Panels Show `No data`

* **Stage:** Stage 01 (Monitoring)
* **Symptom:** Prometheus reported the GPU exporter target as `UP`, yet queries for `nvidia_gpu_utilization` and `nvidia_gpu_memory_used_bytes` returned empty series.
* **Diagnostic:**
  ```bash
  curl -s "http://localhost:9090/api/v1/label/__name__/values" | tr ',' '\n' | grep -iE "memory_used|util|temp"
  ```
* **Root Cause:** `utkuozdemir/nvidia_gpu_exporter:v2.2.0` exports metrics with the **`nvidia_smi_*`** prefix (not `nvidia_gpu_*`), and exposes utilization as `0..1` ratios (`*_ratio`).
* **Fix:** Update PromQL expressions to:
  * `nvidia_smi_memory_used_bytes / 1024 / 1024`
  * `nvidia_smi_utilization_gpu_ratio * 100`
  * `nvidia_smi_temperature_gpu`

---

## Incident #3: `PermissionError: [Errno 13]` Exporting `model.onnx` on the GPU Node

* **Stage:** Stage 02A (Triton)
* **Symptom:** Python export script failed with `Permission denied` when writing to `/home/<ctrl-user>/triton-lab/...`.
* **Root Cause:** Cross-node username mismatch—hardcoding the control plane's home path while running on the GPU node under `<gpu-user>`.
* **Fix:** Always resolve paths dynamically via `os.path.expanduser("~/...")` or `$HOME`.

---

## Incident #4: Triton 24.07 Fails with `Unsupported model IR version: 14, max supported IR version: 10`

* **Stage:** Stage 02A (Triton)
* **Symptom:** `/v2/models/add_sub/ready` returned HTTP `000` (connection refused). Foreground logs showed ONNX Runtime rejecting `model.onnx` with `UNAVAILABLE`.
* **Root Cause:** Newer `onnx` Python releases default to **`ir_version = 14`** (distinct from `opset_version = 14`), exceeding the IR `10` ceiling of ONNX Runtime inside Triton `24.07-py3` (`2.48.0`).
* **Fix:** Pin `model.ir_version = 10` before calling `onnx.save(...)` (automated in `stage-02-triton/scripts/export_add_sub.py`).

---

## Incident #5: `Conflict. The container name "/triton" is already in use`

* **Stage:** Stage 02A (Triton)
* **Symptom:** Re-running `docker run --name triton ...` failed even though `docker ps` did not list `triton`.
* **Root Cause:** A previous foreground debug container (launched without `--rm`) remained in **`Exited (1)`** state, retaining its container name and filesystem (visible via `docker ps -a`).
* **Fix:** Run `docker rm triton` before launching a clean detached container (automated in `stage-02-triton/scripts/run-triton.sh`).
