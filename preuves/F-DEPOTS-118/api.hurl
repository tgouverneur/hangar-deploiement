# F-DEPOTS-118 : API des sélecteurs de contenu : lister, créer, lire, modifier, supprimer ; doublon → 409 ; alice → 403.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/content-selectors
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "expression": "format == \"raw\""}
HTTP 201
[Captures]
s: jsonpath "$.name"

GET {{base}}/api/v1/content-selectors
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "{{s}}"

GET {{base}}/api/v1/content-selectors/{{s}}
HTTP 200
[Asserts]
jsonpath "$.type" == "csel"

PUT {{base}}/api/v1/content-selectors/{{s}}
X-XSRF-TOKEN: {{xsrf}}
{"description": "Autre", "expression": "format == \"maven2\""}
HTTP 200
[Asserts]
jsonpath "$.expression" == "format == \"maven2\""

POST {{base}}/api/v1/content-selectors
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{s}}", "expression": "format == \"raw\""}
HTTP 409

GET {{base}}/api/v1/content-selectors
[BasicAuth]
alice: demo-alice-2026
HTTP 403

DELETE {{base}}/api/v1/content-selectors/{{s}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204

GET {{base}}/api/v1/content-selectors/{{s}}
HTTP 404
