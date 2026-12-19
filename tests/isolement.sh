#!/usr/bin/env bash
# Test : serveurs et écrans ne sont branchés que sur le réseau interne (sans route vers l'extérieur), qui est bien
# interne, et ne publient aucun port ; puis le contrôle statique d'isolement.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
HANGAR_PROJET=controle docker compose --project-directory "$d" -f "$d/docker-compose.yml" --env-file "$d/.env.example" \
  config --format json | python3 -c '
import json, sys
c = json.load(sys.stdin)
assert c["networks"]["interne"].get("internal") is True, "le réseau interne doit être internal: true"
for s in ("backend-1", "backend-2", "frontend-1", "frontend-2"):
    n = set(c["services"][s].get("networks", {}))
    assert n == {"interne"}, f"{s} branché sur {sorted(n)} : seul « interne » est permis"
    assert not c["services"][s].get("ports"), f"{s} publie un port : tout passe par le répartiteur"
'
"$d/outils/isolement.sh" 2>/dev/null
