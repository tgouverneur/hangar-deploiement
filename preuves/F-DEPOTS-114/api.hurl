# F-DEPOTS-114 : API d'un dépôt apt proxy : créer, lire, modifier (hors ligne), relire, supprimer.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "apt", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "apt": {"distribution": "bookworm", "flat": false}, "proxy": {"remoteUrl": "http://deb.debian.org/debian/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.format" == "apt"
jsonpath "$.kind" == "proxy"
jsonpath "$.online" == true
jsonpath "$.url" endsWith "/repository/{{n}}/"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "apt", "kind": "proxy", "online": false, "storage": {"name": "default", "checkContentType": false}, "apt": {"distribution": "bookworm", "flat": false}, "proxy": {"remoteUrl": "http://deb.debian.org/debian/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 200
[Asserts]
jsonpath "$.online" == false

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.online" == false

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/repositories/{{n}}
HTTP 404
