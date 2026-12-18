# PromQL queries

| # | Purpose | Query |
|---|---------|-------|
| 1 | HTTP request rate (req/s) | `sum(rate(http_server_requests_seconds_count[5m]))` |
| 2 | p95 latency (s) | `histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))` |
| 3 | 5xx rate (req/s) | `sum(rate(http_server_requests_seconds_count{status=~"5.."}[5m]))` |
| 4 | Backend pods ready | `sum(kube_pod_status_ready{namespace="food-ordering", pod=~"backend-.*", condition="true"})` |

Recommended variant (excludes Prometheus' own scrapes of `/actuator/prometheus`):

```
sum(rate(http_server_requests_seconds_count{uri!~"/actuator.*"}[5m]))
```

## How to read them
- **Query 1**: total requests per second handled by the backend, averaged over 5 minutes. Goes up when `scripts/load-test.sh` runs.
- **Query 2**: 95% of requests finished faster than this value. Needs `percentiles-histogram` enabled (done in `application.properties`), otherwise `_bucket` series do not exist.
- **Query 3**: requests per second that returned 500-599. Should be 0 in normal use; `/api/test/error` makes it non-zero.
- An empty result for Query 3 means "no 5xx so far", not an error. Use `... or vector(0)` in Grafana to draw 0.

## Metrics exposed by the app (check with `curl .../actuator/prometheus`)
`http_server_requests_seconds_count`, `_sum`, `_bucket`, `_max`, `jvm_memory_used_bytes`, `process_cpu_usage`, `hikaricp_connections_active`, `system_cpu_usage`, ...
