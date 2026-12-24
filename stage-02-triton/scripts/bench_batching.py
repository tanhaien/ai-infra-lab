#!/usr/bin/env python3
"""Send concurrent inference requests to Triton add_sub and read :8002 batching metrics."""

import argparse
import json
import os
import re
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor


def fetch_metrics(metrics_url: str, model: str = "add_sub") -> dict[str, float]:
    with urllib.request.urlopen(metrics_url, timeout=5) as resp:
        body = resp.read().decode("utf-8")
    wanted = (
        "nv_inference_request_success",
        "nv_inference_count",
        "nv_inference_exec_count",
        "nv_inference_queue_duration_us",
        "nv_inference_compute_infer_duration_us",
    )
    out: dict[str, float] = {}
    for line in body.splitlines():
        if line.startswith("#") or f'model="{model}"' not in line:
            continue
        for key in wanted:
            if line.startswith(key + "{"):
                m = re.search(r"\s([0-9.eE+-]+)$", line)
                if m:
                    out[key] = float(m.group(1))
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description="Benchmark Triton dynamic batching on add_sub")
    parser.add_argument(
        "--host",
        default=os.environ.get("GPU_NODE_IP", "localhost"),
        help="Triton host IP/hostname (defaults to $GPU_NODE_IP or localhost)",
    )
    parser.add_argument("--http-port", type=int, default=8000)
    parser.add_argument("--metrics-port", type=int, default=8002)
    parser.add_argument("--requests", type=int, default=16)
    parser.add_argument("--workers", type=int, default=16)
    args = parser.parse_args()

    infer_url = f"http://{args.host}:{args.http_port}/v2/models/add_sub/infer"
    metrics_url = f"http://{args.host}:{args.metrics_port}/metrics"
    payload = json.dumps(
        {
            "inputs": [
                {
                    "name": "INPUT0",
                    "shape": [1, 16],
                    "datatype": "FP32",
                    "data": list(range(1, 17)),
                }
            ]
        }
    ).encode("utf-8")

    before = fetch_metrics(metrics_url)

    def send_one(_: int) -> float:
        req = urllib.request.Request(
            infer_url, data=payload, headers={"Content-Type": "application/json"}
        )
        t0 = time.perf_counter()
        with urllib.request.urlopen(req, timeout=10) as resp:
            resp.read()
        return (time.perf_counter() - t0) * 1000.0

    t_start = time.perf_counter()
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        latencies = list(pool.map(send_one, range(args.requests)))
    total_ms = (time.perf_counter() - t_start) * 1000.0

    after = fetch_metrics(metrics_url)
    d_count = after.get("nv_inference_count", 0) - before.get("nv_inference_count", 0)
    d_exec = after.get("nv_inference_exec_count", 0) - before.get("nv_inference_exec_count", 0)
    d_queue = after.get("nv_inference_queue_duration_us", 0) - before.get(
        "nv_inference_queue_duration_us", 0
    )
    d_compute = after.get("nv_inference_compute_infer_duration_us", 0) - before.get(
        "nv_inference_compute_infer_duration_us", 0
    )

    latencies.sort()
    p50 = latencies[len(latencies) // 2]
    p95 = latencies[max(0, int(len(latencies) * 0.95) - 1)]
    avg_batch = (d_count / d_exec) if d_exec > 0 else 0.0
    avg_queue_ms = (d_queue / d_count / 1000.0) if d_count > 0 else 0.0
    avg_compute_ms = (d_compute / d_count / 1000.0) if d_count > 0 else 0.0

    print(
        f"requests={args.requests} workers={args.workers} "
        f"total={total_ms:.1f}ms p50={p50:.1f}ms p95={p95:.1f}ms max={latencies[-1]:.1f}ms"
    )
    print(
        f"delta_count={d_count:.0f} delta_exec={d_exec:.0f} "
        f"avg_batch_size={avg_batch:.2f} avg_queue={avg_queue_ms:.2f}ms avg_compute={avg_compute_ms:.2f}ms"
    )


if __name__ == "__main__":
    main()
