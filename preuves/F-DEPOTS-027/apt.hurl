# F-DEPOTS-027 : réglages apt : distribution, dépôt « plat » pour un proxy ; enregistrés et relus ; distribution obligatoire.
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
jsonpath "$.apt.distribution" == "bookworm"
jsonpath "$.apt.flat" == false

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "apt", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "apt": {"distribution": "trixie", "flat": true}, "proxy": {"remoteUrl": "http://deb.debian.org/debian/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 200
[Asserts]
jsonpath "$.apt.distribution" == "trixie"
jsonpath "$.apt.flat" == true

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "apt", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "apt": {"distribution": "", "flat": true}, "proxy": {"remoteUrl": "http://deb.debian.org/debian/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 400
[Asserts]
jsonpath "$.errors[0].field" == "apt.distribution"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
