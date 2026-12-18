# Creates the Grafana folder, imports the dashboard and creates the p95 latency alert rule
# through the Grafana HTTP API. Run after: kubectl port-forward svc/monitoring-grafana -n monitoring 3000:80
param([string]$Grafana = "http://localhost:3000", [string]$User = "admin", [string]$Pass = "admin123")
$ErrorActionPreference = "Stop"
$auth = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("${User}:${Pass}"))
$h = @{ Authorization = $auth; "X-Disable-Provenance" = "true" }
$root = Split-Path -Parent $PSScriptRoot

# 1. Folder
try { Invoke-RestMethod -Method Post "$Grafana/api/folders" -Headers $h -ContentType "application/json" -Body '{"uid":"food-ordering","title":"Food Ordering"}' | Out-Null; Write-Host "Folder created" }
catch { Write-Host "Folder already exists" }

# 2. Dashboard
$dash = Get-Content "$root\monitoring\grafana-dashboard.json" -Raw | ConvertFrom-Json
$body = @{ dashboard = $dash; folderUid = "food-ordering"; overwrite = $true } | ConvertTo-Json -Depth 30
$r = Invoke-RestMethod -Method Post "$Grafana/api/dashboards/db" -Headers $h -ContentType "application/json" -Body $body
Write-Host "Dashboard imported: $Grafana$($r.url)"

# 3. Alert rule: p95 > 1s AND traffic > 0.1 req/s, pending 2m, evaluated every 30s
$rule = @'
{
  "uid": "food-p95-latency-high",
  "title": "Food Backend p95 Latency > 1s",
  "ruleGroup": "food-ordering-alerts",
  "folderUID": "food-ordering",
  "orgID": 1,
  "condition": "C",
  "for": "2m",
  "noDataState": "OK",
  "execErrState": "Error",
  "labels": { "severity": "warning", "app": "backend" },
  "annotations": { "summary": "p95 HTTP latency of backend is above 1 second for 2 minutes (min traffic 0.1 req/s)" },
  "data": [
    { "refId": "A", "relativeTimeRange": { "from": 300, "to": 0 }, "datasourceUid": "prometheus",
      "model": { "refId": "A", "instant": true, "expr": "histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket{uri!~\"/actuator.*\"}[1m])))" } },
    { "refId": "B", "relativeTimeRange": { "from": 300, "to": 0 }, "datasourceUid": "prometheus",
      "model": { "refId": "B", "instant": true, "expr": "sum(rate(http_server_requests_seconds_count{uri!~\"/actuator.*\"}[1m]))" } },
    { "refId": "C", "datasourceUid": "__expr__",
      "model": { "refId": "C", "type": "math", "expression": "$A > 1 && $B > 0.1" } }
  ]
}
'@
try { Invoke-RestMethod -Method Post "$Grafana/api/v1/provisioning/alert-rules" -Headers $h -ContentType "application/json" -Body $rule | Out-Null; Write-Host "Alert rule created" }
catch { Invoke-RestMethod -Method Put "$Grafana/api/v1/provisioning/alert-rules/food-p95-latency-high" -Headers $h -ContentType "application/json" -Body $rule | Out-Null; Write-Host "Alert rule updated" }

# 4. Evaluation interval 30s for the rule group
$grp = Invoke-RestMethod "$Grafana/api/v1/provisioning/folder/food-ordering/rule-groups/food-ordering-alerts" -Headers $h
$grp.interval = 30
Invoke-RestMethod -Method Put "$Grafana/api/v1/provisioning/folder/food-ordering/rule-groups/food-ordering-alerts" -Headers $h -ContentType "application/json" -Body ($grp | ConvertTo-Json -Depth 30) | Out-Null
Write-Host "Rule group evaluation interval set to 30s"
Write-Host "Done. Dashboard: $Grafana/d/food-ordering-perf   Alerts: $Grafana/alerting/list"
