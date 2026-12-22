# F-SOCLE-046 : règle unique d'adresse web (RG-SOCLE-099, Q-TRV-004 ; cas R55), par l'API, dans deux modules qui la
# contrôlent chacun : adresse d'un webhook global (ADMIN, champ url d'une capacité) et adresse distante d'un dépôt proxy
# (DEPOTS). http://[2001:db8::1]:8081/repo et https://my_repo.example.org/ acceptés partout (créés, puis supprimés) ;
# ftp://repo.example.org et https://repo.example.org:0 refusés partout : 400 value.url.invalid « Enter a web address such as
# https://repo.example.org », rien créé. Vérification SOCLE, étape 7 (2026-12-22).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

# Capacité « Global webhook » : les deux adresses refusées.
POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "properties": {"names": ["repository"], "url": "ftp://repo.example.org"}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'properties.url')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'properties.url')].message" contains "Enter a web address such as https://repo.example.org"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "properties": {"names": ["repository"], "url": "https://repo.example.org:0"}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'properties.url')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'properties.url')].message" contains "Enter a web address such as https://repo.example.org"

# Les deux adresses acceptées.
POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "properties": {"names": ["repository"], "url": "http://[2001:db8::1]:8081/repo"}}
HTTP 201
[Captures]
c1: jsonpath "$.id"
[Asserts]
jsonpath "$.properties.url" == "http://[2001:db8::1]:8081/repo"

DELETE {{base}}/api/v1/capabilities/{{c1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.global", "properties": {"names": ["repository"], "url": "https://my_repo.example.org/"}}
HTTP 201
[Captures]
c2: jsonpath "$.id"
[Asserts]
jsonpath "$.properties.url" == "https://my_repo.example.org/"

DELETE {{base}}/api/v1/capabilities/{{c2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Dépôt proxy : les deux adresses refusées.
POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-r55-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "ftp://repo.example.org", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" contains "Enter a web address such as https://repo.example.org"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-r55-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "https://repo.example.org:0", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}}
HTTP 400
[Asserts]
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].code" contains "value.url.invalid"
jsonpath "$.errors[?(@.field == 'proxy.remoteUrl')].message" contains "Enter a web address such as https://repo.example.org"

# Les deux adresses acceptées.
POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-r55-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "http://[2001:db8::1]:8081/repo", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}}
HTTP 201
[Captures]
d1: jsonpath "$.name"
[Asserts]
jsonpath "$.proxy.remoteUrl" startsWith "http://[2001:db8::1]:8081/repo"

DELETE {{base}}/api/v1/repositories/{{d1}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-r55-{{newUuid}}", "format": "raw", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "raw": {"contentDisposition": "INLINE"}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": true}, "proxy": {"remoteUrl": "https://my_repo.example.org/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}}
HTTP 201
[Captures]
d2: jsonpath "$.name"
[Asserts]
jsonpath "$.proxy.remoteUrl" startsWith "https://my_repo.example.org/"

DELETE {{base}}/api/v1/repositories/{{d2}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

# Rien n'est resté.
GET {{base}}/api/v1/repositories?q=preuve-r55-
HTTP 200
[Asserts]
body not contains "preuve-r55-"
