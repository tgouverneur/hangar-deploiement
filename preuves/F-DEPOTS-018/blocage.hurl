# F-DEPOTS-018 : client HTTP d'un proxy : bloqué à la main, puis débloqué ; l'état du dépôt le montre.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": true, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.httpClient.blocked" == true

GET {{base}}/api/v1/repository-statuses
HTTP 200
[Asserts]
jsonpath "$.items[?(@.name == '{{n}}')].remote" contains "blocked"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "PERMISSIVE", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": -1, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 10}, "httpClient": {"blocked": false, "autoBlock": false}}
HTTP 200
[Asserts]
jsonpath "$.httpClient.blocked" == false
jsonpath "$.httpClient.autoBlock" == false

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
