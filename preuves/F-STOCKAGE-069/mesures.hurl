# F-STOCKAGE-069 : les mesures des stockages sont gardées en base, une ligne par stockage pour la grappe (RG-STOCKAGE-060) :
# trois envois de 10 octets répartis sur les deux instances donnent 3 fichiers et 30 octets, lus pareil par chaque instance
# (liste des stockages) ; l'état de l'alerte d'usage, calculé sur ces mesures, est le même partout.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p69-{{newUuid}}", "usageAlert": null, "file": {"path": "p69-{{newUuid}}"}}
HTTP 201
[Captures]
src: jsonpath "$.name"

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

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "p69-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "{{src}}", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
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

GET {{base}}/api/v1/storages/{{src}}/usage-alert
HTTP 200
[Asserts]
jsonpath "$.violation" == false
jsonpath "$.message" == "Storage {{src}} has no usage alert."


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
