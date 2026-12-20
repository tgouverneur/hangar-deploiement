# F-DEPOTS-113 : API d'un dépôt apt hosted : créer, lire, modifier (hors ligne), relire, supprimer.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "apt", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "apt": {"distribution": "bookworm"}, "aptSigning": {"privateKey": "preuve : texte qui tient lieu de cle", "passphrase": null}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
jsonpath "$.format" == "apt"
jsonpath "$.kind" == "hosted"
jsonpath "$.online" == true
jsonpath "$.url" endsWith "/repository/{{n}}/"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "apt", "kind": "hosted", "online": false, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "apt": {"distribution": "bookworm"}, "aptSigning": {"privateKey": "preuve : texte qui tient lieu de cle", "passphrase": null}}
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
