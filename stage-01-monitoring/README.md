# Stage 01 — Monitoring Stack (Prometheus + Grafana Provisioning-as-Code)

The observability plane runs on a dedicated **Control Plane** host, isolated from the **GPU Compute Node**, communicating over a private **Tailscale** mesh. All Grafana data sources and dashboards are declaratively provisioned via code—zero manual UI clicks required.

## Telemetry Dataflow

```mermaid
flowchart LR
    EXP["gpu-node:9835\nutkuozdemir/nvidia_gpu_exporter\n(nvidia_smi_*)"] -->|Tailscale 5s| PROM["control-node:9090\nPrometheus"]
    TRI["gpu-node:8002\nTriton Metrics\n(nv_inference_*)"] -->|Tailscale 5s| PROM
    PROM -->|http://prom:9090| GRAF["control-node:3000\nGrafana (Provisioned)"]
    GRAF -->|SSH -L 3000:127.0.0.1:3000| UI["Workstation Browser"]
```

## Configuration Contract

| File | Purpose | Critical Seam |
| :--- | :--- | :--- |
| `docker-compose.yml` | Runs `prom` (`:9090`) and `grafana` (`:3000`) | Mounts `./grafana/provisioning:/etc/grafana/provisioning:ro` |
| `prometheus.yml.template` | Scrape config template rendered via `Makefile` | Substitutes `__GPU_NODE_IP__` and `__GPU_NODE_HOST__` from `.env` |
| `grafana/provisioning/datasources/prometheus.yml` | Provisions default Prometheus data source | `url: http://prom:9090`, `uid: prom-gpu-lab` |
| `grafana/provisioning/dashboards/dashboards.yml` | Points Grafana file provider to JSON dashboards | `folder: GPU Lab`, `path: /etc/grafana/provisioning/dashboards` |
| `grafana/provisioning/dashboards/gpu-node.json` | 4 real-time panels (VRAM, Util, Temp, Batch Size) | Every target binds `"uid": "prom-gpu-lab"` |

## Core PromQL Queries

* **VRAM Used (MiB):** `nvidia_smi_memory_used_bytes / 1024 / 1024`
* **GPU Compute Utilization (%):** `nvidia_smi_utilization_gpu_ratio * 100`
* **Memory Controller Utilization (%):** `nvidia_smi_utilization_memory_ratio * 100`
* **GPU Temperature (°C):** `nvidia_smi_temperature_gpu`
* **Triton Average Batch Size (1m rolling window):**
  ```promql
  sum(rate(nv_inference_count{model="add_sub"}[1m]))
  /
  clamp_min(sum(rate(nv_inference_exec_count{model="add_sub"}[1m])), 1e-9)
  ```

## Deployment & Verification

```bash
# 1. Render prometheus.yml from template and deploy via Make (from repo root)
make deploy-monitoring

# 2. Verify Grafana provisioning volume mount (must not be [])
docker inspect grafana --format '{{json .Mounts}}'

# 3. Verify all Prometheus scrape targets report UP
make check-targets

# 4. Open SSH tunnel from workstation to view Grafana locally
ssh -N -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 <control-node>
# Open http://localhost:3000/d/gpu-node-overview
```
