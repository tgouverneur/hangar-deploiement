# F-DEPOTS-111 : API d'un dépôt maven2 proxy : créer, lire, modifier (hors ligne), relire, supprimer.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "maven2", "kind": "proxy", "online": true, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.format" == "maven2"
jsonpath "$.kind" == "proxy"
jsonpath "$.online" == true
jsonpath "$.url" endsWith "/repository/{{n}}/"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "maven2", "kind": "proxy", "online": false, "storage": {"name": "default", "checkContentType": false}, "maven": {"versionPolicy": "RELEASE", "layoutPolicy": "STRICT", "contentDisposition": "INLINE"}, "proxy": {"remoteUrl": "https://repo1.maven.org/maven2/", "componentMaxAgeMinutes": 1440, "metadataMaxAgeMinutes": 1440}, "negativeCache": {"enabled": true, "ttlMinutes": 1440}, "httpClient": {"blocked": false, "autoBlock": true}}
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
