# F-STOCKAGE-015 : contrôle périodique des alertes d'usage (RG-STOCKAGE-057 à RG-STOCKAGE-059, cas S19) : un stockage File
# avec une alerte « Used space » de 10 octets reçoit 30 octets ; chaque instance, à son passage périodique (60 s), écrit
# l'avertissement « Storage <nom> uses 30.00 B; its limit is 10.00 B. » dans son journal ; le contrôle d'état « Storage usage
# alerts » est en échec sur les deux instances ; l'état de l'alerte (API) est en dépassement. L'alerte ne bloque pas
# l'écriture. Le stockage retiré, le contrôle redevient sain.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"
[Asserts]
jsonpath "$.authenticated" == true

POST {{base}}/api/v1/storages
X-XSRF-TOKEN: {{xsrf}}
{"kind": "file", "name": "p15-{{newUuid}}", "usageAlert": {"kind": "usedSpace", "limitBytes": 10}, "file": {"path": "p15-{{newUuid}}"}}
HTTP 201
[Captures]
st: jsonpath "$.name"

# En marche sur les deux instances.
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
[Options]
retry: 10
retry-interval: 500
{"name": "p15-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "{{st}}", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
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
```
0123456789```
HTTP 201
[Asserts]
bytes count >= 0

PUT {{base}}/repository/{{depot}}/c.txt
[BasicAuth]
{{utilisateur}}: {{mot_de_passe}}
```
0123456789```
HTTP 201
[Asserts]
bytes count >= 0

GET {{base}}/api/v1/storages/{{st}}/usage-alert
[Options]
retry: 10
retry-interval: 500
HTTP 200
[Asserts]
jsonpath "$.violation" == true
jsonpath "$.message" == "Storage {{st}} uses 30.00 B; its limit is 10.00 B."

GET {{base}}/api/v1/logs/instances
HTTP 200
[Captures]
i1: jsonpath "$.items[0].id"
i2: jsonpath "$.items[1].id"
[Asserts]
jsonpath "$.items" count == 2

GET {{base}}/api/v1/health/{{i1}}
[Options]
retry: 80
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Storage usage alerts')].healthy" includes false
jsonpath "$.checks[?(@.name=='Storage usage alerts')].message" nth 0 contains "Storage {{st}} uses 30.00 B; its limit is 10.00 B."

GET {{base}}/api/v1/health/{{i2}}
[Options]
retry: 80
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Storage usage alerts')].healthy" includes false
jsonpath "$.checks[?(@.name=='Storage usage alerts')].message" nth 0 contains "Storage {{st}} uses 30.00 B; its limit is 10.00 B."

GET {{base}}/api/v1/logs/instances/{{i1}}/files/content?name=hangar.log&last=102400
[Options]
retry: 80
retry-interval: 1000
HTTP 200
[Asserts]
body contains "AlertesUsage - Storage {{st}} uses 30.00 B; its limit is 10.00 B."

GET {{base}}/api/v1/logs/instances/{{i2}}/files/content?name=hangar.log&last=102400
[Options]
retry: 80
retry-interval: 1000
HTTP 200
[Asserts]
body contains "AlertesUsage - Storage {{st}} uses 30.00 B; its limit is 10.00 B."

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

GET {{base}}/api/v1/health/{{i1}}
[Options]
retry: 80
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Storage usage alerts')].healthy" includes true

GET {{base}}/api/v1/health/{{i2}}
[Options]
retry: 80
retry-interval: 1000
HTTP 200
[Asserts]
jsonpath "$.checks[?(@.name=='Storage usage alerts')].healthy" includes true
