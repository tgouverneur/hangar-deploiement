# F-STOCKAGE-065 : contrôle de santé « Storage ready » (stockages disponibles et inscriptibles) ; F-STOCKAGE-064 : « Storage
# usage alerts ». Sains sur la pile de démonstration.
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Asserts]
jsonpath "$.authenticated" == true
GET {{base}}/api/v1/health
HTTP 200
[Captures]
i1: jsonpath "$.items[0].instance.id"

# Relu jusqu'à 30 s : une preuve jouée en même temps peut avoir un stockage en cours de création ou de retrait (vu en
# --workers 4 le 2026-12-23, vérification STOCKAGE X-014) ; sain sur la pile au repos.
GET {{base}}/api/v1/health/{{i1}}
[Options]
retry: 30
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Storage ready')].healthy" includes true
jsonpath "$.checks[?(@.name=='Storage usage alerts')].healthy" includes true
jsonpath "$.checks[?(@.name=='File storage folders')].healthy" includes true
