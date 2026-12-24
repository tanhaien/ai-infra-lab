# AI Infra Local Lab

**Stack:** `NVIDIA Triton 24.07-py3` · `ONNX Runtime (IR v10)` · `Prometheus` · `Grafana (Provisioning-as-Code)` · `Docker GPU` · `Tailscale` · `MIT License`

Hands-on **AI Infrastructure & Model Serving** lab running on a two-node private cluster over **Tailscale**: a dedicated **Control / Monitoring Plane** paired with a **GPU Compute Node** (NVIDIA GeForce GTX 1050 Ti 4GB, Pascal `sm_61`).

Built with **Infra-as-Code** and **Docs-as-Code** principles—every Docker Compose stack, Grafana provisioning definition, Triton model configuration, concurrency benchmark, Mermaid architecture diagram, and root-cause postmortem is versioned cleanly with atomic Conventional Commits.

---

## System Architecture

```mermaid
flowchart LR
    subgraph GPU["GPU Compute Node (Tailscale) — GTX 1050 Ti 4GB (sm_61)"]
        NV["NVIDIA Driver + Container Toolkit"]
        EXP["gpu-exporter :9835\n(nvidia_smi_* metrics)"]
        TRI["Triton Server 24.07\nHTTP :8000 | gRPC :8001 | Metrics :8002"]
        NV --> EXP
        NV --> TRI
    end

    subgraph CTRL["Control & Monitoring Plane"]
        PROM["Prometheus :9090\n5s scrape interval"]
        GRAF["Grafana :3000\nProvisioned via YAML/JSON"]
        PROM -->|http://prom:9090| GRAF
    end

    subgraph CLIENT["Client Workstation"]
        UI["Grafana UI\nlocalhost:3000 (SSH -L)"]
    end

    EXP -->|Tailscale Mesh| PROM
    TRI -->|Tailscale :8002/metrics| PROM
    GRAF -->|SSH Tunnel| UI
```

### Engineering Highlights

* **Plane Separation:** Monitoring runs off the GPU node so observability survives GPU OOMs or driver crashes and never competes for compute resources.
* **Grafana Provisioning-as-Code:** Data sources (`uid: prom-gpu-lab`) and dashboards (`gpu-node.json`) are declaratively mounted read-only—reproducible with a single `docker compose up -d`.
* **Hardware-Aware Serving (`sm_61`):** Verified Triton `24.07-py3` (`2.48.0`) on Pascal (`min-compute-capability: 6.0`) using ONNX Runtime with deterministic `ir_version=10` export scripts (no binary weights checked into Git).
* **End-to-End Batching Observability:** Dynamic Batching (`preferred_batch_size: [4, 8]`) paired with PromQL average batch size panels scraped directly from Triton `:8002/metrics`.

---

## Roadmap & Progress

| Stage | Scope | Target Node | Status | Docs |
| :--- | :--- | :--- | :--- | :--- |
| **Stage 00** | Docker GPU passthrough (`nvidia-container-toolkit`) & `sm_61` verification | GPU Node | Completed | [stage-00-gpu-docker/](stage-00-gpu-docker/README.md) |
| **Stage 01** | Off-node Monitoring Stack: Prometheus + Grafana Provisioning-as-Code | Control Plane | Completed | [stage-01-monitoring/](stage-01-monitoring/README.md) |
| **Stage 02A** | Triton Inference Server (`24.07-py3`) + ONNX Runtime (`ir_version=10`) | GPU Node | Completed | [stage-02-triton/](stage-02-triton/README.md) |
| **Stage 02B** | Dynamic Batching (`[4, 8]`) + Triton `:8002` metrics in Grafana | Both Nodes | In Progress | [stage-02-triton/](stage-02-triton/README.md) |
| **Stage 02C** | 4GB VRAM ceiling stress test & thermal throttling analysis | GPU Node | Planned | — |

---

## Repository Structure

```text
ai-infra-lab/
├── .env.example                 # Parameterized node IPs, SSH user, and Grafana password
├── LICENSE                      # MIT License
├── Makefile                     # One-command config rendering, deployment, and benchmarking
├── docs/
│   ├── architecture.md          # Control/Compute plane design & GTX 1050 Ti constraints
│   ├── troubleshooting.md       # Real-world Bug Postmortems (symptom -> root cause -> fix)
│   └── diagrams/                # Standalone Mermaid (.mmd) diagram sources
├── journal/                     # Dated engineering learning logs
├── stage-00-gpu-docker/         # Stage 00: GPU passthrough verification
├── stage-01-monitoring/         # Stage 01: Prometheus template + Grafana provisioning
└── stage-02-triton/             # Stage 02: Triton model repo + ONNX export & benchmark scripts
```

---

## Quick Start

```bash
# 1. Configure local cluster endpoints (gitignored)
cp .env.example .env
# Edit .env with your Tailscale GPU_NODE_IP, GPU_NODE_USER, and GRAFANA_ADMIN_PASSWORD

# 2. Render prometheus.yml and deploy Prometheus + Grafana on the control plane
make deploy-monitoring

# 3. Sync Triton model config to the GPU node and restart Triton
make sync-triton
make restart-triton

# 4. Verify scrape targets and run the 16-request dynamic batching benchmark
make check-targets
make bench-triton
```

---

## Documentation & Logs

* **Architecture & Hardware Notes:** [docs/architecture.md](docs/architecture.md)
* **Bug Postmortems (5 Real Incidents):** [docs/troubleshooting.md](docs/troubleshooting.md)
* **Learning Journal:** [journal/README.md](journal/README.md)

## Commit Convention

All changes follow **Conventional Commits** (`<type>(<scope>): <concise summary>`):

* `feat(stage-01): ...`
* `feat(stage-02b): ...`
* `docs: ...`
* `chore(ops): ...`
