# Written Answers — TaskFlow DevOps Labs

## Lab 1 — Docker Compose, bridge networking & Nginx

**Why a user-defined bridge network instead of the default bridge?**
On the default `bridge` network, containers can only reach each other by IP address. A user-defined bridge (`taskflow-app-net`) adds Docker's embedded DNS server (`127.0.0.11`). Every service can then reach the others by service name (`backend`, `postgres`, `redis`). The network also isolates the stack from unrelated containers, and containers can be attached or detached at runtime. That is how the Lab 6 Prometheus container joins the same network to scrape `backend:3000/metrics`.

**How do the backend, database and cache stay unreachable from the host?**
Only the Nginx `frontend` service has a `ports:` mapping (`80:80`). The backend uses `expose: ["3000"]`, which documents the port on the internal network but does not publish it. PostgreSQL and Redis have no port mappings at all. All external traffic must pass through Nginx, which forwards only `/api/` and `/health` to `backend:3000`.

**What does the reverse proxy do and why are the forwarding headers needed?**
Nginx serves the static React build and proxies API calls to the backend over the internal network, so the browser only ever talks to one origin (no CORS, no exposed backend). The headers keep the original request context that the backend would otherwise lose behind the proxy:
- `Host $host` keeps the hostname the client asked for.
- `X-Real-IP $remote_addr` passes the real client IP.
- `X-Forwarded-For $proxy_add_x_forwarded_for` appends to the proxy chain for logs and rate limiting.
- `X-Forwarded-Proto $scheme` tells the backend whether the client used HTTP or HTTPS.

**Role of health checks and `depends_on: condition: service_healthy`.**
`depends_on` alone only orders container *start*. With `service_healthy`, Compose waits for the dependency's health check to pass before starting the dependent service:
- `pg_isready` for PostgreSQL.
- `redis-cli ping` for Redis.
- `/health` for the backend.

The backend never starts against a database that is still initialising, and Nginx starts only after the API is healthy. `restart: unless-stopped` restarts crashed containers automatically.

## Lab 2 — Registry & VM

**Why tag images with a registry prefix and a SemVer tag?**
The prefix (`localhost:5000/…`) tells Docker which registry to push to and pull from. An immutable version tag (`1.0.0`, `2.0.0`) makes deployments reproducible and rollbacks possible, which `latest` cannot guarantee.

**Why does the VM need `<HOST_IP>:5000` in `insecure-registries`?**
Inside the VM, `localhost` is the VM itself. The VM must pull from the host's bridge IP (`10.97.0.1:5000` here). The local registry serves plain HTTP, and Docker refuses non-TLS registries unless they are listed in `/etc/docker/daemon.json` → `insecure-registries`.

**Why does `ufw` alone not protect container ports?**
Docker writes its own iptables NAT/FORWARD rules for published ports, and those rules bypass `ufw`'s INPUT chain. The real protection is therefore not publishing the backend, PostgreSQL or Redis ports at all. `ufw` additionally restricts the host-level services to SSH (22) and HTTP (80).

## Lab 3 — Terraform

**What do `init`, `validate`, `plan`, `apply`, `state` and `destroy` do?**
- `init` downloads the providers (`kreuzwerker/docker`, `hashicorp/random`) and writes `.terraform.lock.hcl`.
- `validate` checks syntax and types.
- `plan` compares the desired configuration with state and with the real infrastructure, and prints a diff.
- `apply` executes that diff.
- `state list` / `state show` inspect what Terraform tracks.
- `destroy` removes everything in state, in reverse dependency order.

**What is idempotency and how was it proven?**
Applying the same configuration twice must produce no further changes. After `apply`, `terraform plan -detailed-exitcode` returned **exit code 0** ("No changes"). The first check returned exit code 2 because of provider normalisation drift:
- The network was referenced by ID instead of name.
- The IPAM gateway was implicit.
- The volume `read_only` attribute was implicit.

That run is kept in `evidence/lab3/05a-plan-drift-before-fix.txt`. All three were made explicit, and the plan now has zero drift.

**Modification test.**
Changing `config_revision` from `1` to `2` changed one container label. The plan showed exactly `1 to add, 0 to change, 1 to destroy`, because Docker labels are immutable and the frontend container had to be replaced. After apply, the plan was clean again (exit code 0).

**Why must state not be committed?**
`terraform.tfstate` contains the generated database password and JWT secret in plain text, plus host-specific IDs. `.gitignore` excludes `*.tfstate*` and `.terraform/`. Only `.terraform.lock.hcl` is committed.

## Lab 4 — Kubernetes manifest fields

| Field | Purpose |
| --- | --- |
| `apiVersion` | API group and version that defines the object schema. `apps/v1` for Deployments, `v1` for Services, ConfigMaps and Secrets. |
| `kind` | Type of object to create (`Deployment`, `Service`, `ConfigMap`, `PersistentVolumeClaim`). |
| `metadata` | Identity of the object: `name`, `labels`, `annotations` (and namespace). Labels are what selectors match on. |
| `spec` | The desired state. Controllers continuously reconcile the actual state toward it. |
| `replicas` | Number of identical Pods the Deployment's ReplicaSet keeps running (3 for `ssed-frontend`). |
| `selector` | `matchLabels` that decide which Pods the Deployment owns or the Service routes to. They must match the Pod template labels. |
| `template` | The Pod blueprint (labels, containers, image, ports, probes, env) used to create every replica. |
| Service `type` | How the Service is exposed. `ClusterIP` is internal-only (backend, PostgreSQL, Redis). `NodePort` opens a port on every node (frontend `30080`). `LoadBalancer` uses an external load balancer. |
| `port` | Port the Service listens on inside the cluster (frontend `80`, backend `3000`). |
| `targetPort` | Container port the Service forwards traffic to (named port `http` → container ports `80` / `3000`). |

**Self-healing.**
The Deployment controller watches `readyReplicas`. When a Pod is deleted, the ReplicaSet sees 2 of 3 replicas and immediately creates a new Pod with a new UID and name. The Service Endpoints update automatically as soon as the new Pod passes its readiness probe.

## Lab 5 — Helm release management

- **install** renders the chart templates with `values.yaml` and any `--set` overrides. It applies the objects and stores the rendered manifest as a release record (a Secret `sh.helm.release.v1.<name>.v1`) as **Revision 1**.
- **upgrade** renders the chart again with the new values (`image.tag=2.0.0`). Helm computes a three-way merge against the previous release and the live objects, applies the difference (a rolling update of the frontend Deployment), and records **Revision 2**. `--atomic` rolls back automatically if the upgrade fails.
- **rollback** takes the stored manifest of the target revision (Revision 1) and re-applies it. It does **not** rewind history. It writes a new, higher revision (**Revision 3**, description "Rollback to 1"), and earlier revisions are marked `superseded`. Revision numbers are therefore always monotonic, and the audit trail shows exactly what happened.
- **uninstall** deletes every object belonging to the release (Deployments, Pods via their ReplicaSets, Services, ConfigMap, Secret) and the release records. `helm list` then shows nothing, and no orphaned resources remain.

## Lab 6 — Observability

**1. Prometheus vs Grafana.**
- **Prometheus** is the metrics backend. It *pulls* (scrapes) `/metrics` endpoints on a schedule:
  - the backend
  - node-exporter
  - cAdvisor
  - Prometheus itself

  It stores the samples in its time-series database, answers PromQL queries, and evaluates alerting rules (`alerts.yml`) every evaluation interval.
- **Grafana** is the visualisation layer. It stores no metrics itself. It sends PromQL queries to the Prometheus data source and renders the results as dashboards, panels, and thresholds for humans.

**2. How metrics, alerts and dashboards work together.**
- **Metrics** are the raw signals:
  - `http_requests_total{status}` for throughput and errors.
  - `http_request_duration_seconds_bucket` for the latency distribution.
  - `up` for scrape availability.
  - node-exporter and cAdvisor CPU and memory.
- **Alerts** turn those signals into notifications without a human watching. Examples:
  - `TaskFlowHighLatency`: p95 latency above 300 ms for 30 s.
  - `TaskFlowHighErrorRate`: more than 5 % of responses are 5xx for 30 s.
  - `TaskFlowBackendDown`: `up == 0` for 30 s.

  The `for:` clause filters short blips. An alert moves inactive → **pending** → **firing**.
- **Dashboards** are for diagnosis. When an alert fires, the dashboard shows when the throughput, latency and error-rate panels changed, and whether host or container CPU/memory saturation lines up with them. The incidents run for this lab (`evidence/lab6/0*-incident*.txt`) showed:
  - **Intermittent DB stalls:** `docker pause`/`unpause` of PostgreSQL every 6 s/2 s under `hey` load pushed p95 latency to about 8.3 s. `TaskFlowHighLatency` went pending at 13:13:52 and firing at 13:14:22. The latency panel showed the spike, and the throughput panel showed requests piling up.
  - **Database outage:** the backend crashed (see troubleshooting #11), so `up{job="taskflow-backend"}` dropped to 0 and `TaskFlowBackendDown` fired. The "backend up" line in the error-rate panel dropped to 0.
  - **Recovery:** after each restore, `/health` returned `ok` and all alerts returned to inactive.

  This is the full detect → notify → diagnose loop for slow responses and intermittent failures.
