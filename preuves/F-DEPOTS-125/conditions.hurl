# F-DEPOTS-125 : conditions de dépôt des capacités : une capacité « Repository webhook » d'un dépôt qui sert n'a pas de
# statut ; dépôt hors ligne : son statut le dit (relu à chaque lecture), et aucun abonné n'est rendu pour ce dépôt
# (CapacitesDepots.abonnementsDepots). L'état reste « active » : voir livraison.md.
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
{"typeId": "webhook.repository", "properties": {"repository": "{{n}}", "names": ["asset"], "url": "http://receveur.example.org/hook"}}
HTTP 201
[Captures]
c: jsonpath "$.id"
[Asserts]
jsonpath "$.state" == "active"

PUT {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{n}}", "format": "raw", "kind": "hosted", "online": false, "storage": {"name": "default", "checkContentType": false}, "hosted": {"uploadPolicy": "ALLOW"}, "raw": {"contentDisposition": "INLINE"}}
HTTP 200

GET {{base}}/api/v1/capabilities/{{c}}
[Options]
retry: 30
retry-interval: 300
HTTP 200
[Asserts]
jsonpath "$.status" contains "is not serving"

DELETE {{base}}/api/v1/capabilities/{{c}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

DELETE {{base}}/api/v1/repositories/{{n}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
