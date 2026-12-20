# F-DEPOTS-124 : capacité « Repository webhook » : créée pour un dépôt (adresse de réception fictive, aucun envoi réel : la
# pile n'a pas de récepteur, D-003), secret jamais relu, supprimée.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/repositories
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "format": "raw", "kind": "hosted", "online": true, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 201
[Captures]
n: jsonpath "$.name"

POST {{base}}/api/v1/capabilities
X-XSRF-TOKEN: {{xsrf}}
{"typeId": "webhook.repository", "properties": {"repository": "{{n}}", "names": ["component"], "url": "http://receveur.example.org/hook", "secret": "preuve-secret-essai"}}
HTTP 201
[Captures]
c: jsonpath "$.id"

GET {{base}}/api/v1/capabilities/{{c}}
HTTP 200
[Asserts]
jsonpath "$.typeId" == "webhook.repository"
body not contains "preuve-secret-essai"

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
