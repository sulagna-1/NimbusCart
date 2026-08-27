#!/bin/bash
set -euo pipefail

docker compose up --build -d
echo "Waiting for NimbusCart..."
for attempt in {1..30}; do
  if curl -fsS http://localhost:8081/api/health >/dev/null; then
    echo "NimbusCart is ready at http://localhost:8081"
    exit 0
  fi
  sleep 2
done

echo "NimbusCart did not become healthy. Run: docker compose logs"
exit 1
