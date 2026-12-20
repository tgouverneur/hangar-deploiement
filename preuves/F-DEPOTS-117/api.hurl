# F-DEPOTS-117 : API d'un dépôt raw group : créer, lire, modifier (hors ligne), relire, supprimer.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "group", "online": true, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["demo-raw"]}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.format" == "raw"
jsonpath "$.kind" == "group"
jsonpath "$.online" == true
jsonpath "$.url" endsWith "/repository/{{n}}/"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "group", "online": false, "storage": {"name": "default", "checkContentType": false}, "group": {"memberNames": ["demo-raw"]}, "raw": {"contentDisposition": "INLINE"}}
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
