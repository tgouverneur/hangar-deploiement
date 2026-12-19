#!/usr/bin/env bash
# Test : la configuration du répartiteur est valide, sans affinité de session (X-002), et sert les deux instances.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
conf="$d/repartiteur/nginx.conf"
if grep -qE '^\s*(ip_hash|hash |sticky)' "$conf"; then echo "affinité de session trouvée dans nginx.conf" >&2; exit 1; fi
for s in backend-1:8080 backend-2:8080 frontend-1:80 frontend-2:80; do
  grep -q "server $s " "$conf" || { echo "instance $s absente du répartiteur" >&2; exit 1; }
done
docker run --rm -v "$conf:/etc/nginx/nginx.conf:ro" \
  --add-host backend-1:127.0.0.1 --add-host backend-2:127.0.0.1 --add-host frontend-1:127.0.0.1 --add-host frontend-2:127.0.0.1 \
  nginx:1.28.0 nginx -t -q >/dev/null 2>&1 || { echo "nginx -t en échec" >&2; exit 1; }
