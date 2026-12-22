# F-STOCKAGE-070 : détection d'une fiche dont le fichier stocké manque (RG-STOCKAGE-095, RG-STOCKAGE-097, Q-TRAITEMENTS-004 ;
# cas S57, branche « fiche sans fichier »). Un fichier raw est envoyé dans un dépôt rangé dans un stockage S3 du MinIO de la
# pile ; son fichier stocké (<préfixe>/content/<2>/<id>.json et .bytes) est retiré directement dans MinIO, hors de Hangar
# (variable minio, signature S3). « Prepare repair plan », bornée à ce dépôt et aux 30 dernières minutes, prépare un plan
# (planReady, résumé : 1 plan, 1 dépôt) sans rien changer ; « Apply repair plans » réussit et garde la fiche (signalée, pas
# effacée) : le fichier reste listé dans l'arbre du dépôt. La branche « fichier sans fiche » (fiche recréée avec son composant,
# RG-FORMATS-109) demande d'effacer une fiche en base : scénario exigences/X-002/reparation-rf.py (fichier x002).
# Les deux tâches sont uniques (singleton) : celles de la démonstration ([demo], qui précède le rejeu) sont remplacées le
# temps de la preuve, puis recréées avec les réglages de la démonstration (demo-raw, 30 dernières minutes).
POST {{base}}/api/v1/session
{
  "username": "{{utilisateur}}",
  "password": "{{mot_de_passe}}"
}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "s3", "name": "p70-{{newUuid}}", "usageAlert": null,
  "s3": { "region": "DEFAULT", "bucket": "preuve-s3", "prefix": "p70-{{newUuid}}",
          "credentials": { "accessKeyId": "{{s3_cle}}", "secretAccessKey": "{{s3_secret}}" },
          "connection": { "address": "http://minio:9000", "pathStyle": true } } }
HTTP 201
[Captures]
st: jsonpath "$.name"
prefixe: jsonpath "$.s3.prefix"
[Asserts]
jsonpath "$.kind" == "s3"

GET {{base}}/api/v1/storages/{{st}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 500
{"name": "p70-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "{{st}}", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
depot: jsonpath "$.name"

PUT {{base}}/repository/{{depot}}/r.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 500
```
contenu de la preuve F-STOCKAGE-070
```
HTTP 201
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/browse/repositories/{{depot}}/tree?path=%2F
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Captures]
fic: jsonpath "$.items[?(@.name == 'r.txt')].assetId" nth 0
[Asserts]
jsonpath "$.items[?(@.name == 'r.txt')]" count == 1

GET {{base}}/api/v1/browse/repositories/{{depot}}/assets/{{fic}}
HTTP 200
[Captures]
blob: jsonpath "$.storageReference" regex "@(.+)$"
deux: jsonpath "$.storageReference" regex "@(..)"
[Asserts]
jsonpath "$.storageReference" startsWith "{{st}}@"

# Le fichier stocké est retiré dans MinIO, hors de Hangar.
DELETE {{minio}}/preuve-s3/{{prefixe}}/content/{{deux}}/{{blob}}.json
[Options]
aws-sigv4: aws:amz:us-east-1:s3
user: {{s3_cle}}:{{s3_secret}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{minio}}/preuve-s3/{{prefixe}}/content/{{deux}}/{{blob}}.bytes
[Options]
aws-sigv4: aws:amz:us-east-1:s3
user: {{s3_cle}}:{{s3_secret}}
HTTP 204
[Asserts]
bytes count == 0

# Tâches de la démonstration remplacées par des tâches neuves, bornées au dépôt de la preuve.
GET {{base}}/api/v1/tasks?kind=repair-plan.prepare
HTTP 200
[Captures]
prep_demo: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/tasks/{{prep_demo}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

GET {{base}}/api/v1/tasks?kind=repair-plan.apply
HTTP 200
[Captures]
appl_demo: jsonpath "$.items[0].id"
[Asserts]
jsonpath "$.items" count == 1

DELETE {{base}}/api/v1/tasks/{{appl_demo}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "repair-plan.prepare", "name": "Prepare repair plan", "enabled": true, "notifyOn": "failure",
  "properties": { "period": "recent", "periodDays": "0", "periodHours": "0", "periodMinutes": "30", "repositoryName": "{{depot}}" },
  "frequency": { "kind": "on-demand" } }
HTTP 201
[Captures]
prep: jsonpath "$.id"
[Asserts]
jsonpath "$.lastRun" == null

POST {{base}}/api/v1/tasks/{{prep}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{prep}}"

GET {{base}}/api/v1/tasks/{{prep}}
[Options]
retry: 60
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.state" == "scheduled"
jsonpath "$.lastRun.outcome" == "succeeded"
jsonpath "$.lastRun.planReady" == true

GET {{base}}/api/v1/repair-plans/summary
HTTP 200
[Asserts]
jsonpath "$.plans" == 1
jsonpath "$.stores" == 1
jsonpath "$.repositories" == 1
jsonpath "$.from" isIsoDate
jsonpath "$.to" isIsoDate

# La préparation ne change rien : la fiche est toujours là.
GET {{base}}/api/v1/browse/repositories/{{depot}}/tree?path=%2F
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'r.txt')]" count == 1

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "repair-plan.apply", "name": "Apply repair plans", "enabled": true, "notifyOn": "failure", "properties": {},
  "frequency": { "kind": "on-demand" } }
HTTP 201
[Captures]
appl: jsonpath "$.id"
[Asserts]
jsonpath "$.lastRun" == null

POST {{base}}/api/v1/tasks/{{appl}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{appl}}"

GET {{base}}/api/v1/tasks/{{appl}}
[Options]
retry: 60
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.state" == "scheduled"
jsonpath "$.lastRun.outcome" == "succeeded"

# Fiche sans fichier : signalée, jamais effacée.
GET {{base}}/api/v1/browse/repositories/{{depot}}/tree?path=%2F
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == 'r.txt')]" count == 1

# Remise en place des tâches de la démonstration.
DELETE {{base}}/api/v1/tasks/{{prep}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/tasks/{{appl}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "repair-plan.prepare", "name": "Prepare repair plan", "enabled": true, "notifyOn": "failure",
  "properties": { "period": "recent", "periodDays": "0", "periodHours": "0", "periodMinutes": "30", "repositoryName": "demo-raw" },
  "frequency": { "kind": "on-demand" } }
HTTP 201
[Asserts]
jsonpath "$.kind" == "repair-plan.prepare"

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{ "kind": "repair-plan.apply", "name": "Apply repair plans", "enabled": true, "notifyOn": "failure", "properties": {},
  "frequency": { "kind": "on-demand" } }
HTTP 201
[Asserts]
jsonpath "$.kind" == "repair-plan.apply"

DELETE {{base}}/api/v1/repositories/{{depot}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{st}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 20
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0
