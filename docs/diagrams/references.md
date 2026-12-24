# Reference Visuals & Sources

Visual aids used while building and documenting this lab (kept separate from the live code configs so the repository stays clean and reproducible).

## Repository Diagrams (Active in Git)

* [docs/diagrams/architecture-animated.svg](architecture-animated.svg) — Animated SVG architecture diagram (embedded as the hero image in `README.md`).
* [docs/diagrams/dynamic-batching-animated.svg](dynamic-batching-animated.svg) — Animated SVG simulation of Triton Dynamic Batching (`16` requests -> `3` GPU executions).
* [docs/diagrams/system-overview.mmd](system-overview.mmd) — Mermaid source for the two-node cluster topology.
* [docs/diagrams/monitoring-provisioning.mmd](monitoring-provisioning.mmd) — Mermaid source for Grafana provisioning wiring.

## External Reference Guides

* NVIDIA Triton Inference Server documentation (HTTP/gRPC inference API, dynamic batching, Prometheus metrics `:8002`).
* Prometheus & Grafana provisioning documentation (file-based datasources, dashboards, and `rate()` / `clamp_min()` PromQL patterns).
* `utkuozdemir/nvidia_gpu_exporter` documentation (`nvidia_smi_*` metric naming and ratio units).
