# 2026-12-23 — Stage 01: Off-Node Monitoring Stack (Prometheus + Grafana Provisioning)

## Objectives
- [x] Separate the monitoring plane onto the control host and scrape the GPU node over Tailscale (`:9835`).
- [x] Replace manual Grafana UI clicks with declarative YAML/JSON provisioning.
- [x] Display live GPU telemetry: VRAM (MiB), Compute/Memory Utilization (%), and Temperature (°C).

## Observed Baseline Measurements (GTX 1050 Ti Idle)
- Prometheus target `gpu-node-exporter`: `health: up`, `scrape_interval: 5s`.
- Verified live exporter values:
  - `nvidia_smi_memory_total_bytes`: `4.294967296e+09` (`4096 MiB`)
  - `nvidia_smi_memory_used_bytes`: `0`
  - `nvidia_smi_temperature_gpu`: `34°C`
  - `nvidia_smi_utilization_gpu_ratio`: `0`

## Incidents & Lessons Learned
1. **Empty Grafana Mounts (`Mounts: []`):** Editing host files does nothing until `docker-compose.yml` declares the bind mount and the container is recreated (`--force-recreate`).
2. **Metric Prefix Mismatch (`nvidia_gpu_*` vs `nvidia_smi_*`):** Always inspect `/api/v1/label/__name__/values` directly from Prometheus instead of assuming metric names from older docs.

> **Feynman Takeaway:** Provisioning-as-Code turns Grafana from a fragile whiteboard that wipes on container rebuild into a reproducible blueprint rebuilt in one command.
