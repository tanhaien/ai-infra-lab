SHELL := /bin/bash

ifneq (,$(wildcard .env))
include .env
export
endif

GPU_NODE_IP ?= 100.x.y.z
GPU_NODE_USER ?= gpu-user
GPU_NODE_HOST ?= gpu-node
MONITOR_DIR ?= $(HOME)/ai-monitor
GRAFANA_ADMIN_PASSWORD ?= changeme
GPU_SSH := $(GPU_NODE_USER)@$(GPU_NODE_IP)

.PHONY: help check-env render-prom sync-control deploy-monitoring sync-triton restart-triton check-targets bench-triton

help:
	@echo "AI Infra Lab — Operations"
	@echo "  make deploy-monitoring  Render prometheus.yml from .env and recreate Prometheus & Grafana"
	@echo "  make sync-triton        Push stage-02-triton config.pbtxt to the GPU node over SSH"
	@echo "  make restart-triton     Restart Triton on the GPU node and verify HTTP 200 readiness"
	@echo "  make check-targets      Check Prometheus scrape target health on the control node"
	@echo "  make bench-triton       Run 16-request dynamic batching benchmark against the GPU node"

check-env:
	@if [ "$(GPU_NODE_IP)" = "100.x.y.z" ]; then \
		echo "ERROR: Copy .env.example to .env and set GPU_NODE_IP first."; \
		exit 1; \
	fi

render-prom: check-env
	@mkdir -p $(MONITOR_DIR)
	@sed -e "s|__GPU_NODE_IP__|$(GPU_NODE_IP)|g" \
	     -e "s|__GPU_NODE_HOST__|$(GPU_NODE_HOST)|g" \
	     stage-01-monitoring/prometheus.yml.template > $(MONITOR_DIR)/prometheus.yml
	@echo "Rendered $(MONITOR_DIR)/prometheus.yml"

sync-control: render-prom
	mkdir -p $(MONITOR_DIR)/grafana/provisioning/datasources $(MONITOR_DIR)/grafana/provisioning/dashboards
	cp stage-01-monitoring/docker-compose.yml $(MONITOR_DIR)/docker-compose.yml
	cp stage-01-monitoring/grafana/provisioning/datasources/prometheus.yml $(MONITOR_DIR)/grafana/provisioning/datasources/prometheus.yml
	cp stage-01-monitoring/grafana/provisioning/dashboards/dashboards.yml $(MONITOR_DIR)/grafana/provisioning/dashboards/dashboards.yml
	cp stage-01-monitoring/grafana/provisioning/dashboards/gpu-node.json $(MONITOR_DIR)/grafana/provisioning/dashboards/gpu-node.json

deploy-monitoring: sync-control
	cd $(MONITOR_DIR) && GRAFANA_ADMIN_PASSWORD="$(GRAFANA_ADMIN_PASSWORD)" docker compose up -d --force-recreate prometheus grafana

sync-triton: check-env
	ssh $(GPU_SSH) "mkdir -p ~/triton-lab/model_repo/add_sub/1"
	scp stage-02-triton/model_repo/add_sub/config.pbtxt $(GPU_SSH):~/triton-lab/model_repo/add_sub/config.pbtxt

restart-triton: check-env
	ssh $(GPU_SSH) "docker restart triton"
	@sleep 3
	@curl -s -o /dev/null -w "health=%{http_code}\n" http://$(GPU_NODE_IP):8000/v2/health/ready
	@curl -s -o /dev/null -w "add_sub=%{http_code}\n" http://$(GPU_NODE_IP):8000/v2/models/add_sub/ready

check-targets:
	@curl -s http://localhost:9090/api/v1/targets | grep -o '"job":"[^"]*"\|"health":"[^"]*"'

bench-triton: check-env
	python3 stage-02-triton/scripts/bench_batching.py --host $(GPU_NODE_IP) --requests 16 --workers 16
