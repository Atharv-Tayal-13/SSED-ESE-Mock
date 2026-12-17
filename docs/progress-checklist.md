# Progress Checklist

Status legend: **COMPLETED** · **IN PROGRESS** · **PENDING** (waiting for user confirmation) · **BLOCKED**

| Lab | Item | Status | Evidence |
| --- | --- | --- | --- |
| 0 | Environment inspection (CPU/RAM/disk/KVM/ports), tool install | COMPLETED | `docs/implementation-plan.md` |
| 1 | Dockerfiles (pinned images, `npm install`) | COMPLETED | `backend/Dockerfile`, `frontend/Dockerfile` |
| 1 | Compose: bridge network, health checks, `depends_on`, restart, no backend/DB/cache ports | COMPLETED | `evidence/lab1/compose-config-ps-logs.txt` |
| 1 | Nginx reverse proxy + 4 forwarding headers, `nginx -t` | COMPLETED | `evidence/lab1/functional-tests.txt` |
| 1 | Functional tests (UI, register/login, tasks, DB, Redis cache) | COMPLETED | `evidence/lab1/functional-tests.txt`, `browser-*.png` |
| 1 | `verify.sh --suite lab1` | COMPLETED (18/18) | `evidence/lab1/verify-lab1.txt` |
| 2 | Registry `localhost:5000`, push `ssed-frontend:1.0.0/2.0.0`, `ssed-backend:1.0.0` | COMPLETED | `evidence/lab2/registry-and-host-access.txt` |
| 2 | Multipass VM `taskflow-vm`, Docker, insecure registry, UFW (22/80) | COMPLETED | `evidence/lab2/vm-setup-firewall-ps.txt` |
| 2 | TaskFlow deployed in VM, host access + restricted ports closed | COMPLETED | `evidence/lab2/registry-and-host-access.txt` |
| 2 | `verify.sh --suite lab2` | COMPLETED (12/12) | `evidence/lab2/verify-lab2.txt` |
| 3 | init / fmt / validate / plan / apply / state | COMPLETED | `evidence/lab3/01-*.txt` … `04-*.txt` |
| 3 | Idempotency (`plan -detailed-exitcode` = 0) | COMPLETED | `evidence/lab3/05-idempotency.txt` |
| 3 | Modification test (`config_revision` 1→2) | COMPLETED | `evidence/lab3/06-*.txt`, `07-*.txt` |
| 3 | `verify.sh --suite lab3` | COMPLETED (15/15) | `evidence/lab3/verify-lab3.txt` |
| 3 | `terraform destroy` + `terraform/destroy.log` (12 destroyed, state empty, `TF_EXPECT_DESTROYED=true`) | COMPLETED | `terraform/destroy.log`, `evidence/lab3/08-destroy.txt` |
| 4 | Manifests, image load, apply, readiness, endpoints, functional test | COMPLETED | `evidence/lab4/01-apply.txt`, `02-status-and-functional.txt` |
| 4 | `verify.sh --suite lab4` (non-destructive) | COMPLETED (16/20, TC4.6 skipped) | `evidence/lab4/verify-lab4-nondestructive.txt` |
| 4 | Self-healing (delete one frontend Pod → new Pod/UID, 3/3 ready, endpoints updated) | COMPLETED | `evidence/lab4/03-self-healing.txt` |
| 5 | Chart, `helm lint --strict`, `helm template` overrides | COMPLETED | `evidence/lab5/01-lint-template.txt` |
| 5 | install rev 1 → upgrade rev 2 (2.0.0) → rollback rev 3 | COMPLETED | `evidence/lab5/02-*.txt` … `04-*.txt` |
| 5 | `helm uninstall ssed-release` + orphan check (no release, no objects left) | COMPLETED | `evidence/lab5/05-uninstall.txt` |
| 5 | `verify.sh --allow-destructive` sandbox lifecycle (TC5.3–5.6) | COMPLETED (18/18) | `evidence/verify-all-destructive.txt` |
| 6 | Prometheus, Grafana, node-exporter, cAdvisor; 4 targets UP | COMPLETED | `evidence/lab6/01-stack-targets.txt` |
| 6 | Alert rules (latency, backend down, 5xx rate), dashboard with 4 panels | COMPLETED | `monitoring/`, `evidence/lab6/*.png` |
| 6 | Load + incidents: `TaskFlowBackendDown` firing, `TaskFlowHighLatency` firing, recovery | COMPLETED | `evidence/lab6/02-*.txt`, `04-*.txt` |
| 6 | `TaskFlowHighErrorRate` driven to firing | BLOCKED (app does not return 5xx on dependency loss, see troubleshooting #11) | `evidence/lab6/03-incident3-redis-timeline.txt` |
| 6 | `verify.sh --suite lab6` (and with `REQUIRE_FIRING_ALERT=true`) | COMPLETED (17/17 both) | `evidence/lab6/verify-lab6*.txt` |
| — | Full `verify.sh --suite all --strict` (non-destructive) | COMPLETED (83/100: 32 pass, 5 skipped destructive, TC1.7 false positive, see troubleshooting #13) | `evidence/verify-all-nondestructive.txt` |
| — | Full `verify.sh --suite all --allow-destructive --strict --json --junit` | COMPLETED (96/100: 36 pass; TC3.5 skipped by design after destroy; TC1.7 Grafana port clash, see troubleshooting #13. Lab 1 alone with Grafana stopped: 18/18) | `evidence/verify-all-destructive.txt`, `evidence/lab1/verify-lab1-grafana-stopped.txt` |
| — | Commit, push, PR | COMPLETED | this branch |
