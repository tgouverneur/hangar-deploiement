# F-DEPOTS-028 : clé de signature d'un apt hosted : obligatoire, gardée chiffrée, jamais relue en clair (masquée).
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "apt", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "apt": {"distribution": "bookworm"}, "aptSigning": {"privateKey": "preuve : texte qui tient lieu de cle", "passphrase": "preuve-phrase-essai"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

GET {{base}}/api/v1/repositories/{{n}}
HTTP 200
[Asserts]
body not contains "preuve : texte qui tient lieu de cle"
body not contains "preuve-phrase-essai"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "apt", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW_ONCE"}, "apt": {"distribution": "bookworm"}, "aptSigning": null}
HTTP 400
[Asserts]
body contains "aptSigning"

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
