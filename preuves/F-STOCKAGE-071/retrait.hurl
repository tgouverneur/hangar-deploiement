# F-STOCKAGE-071 : tâche « Storage - remove a group member » (blobstore.group.remove-member ; RG-STOCKAGE-087, RG-STOCKAGE-088,
# Q-STOCKAGE-004) : un groupe « rotate » de deux membres File range quatre fichiers d'un dépôt raw, deux chez chacun. Le
# retrait du premier membre déplace ses deux fichiers chez l'autre, puis le sort du groupe : le groupe n'a plus que le second
# membre, le premier est vide, et les quatre fichiers restent lisibles par le dépôt (défaut vu par la vérification du
# rattrapage E : les deux fichiers déplacés répondaient 404, leurs fiches nommant encore l'ancien membre).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p71-m1-{{newUuid}}", "usageAlert": null, "file": {"path": "p71-m1-{{newUuid}}"}}
HTTP 201
[Captures]
m1: jsonpath "$.name"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p71-m2-{{newUuid}}", "usageAlert": null, "file": {"path": "p71-m2-{{newUuid}}"}}
HTTP 201
[Captures]
m2: jsonpath "$.name"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 10
retry-interval: 500
{"kind": "group", "name": "p71-g-{{newUuid}}", "usageAlert": null, "group": {"members": ["{{m1}}", "{{m2}}"], "spreadRule": "rotate"}}
HTTP 201
[Captures]
g: jsonpath "$.name"

# Le groupe en marche sur les deux instances.
GET {{base}}/api/v1/storages/{{g}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{g}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "p71-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "{{g}}", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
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
fichier a```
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
fichier b```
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
fichier c```
HTTP 201
[Asserts]
bytes count >= 0

PUT {{base}}/repository/{{depot}}/d.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
retry: 10
retry-interval: 500
```
fichier d```
HTTP 201
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/storages?q={{m1}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == '{{m1}}')].fileCount" nth 0 == 2

POST {{base}}/api/v1/tasks
X-XSRF-TOKEN: {{xsrf}}
{"kind": "blobstore.group.remove-member", "name": "p71-{{newUuid}}", "enabled": true, "properties": {"blobstoreName": "{{g}}", "memberName": "{{m1}}"}, "frequency": {"kind": "on-demand", "utcOffset": "+00:00"}}
HTTP 201
[Captures]
tache: jsonpath "$.id"
[Asserts]
jsonpath "$.kindLabel" == "Storage - remove a group member"

POST {{base}}/api/v1/tasks/{{tache}}/run
X-XSRF-TOKEN: {{xsrf}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{tache}}"

GET {{base}}/api/v1/tasks/{{tache}}
[Options]
retry: 60
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.state" == "scheduled"
jsonpath "$.lastRun.outcome" == "succeeded"

GET {{base}}/api/v1/storages/{{g}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.group.members" count == 1
jsonpath "$.group.members[0]" == "{{m2}}"

GET {{base}}/api/v1/storages?q={{m1}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == '{{m1}}')].fileCount" nth 0 == 0

GET {{base}}/api/v1/storages?q={{m2}}
[Options]
retry: 20
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == '{{m2}}')].fileCount" nth 0 == 4

GET {{base}}/repository/{{depot}}/a.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "fichier a"

GET {{base}}/repository/{{depot}}/b.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "fichier b"

GET {{base}}/repository/{{depot}}/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "fichier c"

GET {{base}}/repository/{{depot}}/d.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "fichier d"

DELETE {{base}}/api/v1/tasks/{{tache}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/repositories/{{depot}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{g}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 20
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{m1}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 20
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0

DELETE {{base}}/api/v1/storages/{{m2}}
X-XSRF-TOKEN: {{xsrf}}
[Options]
retry: 20
retry-interval: 500
HTTP 204
[Asserts]
bytes count == 0
