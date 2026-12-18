# Saves proof for every marking item into .\evidence\ as text/JSON files.
# Before running, keep these 3 port-forwards open in separate terminals:
#   kubectl port-forward svc/backend -n food-ordering 8081:8080
#   kubectl port-forward svc/monitoring-kube-prometheus-prometheus -n monitoring 9090:9090
#   kubectl port-forward svc/monitoring-grafana -n monitoring 3000:80
# And run .\scripts\load-test.ps1 for 3-5 minutes first so the queries have data.
$ErrorActionPreference = "Continue"
$E = "evidence"; New-Item -ItemType Directory -Force $E | Out-Null
$P = "http://localhost:9090"; $G = "http://localhost:3000"
$auth = @{ Authorization = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:admin123")) }

Write-Host "1. Actuator / Prometheus metrics"
(Invoke-WebRequest "http://localhost:8081/actuator/prometheus" -UseBasicParsing).Content -split "`n" |
  Select-String "http_server_requests_seconds" | Select-Object -First 40 | Out-File "$E/1-actuator-metrics.txt"
Invoke-RestMethod "http://localhost:8081/health" | ConvertTo-Json | Out-File "$E/1-health.json"

Write-Host "2. Prometheus target status"
$t = Invoke-RestMethod "$P/api/v1/targets?state=active"
$t.data.activeTargets | Where-Object { $_.labels.namespace -eq "food-ordering" } |
  Select-Object @{n="job";e={$_.labels.job}}, scrapeUrl, health, lastScrape, lastError |
  Format-List | Out-File "$E/2-prometheus-targets.txt"
kubectl get servicemonitor -n food-ordering -o yaml | Out-File "$E/2-servicemonitor.yaml"

Write-Host "3. PromQL queries"
$q = [ordered]@{
  "Q1-request-rate" = 'sum(rate(http_server_requests_seconds_count[5m]))'
  "Q2-p95-latency"  = 'histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))'
  "Q3-5xx-rate"     = 'sum(rate(http_server_requests_seconds_count{status=~"5.."}[5m]))'
  "Q4-pods-ready"   = 'sum(kube_pod_status_ready{namespace="food-ordering",pod=~"backend-.*",condition="true"})'
}
$out = @()
foreach ($k in $q.Keys) {
  $r = Invoke-RestMethod "$P/api/v1/query" -Body @{ query = $q[$k] }
  $v = if ($r.data.result.Count) { $r.data.result[0].value[1] } else { "no data (0)" }
  $out += "$k`n  query : $($q[$k])`n  value : $v`n"
}
$out | Out-File "$E/3-promql-results.txt"

Write-Host "4. Grafana data source + dashboard"
Invoke-RestMethod "$G/api/datasources" -Headers $auth | ConvertTo-Json -Depth 5 | Out-File "$E/4-grafana-datasources.json"
Invoke-RestMethod "$G/api/dashboards/uid/food-ordering-perf" -Headers $auth | ConvertTo-Json -Depth 20 | Out-File "$E/4-grafana-dashboard-export.json"

Write-Host "5. Alert rule + state"
Invoke-RestMethod "$G/api/v1/provisioning/alert-rules" -Headers $auth | ConvertTo-Json -Depth 20 | Out-File "$E/5-alert-rule-config.json"
Invoke-RestMethod "$G/api/prometheus/grafana/api/v1/rules" -Headers $auth | ConvertTo-Json -Depth 20 | Out-File "$E/5-alert-rule-state.json"

Write-Host "6. Cluster state"
kubectl get pods,svc,pvc -n food-ordering -o wide | Out-File "$E/6-food-ordering-resources.txt"
kubectl get pods -n monitoring | Out-File "$E/6-monitoring-pods.txt"
Write-Host "Done. Files saved in .\evidence\"
