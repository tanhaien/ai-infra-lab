# System Architecture & Hardware Notes

## 1. Why Separate the Monitoring Plane?

> **Feynman Analogy:** You never bolt an aircraft's flight data recorder directly onto an engine that might overheat. Keeping Prometheus and Grafana off the GPU node ensures you still capture the final VRAM spike and temperature ramp even if the GPU host OOMs or hangs.

* **Zero Resource Contention:** Prometheus and Grafana consume background CPU/RAM; offloading them leaves the GPU node dedicated strictly to inference workloads.
* **Fault Survivability:** If the GPU host goes down, Prometheus immediately records the `up -> down` state transition and preserves historical telemetry.
* **Private Mesh Networking:** Scrape traffic flows over a private **Tailscale** network (`100.x.y.z`), avoiding public port exposure on LAN/WAN interfaces.

---

## 2. Node Topology & Ports

| Node Role | User | Primary Hardware | Exposed Services |
| :--- | :--- | :--- | :--- |
| **GPU Compute Node** (`<GPU_NODE_IP>`) | `<gpu-user>` | NVIDIA GTX 1050 Ti 4GB (`sm_61`, Pascal) | `:9835` (`gpu-exporter`), `:8000` (Triton HTTP), `:8001` (gRPC), `:8002` (Triton Metrics) |
| **Control & Monitoring Plane** | `<ctrl-user>` | Linux Host + Docker Compose | `:9090` (Prometheus), `:3000` (Grafana) |
| **Client Workstation** | local | Browser over SSH Tunnel (`-L 3000:127.0.0.1:3000`) | `http://localhost:3000` |

---

## 3. GTX 1050 Ti (`sm_61`) Hardware Constraints

1. **Compute Capability `6.1` (Pascal):**
   * Supported by Triton `24.07-py3` (`2.48.0`, `min-compute-capability: 6.0`).
   * **No Tensor Cores** (introduced in `sm_70`/`sm_75`): focus optimization on ONNX Runtime execution, Dynamic Batching, and memory-aware quantization rather than FP16 Tensor Core kernels.
2. **Strict 4096 MiB VRAM Budget:**
   * Triton's default memory pools (`cuda_memory_pool_byte_size = 64 MiB`, `pinned_memory_pool = 256 MiB`) plus CUDA context overhead consume baseline VRAM before models even load.
   * Monitor `nvidia_smi_memory_used_bytes` continuously when scaling model size or batch size.
3. **NVML Power Telemetry:**
   * Certain GTX 1050 Ti mobile/desktop drivers report `0` for `power_usage` / `power_limit`. Triton's NVML warning at startup is benign and expected.

---

## 4. Three Critical Seams in Grafana Provisioning

```mermaid
flowchart TD
    A["docker-compose.yml\n./grafana/provisioning:/etc/grafana/provisioning:ro"] -->|1. Read-only mount| B["datasources/prometheus.yml\nuid: prom-gpu-lab\nurl: http://prom:9090"]
    A -->|1. Read-only mount| C["dashboards/dashboards.yml\npath: /etc/grafana/provisioning/dashboards"]
    C -->|2. Auto-load JSON| D["dashboards/gpu-node.json\ndatasource.uid = prom-gpu-lab"]
    B -.->|3. Exact UID match| D
```

Breaking **any single seam** (missing bind mount, unreachable Docker service URL `http://prom:9090`, or mismatched `datasource.uid`) produces either an empty dashboard list or `No data` panels.
