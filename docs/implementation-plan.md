# Implementation Plan — TaskFlow DevOps Labs (1–6)

## Execution environment

The labs were executed end-to-end on an isolated **Ubuntu 22.04.5 LTS** VM (2 vCPU, 7.7 GiB RAM, ~113 GB free disk, KVM available). The equivalent steps for a **Windows 11 + WSL2 Ubuntu** host are noted in `docs/troubleshooting.md`.

| Tool | Version | Notes |
| --- | --- | --- |
| Docker Engine / CLI | 29.x | Pre-installed, reused |
| Docker Compose | v2 plugin | Pre-installed, reused |
| Local registry | `registry:2.8.3` on `localhost:5000` | Container `local-registry` |
| Node.js / npm | 22.x / 10.x | For local frontend/backend builds; images use `node:22.14.0-alpine3.21` |
| Terraform | 1.17.3 | Providers `kreuzwerker/docker ~> 3.0`, `hashicorp/random ~> 3.6` |
| Multipass | 1.17.2 | VM `taskflow-vm`, Ubuntu 24.04, Docker 29.1.3, Compose 2.40.3 |
| Minikube / kubectl | 1.39.0 / 1.38.0 | Docker driver, single node |
| Helm | 3.22.2 | Chart `helm/ssed-makeup` |
| Prometheus / Grafana | v3 / 11.4.0 | Plus node-exporter and cAdvisor v0.53.0 |
| hey | latest | Load generator for Lab 6 |

## Architecture

```
browser ──► :80 Nginx (frontend) ──/api,/health──► backend:3000 ──► postgres:5432
                                                     └──────────► redis:6379
             (network: taskflow-app-net, only :80 published)

Prometheus :9090 ──scrapes──► backend:3000/metrics (joins taskflow-app-net)
           ├────────────────► node-exporter:9100, cadvisor:8080, itself
Grafana :3000 ──PromQL──► Prometheus      (all monitoring ports bound to 127.0.0.1)
```

## Lab-by-lab approach

| Lab | Deliverables | Approach |
| --- | --- | --- |
| 1 | `backend/Dockerfile`, `frontend/Dockerfile`, `docker-compose.yml`, `frontend/nginx.conf` | Pinned images, `npm install`, multi-stage frontend. User-defined bridge `taskflow-app-net`. Health checks with `depends_on: service_healthy`. `restart: unless-stopped`. Only Nginx publishes `:80`. All four forwarding headers set |
| 2 | Images `localhost:5000/ssed-{frontend,backend}:1.0.0` (+ frontend `2.0.0`), VM deployment | Build, tag, and push to the local registry. Multipass VM via cloud-init. Docker inside the VM uses `insecure-registries: [10.97.0.1:5000]`. UFW allows only 22 and 80. Secrets in a `0600` `.env` with random values. Verified from the host that 3000/5432/6379 are closed |
| 3 | `terraform/*.tf` | Docker provider: network (`172.28.0.0/24`), volume, 4 images, 4 containers, random passwords, labels, outputs (`app_url`, `health_endpoint`). Ran init → fmt → validate → plan → apply → state → idempotency (exit 0) → modification (`config_revision` 1→2). Destroy waits for user confirmation, and its output goes to `terraform/destroy.log` |
| 4 | `k8s/{postgres,redis,backend,frontend}.yaml` | Images loaded with `minikube image load`, `imagePullPolicy: IfNotPresent`. Frontend: 3 replicas, NodePort 30080. Backend: 2 replicas, ClusterIP `ssed-backend-svc`. Secret `taskflow-secrets` created from random values. Self-healing check is to delete one frontend Pod and watch it get replaced |
| 5 | `helm/ssed-makeup/` | Parameterised `image.tag`, `replicaCount`, `service.port`, and no hardcoded namespace. `helm lint --strict`, then `helm template` with sentinel values. Lifecycle: install (rev 1, `1.0.0`) → upgrade (rev 2, `2.0.0`) → rollback (rev 3 = rev 1) → uninstall |
| 6 | `monitoring/` | Prometheus scrape config + 3 alert rules (latency, backend down, 5xx error rate). Grafana datasource and dashboard provisioned from files (4 panels). Load generated with `hey`. Incidents simulated by stopping and pausing dependencies, then services restored |

## Safety rules followed
- No backend, DB or Redis ports published, not in Compose, on the VM, or in Kubernetes (ClusterIP).
- Secrets are generated randomly and never committed. `.env`, `*.tfstate*`, `.terraform/` and `tfplan` are git-ignored.
- Only lab-created resources were touched. Destructive steps (`terraform destroy`, Pod deletion, `helm uninstall`, `verify.sh --allow-destructive`, push/PR) need explicit user confirmation.
