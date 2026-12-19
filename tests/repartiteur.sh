#!/usr/bin/env bash
# Test : la configuration du répartiteur est valide, sans affinité de session (X-002), et sert les deux instances ;
# puis essai d'ARRÊT BRUTAL SOUS CHARGE (X-002, D-009, D-017), sur le vrai repartiteur/nginx.conf et deux doublures de
# serveur (node:22, réponse après 800 ms) :
#   - des lectures (GET) et des envois (POST) partent sans arrêt, en parallèle, pendant que backend-1 est tué (docker kill) ;
#   - toute lecture aboutit (200) : celles qui étaient en cours sur backend-1 sont rejouées par le répartiteur sur
#     backend-2 (au moins une doit l'être, sinon l'essai n'a rien prouvé) ;
#   - un envoi n'est JAMAIS rejoué sur l'autre instance (D-009) ; un envoi en cours sur l'instance tuée peut échouer (D-017) ;
#   - après l'arrêt, tout est servi par backend-2.
# Tout ce qui est lancé est supprimé en sortant. HANGAR_ESSAI_ARRET=0 saute l'essai dynamique.
set -euo pipefail
d="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=outils/lib.sh
. "$d/outils/lib.sh"
conf="$d/repartiteur/nginx.conf"
if grep -qE '^\s*(ip_hash|hash |sticky)' "$conf"; then echo "affinité de session trouvée dans nginx.conf" >&2; exit 1; fi
for s in backend-1:8080 backend-2:8080 frontend-1:80 frontend-2:80; do
  grep -q "server $s " "$conf" || { echo "instance $s absente du répartiteur" >&2; exit 1; }
done
docker run --rm -v "$conf:/etc/nginx/nginx.conf:ro" \
  --add-host backend-1:127.0.0.1 --add-host backend-2:127.0.0.1 --add-host frontend-1:127.0.0.1 --add-host frontend-2:127.0.0.1 \
  "$IMG_NGINX" nginx -t -q >/dev/null 2>&1 || { echo "nginx -t en échec" >&2; exit 1; }

[[ "${HANGAR_ESSAI_ARRET:-1}" == 0 ]] && exit 0

# --- Arrêt brutal sous charge -------------------------------------------------------------------------------------
id="essai-arret-$$"; reseau="$id"; journal="$(mktemp -d)"; chmod 777 "$journal"
nettoyer() {
  docker rm -f "$id-backend-1" "$id-backend-2" "$id-repartiteur" "$id-client" >/dev/null 2>&1 || true
  docker network rm "$reseau" >/dev/null 2>&1 || true
  rm -rf "$journal"
}
trap nettoyer EXIT

# Doublure de serveur : note chaque requête reçue (avant de répondre), répond après 800 ms avec son nom.
cat > "$journal/doublure.js" <<'JS'
const http = require('http'), fs = require('fs');
const nom = process.env.NOM;
http.createServer((req, res) => {
  const rid = new URL(req.url, 'http://x').searchParams.get('id') || '-';
  fs.appendFileSync('/j/recu.log', `${nom} ${req.method} ${rid}\n`);
  req.resume();
  req.on('end', () => setTimeout(() => {
    res.writeHead(req.method === 'POST' ? 201 : 200, { 'content-type': 'text/plain' });
    res.end(nom);
  }, 800));
}).listen(8080, () => console.log('pret'));
JS
# Client : 12 lecteurs et 4 envoyeurs en boucle pendant 7 s ; une ligne par requête : méthode id code instance.
cat > "$journal/client.js" <<'JS'
const http = require('http');
const fin = Date.now() + 7000; let n = 0; const lignes = [];
function une(methode) {
  return new Promise((ok) => {
    const rid = `${methode}-${++n}`;
    const req = http.request({ host: 'repartiteur', port: 8080, path: `/api/v1/essai?id=${rid}`, method: methode,
      agent: false, timeout: 30000 }, (res) => {
      let corps = ''; res.on('data', (c) => (corps += c));
      res.on('end', () => { lignes.push(`${methode} ${rid} ${res.statusCode} ${corps.trim() || '-'}`); ok(); });
      res.on('error', () => { lignes.push(`${methode} ${rid} coupee -`); ok(); });
    });
    req.on('timeout', () => req.destroy(new Error('delai')));
    req.on('error', () => { lignes.push(`${methode} ${rid} erreur -`); ok(); });
    if (methode === 'POST') req.end('contenu'); else req.end();
  });
}
async function boucle(methode) { while (Date.now() < fin) await une(methode); }
Promise.all([...Array(12)].map(() => boucle('GET')).concat([...Array(4)].map(() => boucle('POST'))))
  .then(() => { console.log(lignes.join('\n')); });
JS

docker network create "$reseau" >/dev/null
for b in backend-1 backend-2; do
  docker run -d --name "$id-$b" --network "$reseau" --network-alias "$b" -u "$(id -u):$(id -g)" -e NOM="$b" \
    -v "$journal:/j" "$IMG_NODE" node /j/doublure.js >/dev/null
done
docker run -d --name "$id-repartiteur" --network "$reseau" --network-alias repartiteur \
  -v "$conf:/etc/nginx/nginx.conf:ro" "$IMG_NGINX" >/dev/null
for c in "$id-backend-1" "$id-backend-2"; do
  attendre 30 sh -c "docker logs $c 2>&1 | grep -q pret" || { echo "doublure $c pas prête" >&2; exit 1; }
done
attendre 30 docker exec "$id-repartiteur" curl -fsS -o /dev/null http://127.0.0.1:8080/repartiteur/sante \
  || { echo "répartiteur pas prêt" >&2; exit 1; }

docker run -d --name "$id-client" --network "$reseau" -v "$journal:/j:ro" "$IMG_NODE" node /j/client.js >/dev/null
sleep 3
docker kill "$id-backend-1" >/dev/null   # arrêt brutal (SIGKILL), sous charge
attendre 40 sh -c "[ \"\$(docker inspect -f '{{.State.Running}}' $id-client)\" = false ]" \
  || { echo "le client ne finit pas" >&2; exit 1; }
docker logs "$id-client" > "$journal/client.log" 2>&1

python3 - "$journal/recu.log" "$journal/client.log" <<'PY'
import collections, sys
recu = collections.defaultdict(set)
for l in open(sys.argv[1]):
    p = l.split()
    if len(p) == 3: recu[p[2]].add(p[0])
lectures = envois = 0; defauts = []; rejouees = 0; envois_perdus = 0; envois_rejoues = 0; par = collections.Counter()
for l in open(sys.argv[2]):
    p = l.split()
    if len(p) != 4: continue
    meth, rid, code, qui = p
    par[qui] += 1
    if meth == "GET":
        lectures += 1
        if code != "200": defauts.append(f"lecture {rid} : {code} (doit aboutir, rejouée sur l'autre instance)")
        if code == "200" and qui == "backend-2" and "backend-1" in recu[rid]: rejouees += 1
    else:
        envois += 1
        if len(recu[rid]) > 1: envois_rejoues += 1; defauts.append(f"envoi {rid} rejoué sur deux instances ({sorted(recu[rid])}) : interdit (D-009)")
        if code != "201": envois_perdus += 1
if lectures < 20 or envois < 4: defauts.append(f"charge trop faible : {lectures} lectures, {envois} envois")
if par["backend-1"] == 0: defauts.append("backend-1 n'a rien servi avant l'arrêt : l'essai n'a rien prouvé")
if rejouees == 0: defauts.append("aucune lecture en cours sur backend-1 rejouée sur backend-2 : l'essai n'a rien prouvé")
for d in defauts: print(f"[repartiteur] ERREUR : {d}", file=sys.stderr)
print(f"[repartiteur] arrêt brutal sous charge : {lectures} lectures (toutes 200 : {'oui' if not any(d.startswith('lecture') for d in defauts) else 'non'}, "
      f"{rejouees} rejouées sur backend-2), {envois} envois ({envois_perdus} en échec, permis par D-017 ; {envois_rejoues} rejoué(s), 0 permis)",
      file=sys.stderr)
sys.exit(1 if defauts else 0)
PY
