# Online Food Ordering System: Kubernetes Deployment and Monitoring (SSED ESE, Set B)

| | |
|---|---|
| **Name** | Rohan Sharma |
| **University Roll No.** | 202401100400157 |
| **Course** | SSED (AI316B), B.Tech CSE (AI/ML), KIET |
| **Upstream repo** | https://github.com/atindeRR/SSED-ESE-Set-B |
| **Fork** | https://github.com/Rohansharma52/SSED-ESE-Set-B |

The question paper is in the [upstream README](https://github.com/atindeRR/SSED-ESE-Set-B#readme).

## Architecture
```
 Browser ──> NodePort :30080 / Ingress food.local ──> frontend (nginx + Angular)
                                                        │  /api/*  (Service DNS "backend")
                                                        ▼
                                             backend :8080 (Spring Boot, ClusterIP)
                                                        │  mysql.food-ordering.svc.cluster.local:3306
                                                        ▼
                                             mysql (ClusterIP) ──> PVC mysql-pvc (1Gi)
 Prometheus ──(ServiceMonitor / kubernetes_sd)──> backend:8080/actuator/prometheus
 Grafana ──> Prometheus  (dashboard + p95 latency alert)
```

## Repository layout
| Path | Contents |
|---|---|
| `backend/` | Spring Boot API, multi-stage `Dockerfile` |
| `frontend/` | Angular 18 app, nginx config, multi-stage `Dockerfile` |
| `k8s/` | `00` Namespace · `01` ConfigMap · `02` Secret · `03` PVC · `04` MySQL · `05` backend · `06` frontend (NodePort) · `07` Ingress |
| `prometheus/prometheus.yml` | Prometheus scrape config (Kubernetes service discovery) |
| `monitoring/` | ServiceMonitor, Helm values, Grafana datasource, dashboard JSON, alert rule, PromQL notes |
| `scripts/` | Load test (traffic, slow and error modes) and evidence collector |
| `screenshots/`, `evidence/` | Proof of deployment and monitoring |

## Changes made to the starter code
- **Dockerfiles** (were empty): multi-stage builds. Backend: Maven build, then a JRE-alpine runtime as a non-root user. Frontend: Node build, then nginx.
- **Environment-based DB config:** the JDBC URL is built from `DB_HOST`, `DB_PORT` and `DB_NAME` (ConfigMap). Credentials come from `SPRING_DATASOURCE_USERNAME/PASSWORD` (Secret).
- **Orders stored in MySQL:** `POST /api/orders` now inserts into `demo_orders` (returns 201), and `GET /api/orders` lists them. This proves backend-to-MySQL connectivity and PVC persistence.
- **Metrics:** `percentiles-histogram` is enabled so that `http_server_requests_seconds_bucket` exists for the p95 query.
- **Test endpoints** for the Q2 demo: `/api/test/slow?ms=1500` (high latency) and `/api/test/error` (HTTP 500).

---
# Q1: Containerization and Kubernetes Deployment

## Prerequisites
Docker Desktop, Minikube (or Kind), kubectl, Helm 3, Git.

## 1. Build, tag and push the images
```bash
docker login
docker build -t rohansharma52/food-backend:1.0.0  ./backend
docker build -t rohansharma52/food-frontend:1.1.0 ./frontend
docker push rohansharma52/food-backend:1.0.0
docker push rohansharma52/food-frontend:1.1.0
# Docker Hub rate limits inside Minikube: load the local images into the node
minikube image load rohansharma52/food-backend:1.0.0
minikube image load rohansharma52/food-frontend:1.1.0
minikube image load mysql:8.0
```
| Image | Registry link |
|---|---|
| Backend | https://hub.docker.com/r/rohansharma52/food-backend · `docker.io/rohansharma52/food-backend:1.0.0` |
| Frontend | https://hub.docker.com/r/rohansharma52/food-frontend · `docker.io/rohansharma52/food-frontend:1.1.0` |

## 2. Start the cluster and deploy
```bash
minikube start --driver=docker --cpus=4 --memory=5000
minikube addons enable ingress
kubectl apply -f k8s/
kubectl get pods -n food-ordering -w
```

## 3. Requirement mapping
| Requirement | Implementation |
|---|---|
| Namespace | `food-ordering` (`k8s/00-namespace.yaml`) |
| Deployments | `mysql`, `backend`, `frontend` |
| ClusterIP Services | `backend:8080`, `mysql:3306` |
| Frontend exposure | NodePort `30080` + Ingress `food.local` |
| ConfigMap | `food-config`: `DB_HOST`, `DB_PORT`, `DB_NAME`, `APP_PORT` |
| Secret | `mysql-secret`: `MYSQL_ROOT_PASSWORD`, `MYSQL_USER`, `MYSQL_PASSWORD` |
| PVC | `mysql-pvc` 1Gi RWO, default StorageClass, mounted at `/var/lib/mysql` |
| Requests/limits | frontend 50m/64Mi → 250m/128Mi · backend 250m/384Mi → 1 CPU/768Mi |
| Probes | backend liveness + readiness `GET /health` on port 8080 |
| Service DNS | `DB_HOST=mysql.food-ordering.svc.cluster.local`, nginx → `http://backend:8080` |

## 4. Verification
```bash
kubectl get pods -n food-ordering        # 3 pods 1/1 Running
kubectl get svc  -n food-ordering        # backend, mysql = ClusterIP; frontend = NodePort
kubectl get pvc  -n food-ordering        # mysql-pvc Bound
kubectl get ingress -n food-ordering
```
### Application URLs
| Method | URL |
|---|---|
| NodePort | `minikube service frontend -n food-ordering --url` → `http://<minikube-ip>:30080` |
| Port-forward (used for the demo) | `kubectl port-forward svc/frontend -n food-ordering 4201:80` → http://localhost:4201 |
| Ingress | `minikube tunnel`, hosts entry `127.0.0.1 food.local` → http://food.local |

### API tests
```bash
kubectl port-forward svc/backend -n food-ordering 8081:8080
curl http://localhost:8081/health
curl http://localhost:8081/api/menu
curl -X POST http://localhost:8081/api/orders -H "Content-Type: application/json" -d '{"items":[{"id":1,"name":"Margherita Pizza","price":249}]}'
curl http://localhost:8081/api/orders
```
Expected: the menu returns 3 items, and the POST returns `201` with `"message":"Demo order received"` and `"storedInDb":true`. In the UI, **Place demo order** shows `Demo order received — FOOD-…`.

### Persistence test
```bash
kubectl delete pod -l app=mysql -n food-ordering
kubectl wait --for=condition=ready pod -l app=mysql -n food-ordering --timeout=180s
curl http://localhost:8081/api/orders     # earlier orders are still there
```

---
# Q2: Monitoring, Dashboarding and Alerting

## 1. Install Prometheus and Grafana (kube-prometheus-stack)
```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm install monitoring prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace -f monitoring/kube-prometheus-values.yaml
kubectl apply -f monitoring/servicemonitor.yaml
```
`prometheus/prometheus.yml` has the equivalent plain Prometheus config (Kubernetes endpoint discovery of the `backend` Service), for a Prometheus deployed without the operator.

## 2. Metrics endpoint and target
```bash
curl http://localhost:8081/actuator/prometheus | grep http_server_requests
kubectl port-forward svc/monitoring-kube-prometheus-prometheus -n monitoring 9090:9090
```
Open http://localhost:9090/targets. `serviceMonitor/food-ordering/food-backend/0` should be **UP**.

## 3. PromQL queries
Generate traffic first: `./scripts/load-test.sh http://localhost:8081` (or `scripts\load-test.ps1`).
| # | Query | Meaning |
|---|---|---|
| 1 | `sum(rate(http_server_requests_seconds_count[5m]))` | Requests per second handled by the backend (5-min average) |
| 2 | `histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))` | 95% of requests completed within this many seconds |
| 3 | `sum(rate(http_server_requests_seconds_count{status=~"5.."}[5m]))` | Server-error responses per second; 0 means healthy |
See `monitoring/promql-queries.md` for details.

## 4. Grafana
```bash
kubectl port-forward svc/monitoring-grafana -n monitoring 3000:80
```
Open http://localhost:3000 and log in as `admin` / `admin123`. The Prometheus data source (uid `prometheus`) is provisioned by the chart, see `monitoring/grafana-datasource.yaml`. Use **Save & test** to check it.
Run `scripts/setup-grafana.ps1 -Grafana http://localhost:3000` (creates the *Food Ordering* folder, imports `monitoring/grafana-dashboard.json` and creates the alert rule through the Grafana API), or import the JSON manually. The dashboard is **Food Ordering Application Performance**:
| Panel | Visualisation |
|---|---|
| HTTP Request Rate (req/s) | Time series |
| 95th Percentile Response Latency | Time series with a 1s threshold line |
| HTTP 5xx Error Rate | Time series (`or vector(0)`) |
| Backend Pods Ready | Stat (kube-state-metrics) |

## 5. Alert rule
`monitoring/grafana-alert-rule.yaml` defines **Food Backend p95 Latency > 1s**:
- Folder: *Food Ordering*. Evaluation interval: **30s**. Pending period: **2m**.
- A = p95 latency, B = request rate, condition C = `($A > 1) && ($B > 0.1)`.
- **No false alerts:** B requires real traffic (more than 0.1 req/s), and *No data* is set to OK, so an idle backend never fires.

**Demo (controlled test condition):**
```powershell
1..6 | ForEach-Object { Start-Job { while ($true) { curl.exe -s "http://localhost:8081/api/test/slow?ms=2000" > $null } } }
# stop afterwards: Get-Job | Stop-Job; Get-Job | Remove-Job
```
p95 rises to ~2 s, the rule goes Normal → Pending → **Firing** after 2 minutes, and returns to Normal when the load stops. `scripts\load-test.ps1 -Mode error` drives the 5xx panel.

## 6. Evidence (screenshots)
All screenshots are in [`screenshots/`](screenshots/).

| # | Shows |
|---|---|
| 01 | Minikube node Ready, ingress + metrics-server addons |
| 02–03 | Multi-stage Docker builds (backend, frontend) |
| 04, 06 | Tagged images and Docker Hub push |
| 05 | Namespace, ConfigMap, Secret, PVC (Bound), MySQL applied |
| 07 | Pods Running, Services, PVC, Ingress |
| 08 | /health, /api/menu, POST /api/orders (201, stored in MySQL) |
| 09–11 | Frontend menu, cart, order confirmation |
| 12 | Orders survive MySQL Pod deletion (PVC persistence) |
| 13–14 | Requests/limits, /health probes, ConfigMap and Secret |
| 15–16 | kube-prometheus-stack installed, monitoring Pods Running |
| 17–18 | /actuator/prometheus metrics, Prometheus target UP |
| 19–21 | PromQL Query 1, 2, 3 outputs |
| 22–24 | Grafana provisioning, data source test, dashboard |
| 25–29 | Alert rule configuration, controlled test, Pending, Firing |

`scripts/collect-evidence.ps1` can also save target status, query results and alert state as text files into `evidence/`.

## Limitations
- Docker Hub rate limits (HTTP 429) inside the Minikube node were handled with `minikube image load`; the Maven build uses Google's Maven Central mirror (`backend/maven-settings.xml`).
- The Secret holds demo credentials in YAML. In production, use Sealed Secrets or External Secrets.
- The PVC needs a default StorageClass. Minikube and Kind provide one.
- `/api/test/*` endpoints exist only for the monitoring demo.
