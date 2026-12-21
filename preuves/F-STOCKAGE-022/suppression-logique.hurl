# F-STOCKAGE-022 : suppression logique des fichiers stockés et index des fichiers supprimés (RG-STOCKAGE-065, RG-STOCKAGE-067) :
# le déplacement d'un dépôt raw vers un autre stockage supprime logiquement les originaux : le stockage source ne compte plus
# rien (0 fichier, 0 octet) dès la suppression logique, les fichiers restent servis depuis la cible ; la purge des fichiers
# supprimés de la source (« Storage - purge deleted files », délai 0 jour) réussit et les fichiers restent lisibles.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p22-src-{{newUuid}}", "usageAlert": null, "file": {"path": "p22-src-{{newUuid}}"}}
HTTP 201
[Captures]
src: jsonpath "$.name"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p22-cib-{{newUuid}}", "usageAlert": null, "file": {"path": "p22-cib-{{newUuid}}"}}
HTTP 201
[Captures]
cib: jsonpath "$.name"

# En marche sur les deux instances.
GET {{base}}/api/v1/storages/{{src}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{src}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{cib}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{cib}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "p22-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "{{src}}", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
depot: jsonpath "$.name"

PUT {{base}}/repository/{{depot}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 500
```
0123456789```
HTTP 201
[Asserts]
bytes count >= 0

PUT {{base}}/repository/{{depot}}/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 500
```
0123456789```
HTTP 201
[Asserts]
bytes count >= 0

PUT {{base}}/repository/{{depot}}/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 500
```
0123456789```
HTTP 201
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/storages?q={{src}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[0].fileCount" == 3
jsonpath "$.items[0].usedBytes" == 30

GET {{base}}/api/v1/storages?q={{src}}
HTTP 200
[Asserts]
jsonpath "$.items[0].fileCount" == 3
jsonpath "$.items[0].usedBytes" == 30

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "repository.move", "name": "p22-{{newUuid}}", "enabled": true, "properties": {"moveRepositoryName": "{{depot}}", "moveTargetBlobstore": "{{cib}}"}, "frequency": {"kind": "on-demand", "utcOffset": "+00:00"}}
HTTP 201
[Captures]
tache: jsonpath "$.id"
[Asserts]
jsonpath "$.kindLabel" == "Repository - change storage"

POST {{base}}/api/v1/tasks/{{tache}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{tache}}"

GET {{base}}/api/v1/tasks/{{tache}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.state" == "scheduled"
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/api/v1/repositories/{{depot}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.storage.name" == "{{cib}}"

GET {{base}}/api/v1/storages?q={{src}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[0].fileCount" == 0
jsonpath "$.items[0].usedBytes" == 0

GET {{base}}/api/v1/storages?q={{cib}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[0].fileCount" == 3
jsonpath "$.items[0].usedBytes" == 30

GET {{base}}/repository/{{depot}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "0123456789"

GET {{base}}/repository/{{depot}}/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "0123456789"

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "blobstore.compact", "name": "p22-purge-{{newUuid}}", "enabled": true, "properties": {"blobstoreName": "{{src}}", "blobsOlderThan": "0"}, "frequency": {"kind": "on-demand", "utcOffset": "+00:00"}}
HTTP 201
[Captures]
purge: jsonpath "$.id"

POST {{base}}/api/v1/tasks/{{purge}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{purge}}"

GET {{base}}/api/v1/tasks/{{purge}}
[Options]
retry: 60
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/repository/{{depot}}/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "0123456789"

DELETE {{base}}/api/v1/tasks/{{tache}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/tasks/{{purge}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/repositories/{{depot}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{src}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 20
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{cib}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 20
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0
