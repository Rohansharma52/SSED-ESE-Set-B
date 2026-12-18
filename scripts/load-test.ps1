# Windows PowerShell version. Usage: .\scripts\load-test.ps1 -Url http://localhost:8081 -Mode slow
param([string]$Url = "http://localhost:8081", [string]$Mode = "normal")
Write-Host "Sending traffic to $Url (mode=$Mode). Ctrl+C to stop."
$body = '{"items":[{"id":2,"name":"Veg Burger","price":129}]}'
while ($true) {
  Invoke-RestMethod "$Url/api/menu" | Out-Null
  Invoke-RestMethod -Method Post "$Url/api/orders" -ContentType "application/json" -Body $body | Out-Null
  if ($Mode -eq "slow")  { Start-Job { param($u) Invoke-RestMethod "$u/api/test/slow?ms=1500" } -ArgumentList $Url | Out-Null }
  if ($Mode -eq "error") { try { Invoke-RestMethod "$Url/api/test/error" } catch {} }
  Start-Sleep -Milliseconds 300
}
