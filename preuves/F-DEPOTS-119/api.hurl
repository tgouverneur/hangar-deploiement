# F-DEPOTS-119 : API des règles de routage : lister, créer, lire, modifier, supprimer ; motif invalide → 400.
POST {{base}}/api/v1/session
{"username": "{{utilisateur}}", "password": "{{mot_de_passe}}"}
HTTP 200
[Captures]
xsrf: cookie "XSRF-TOKEN"

POST {{base}}/api/v1/routing-rules
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "mode": "BLOCK", "matchers": ["^/x/.*"]}
HTTP 201
[Captures]
r: jsonpath "$.name"

GET {{base}}/api/v1/routing-rules
HTTP 200
[Asserts]
jsonpath "$.items[*].name" contains "{{r}}"

PUT {{base}}/api/v1/routing-rules/{{r}}
X-XSRF-TOKEN: {{xsrf}}
{"name": "{{r}}", "description": "Preuve", "mode": "ALLOW", "matchers": ["^/y/.*"]}
HTTP 200
[Asserts]
jsonpath "$.mode" == "ALLOW"

GET {{base}}/api/v1/routing-rules/{{r}}
HTTP 200
[Asserts]
jsonpath "$.matchers[0]" == "^/y/.*"

POST {{base}}/api/v1/routing-rules
X-XSRF-TOKEN: {{xsrf}}
{"name": "preuve-{{newUuid}}", "description": "Preuve", "mode": "BLOCK", "matchers": ["(["]}
HTTP 400

DELETE {{base}}/api/v1/routing-rules/{{r}}
X-XSRF-TOKEN: {{xsrf}}
HTTP 204
