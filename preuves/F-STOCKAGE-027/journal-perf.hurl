# F-STOCKAGE-027 : journal de performance des stockages (RG-STOCKAGE-064), actif au niveau debug du journaliseur
# hangar.storage.iostat : au niveau DEBUG (posé par l'API, vu par toutes les instances), un envoi puis une lecture d'un
# fichier raw écrivent « storage <nom>: <n> bytes written in … ms (… MB/s) » et « … bytes read in … » dans hangar.log de
# l'instance qui a servi ; le niveau est remis à son défaut à la fin.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/log-levels
X-XSRF-TOKEN: {{xsrf}}
{ "name": "hangar.storage.iostat", "level": "DEBUG" }
HTTP 200
[Asserts]
jsonpath "$.level" == "DEBUG"

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p27-{{newUuid}}", "usageAlert": null, "file": {"path": "p27-{{newUuid}}"}}
HTTP 201
[Captures]
st: jsonpath "$.name"

GET {{base}}/api/v1/storages/{{st}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

GET {{base}}/api/v1/storages/{{st}}
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.status" == "running"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "p27-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "{{st}}", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
depot: jsonpath "$.name"

# Le niveau est vu par toutes les instances en 5 s au plus (D-009).
PUT {{base}}/repository/{{depot}}/perf.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
[Options]
delay: 5500
retry: 10
retry-interval: 500
```
journal de performance```
HTTP 201
[Asserts]
bytes count >= 0

GET {{base}}/repository/{{depot}}/perf.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "journal de performance"

GET {{base}}/repository/{{depot}}/perf.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
HTTP 200
[Asserts]
body == "journal de performance"

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=hangar.log&last=102400
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
body contains "hangar.storage.iostat - storage {{st}}: 22 bytes "
body matches /bytes (written|read) in [0-9]+ ms/

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=hangar.log&last=102400
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
body contains "hangar.storage.iostat - storage {{st}}: 22 bytes "
body matches /bytes (written|read) in [0-9]+ ms/

DELETE {{base}}/api/v1/log-levels/hangar.storage.iostat
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
[Asserts]
bytes count == 0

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
