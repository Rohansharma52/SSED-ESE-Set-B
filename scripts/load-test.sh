#!/usr/bin/env bash
# Generates traffic so dashboards have data.
# Usage: ./scripts/load-test.sh http://localhost:8081   (backend port-forward URL)
#        MODE=slow  -> also calls slow endpoint (triggers latency alert)
#        MODE=error -> also calls error endpoint (shows 5xx panel)
URL=${1:-http://localhost:8081}
MODE=${MODE:-normal}
echo "Sending traffic to $URL (mode=$MODE). Ctrl+C to stop."
while true; do
  curl -s "$URL/api/menu" > /dev/null
  curl -s -X POST "$URL/api/orders" -H 'Content-Type: application/json' \
       -d '{"items":[{"id":2,"name":"Veg Burger","price":129}]}' > /dev/null
  [ "$MODE" = "slow" ]  && curl -s "$URL/api/test/slow?ms=1500" > /dev/null &
  [ "$MODE" = "error" ] && curl -s "$URL/api/test/error" > /dev/null
  sleep 0.3
done
